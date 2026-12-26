#import "Poko.h"
#import <IOKit/ps/IOPSKeys.h>
#import <IOKit/ps/IOPowerSources.h>
#import <os/log.h>

Power readPower(void) {
  Power p = {-1, -1, -1};
  io_service_t root = IOServiceGetMatchingService(
      kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"));
  if (root) {
    id lid = CFBridgingRelease(IORegistryEntryCreateCFProperty(
        root, CFSTR("AppleClamshellState"), NULL, 0));
    if ([lid isKindOfClass:NSNumber.class])
      p.lid = [lid boolValue];
    IOObjectRelease(root);
  }
  CFTypeRef info = IOPSCopyPowerSourcesInfo();
  if (!info)
    return p;
  CFStringRef src = IOPSGetProvidingPowerSourceType(info);
  if (src)
    p.ac = CFEqual(src, CFSTR(kIOPSACPowerValue));
  NSArray *sources = CFBridgingRelease(IOPSCopyPowerSourcesList(info));
  for (id source in sources) {
    NSDictionary *d = (__bridge NSDictionary *)IOPSGetPowerSourceDescription(
        info, (__bridge CFTypeRef)source);
    if (![d[@kIOPSTypeKey] isEqual:@kIOPSInternalBatteryType])
      continue;
    int max = [d[@kIOPSMaxCapacityKey] intValue];
    if (max > 0 && d[@kIOPSCurrentCapacityKey])
      p.battery = 100 * [d[@kIOPSCurrentCapacityKey] intValue] / max;
  }
  CFRelease(info);
  return p;
}
BOOL eligible(Power p, BOOL server, BOOL healthy) {
  return server && healthy && p.lid == 1 && p.ac == 1 && p.battery >= 20;
}
GuardKind guardFor(Power p, BOOL server, BOOL healthy, BOOL openLid) {
  if (openLid && p.lid == 0 && p.ac == 1 && p.battery >= 20)
    return GuardSystem;
  return eligible(p, server, healthy) ? GuardDisplay : GuardOff;
}
// Hold off after a low reading until the battery has recovered by two points.
BOOL batteryAllowsGuard(int battery, BOOL *low) {
  if (battery >= 0 && battery < 20)
    *low = YES;
  if (battery >= 22)
    *low = NO;
  return battery >= 20 && !*low;
}
GuardKind serverGuard(Power p, BOOL server, BOOL ready, BOOL asleep,
                      BOOL openLid) {
  if (!ready && asleep && eligible(p, server, YES))
    return GuardStandby;
  return guardFor(p, server, ready, openLid);
}
BOOL renewGuard(IOPMAssertionID *token, BOOL needed, double seconds) {
  return renewLease(token, needed ? GuardDisplay : GuardOff, seconds);
}
// Acquire the replacement before dropping the old lease. A stalled process
// cannot renew it. Expired IDs are never used to infer current protection.
BOOL renewLease(IOPMAssertionID *token, GuardKind kind, double seconds) {
  return refreshLease(token, GuardOff, kind, seconds);
}
BOOL refreshLease(IOPMAssertionID *token, GuardKind current, GuardKind kind,
                  double seconds) {
  IOPMAssertionID next = kIOPMNullAssertionID;
  if (kind != GuardOff) {
    IOReturn err = IOPMAssertionCreateWithDescription(
        kind != GuardDisplay ? kIOPMAssertionTypePreventUserIdleSystemSleep
                             : kIOPMAssertionTypePreventUserIdleDisplaySleep,
        kind == GuardStandby  ? CFSTR("Dummy-Poko Closed Standby")
        : kind == GuardSystem ? CFSTR("Dummy-Poko Open Lid")
                              : CFSTR("Dummy-Poko Server"),
        NULL, NULL, NULL, seconds, kIOPMAssertionTimeoutActionRelease, &next);
    if (err) {
      os_log_error(OS_LOG_DEFAULT, "Guard acquisition failed: %x", err);
      // A failed refresh must never extend the old deadline or retain a
      // different kind of assertion across a power or lid transition.
      if (current == kind && *token && guardHeld(@(getpid())) == (int)kind)
        return NO;
      next = 0;
    }
  }
  if (*token) {
    IOReturn err = IOPMAssertionRelease(*token);
    if (err)
      os_log_error(OS_LOG_DEFAULT, "Guard release failed: %x", err);
  }
  *token = next;
  return next != 0;
}
static void (*notifyChange)(void);
static void onPower(void *ctx) { notifyChange(); }
static void onLid(void *ctx, io_service_t service, natural_t message,
                  void *arg) {
  notifyChange();
}
static void onDisplay(CGDirectDisplayID i, CGDisplayChangeSummaryFlags flags,
                      void *ctx) {
  notifyChange();
}
void watchPower(void (*changed)(void)) {
  notifyChange = changed;
  CFRunLoopSourceRef source =
      IOPSNotificationCreateRunLoopSource(onPower, NULL);
  if (source) {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, kCFRunLoopCommonModes);
    CFRelease(source);
  }
  CGDisplayRegisterReconfigurationCallback(onDisplay, NULL);
  static IONotificationPortRef port;
  static io_object_t observer;
  port = IONotificationPortCreate(kIOMainPortDefault);
  io_service_t root = IOServiceGetMatchingService(
      kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"));
  if (root && port) {
    IONotificationPortSetDispatchQueue(port, dispatch_get_main_queue());
    IOServiceAddInterestNotification(port, root, kIOGeneralInterest, onLid,
                                     NULL, &observer);
  }
  if (root)
    IOObjectRelease(root);
}

int guardHeld(NSNumber *pid) {
  CFDictionaryRef assertions = NULL;
  if (IOPMCopyAssertionsByProcess(&assertions) != kIOReturnSuccess)
    return -1;
  NSDictionary *byPID = CFBridgingRelease(assertions);
  int held = GuardOff;
  for (NSDictionary *entry in byPID[pid]) {
    if ([entry[(__bridge NSString *)kIOPMAssertionNameKey]
            isEqual:@"Dummy-Poko Server"])
      held |= GuardDisplay;
    if ([entry[(__bridge NSString *)kIOPMAssertionNameKey]
            isEqual:@"Dummy-Poko Closed Standby"])
      held |= GuardStandby;
    if ([entry[(__bridge NSString *)kIOPMAssertionNameKey]
            isEqual:@"Dummy-Poko Open Lid"])
      held |= GuardSystem;
  }
  return held;
}

CableAction cableStep(CableRecovery *r, Power p, BOOL serving, BOOL ready,
                      BOOL asleep, double t) {
  enum { idle, armed, unplugged, settling };
  if (!serving || p.lid != 1 || p.battery < 20 || p.ac < 0) {
    *r = (CableRecovery){0};
    return CableIdle;
  }
  if (!p.ac) {
    if (r->phase == armed || r->phase == settling) {
      r->phase = unplugged;
      r->lost = t;
    }
    return CableIdle;
  }
  if (r->phase == unplugged) {
    if (t >= r->lost && t - r->lost <= 30) {
      r->phase = settling;
      r->restored = t;
      return CableWatch;
    }
    r->phase = idle;
  }
  if (r->phase == settling) {
    double elapsed = t - r->restored;
    if (elapsed >= 0 && elapsed <= 8) {
      // Only an already armed recovery may wake an owned sleeping display.
      if (elapsed < 2 || !(ready || asleep))
        return CableWatch;
      r->phase = armed;
      return CableWake;
    }
    r->phase = idle;
  }
  if (ready)
    r->phase = armed;
  return CableIdle;
}
