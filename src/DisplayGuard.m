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
BOOL renewGuard(IOPMAssertionID *token, BOOL needed, double seconds) {
  return renewLease(token, needed ? GuardDisplay : GuardOff, seconds);
}
// Acquire the replacement before dropping the old lease. A stalled process
// cannot renew it. Expired IDs are never used to infer current protection.
BOOL renewLease(IOPMAssertionID *token, GuardKind kind, double seconds) {
  IOPMAssertionID next = kIOPMNullAssertionID;
  if (kind != GuardOff) {
    IOReturn err = IOPMAssertionCreateWithDescription(
        kind == GuardSystem ? kIOPMAssertionTypePreventUserIdleSystemSleep
                            : kIOPMAssertionTypePreventUserIdleDisplaySleep,
        kind == GuardSystem ? CFSTR("Dummy-Poko Open Lid")
                            : CFSTR("Dummy-Poko Server"),
        NULL, NULL, NULL, seconds, kIOPMAssertionTimeoutActionRelease, &next);
    if (err) {
      os_log_error(OS_LOG_DEFAULT, "Guard acquisition failed: %x", err);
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
            isEqual:@"Dummy-Poko Open Lid"])
      held |= GuardSystem;
  }
  return held;
}

CableAction cableStep(CableRecovery *r, Power p, BOOL serving, BOOL usable,
                      double t) {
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
      if (elapsed < 2 || !usable)
        return CableWatch;
      r->phase = armed;
      return CableWake;
    }
    r->phase = idle;
  }
  if (usable)
    r->phase = armed;
  return CableIdle;
}
