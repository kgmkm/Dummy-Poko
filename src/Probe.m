#import "Poko.h"
#import <signal.h>
#import <sys/sysctl.h>

// Run only in the short-lived child. No launch agents, preference writes or
// persistent display configuration. OS reclaims the child's display on exit.
static BOOL settle(id v, unsigned i, unsigned hz) {
  int consecutive = 0;
  for (int n = 0; n < 25; n++) {
    [[NSRunLoop mainRunLoop]
        runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
    if (readPower().lid != 0)
      return NO;
    NSString *s = health(i, hz);
    if (getenv("POKO_PROBE_TRACE"))
      fprintf(stderr, "display=%u requested=%u sample=%d state=%s\n", i, hz, n,
              s.UTF8String);
    if ([s isEqual:@"Ready"]) {
      if (++consecutive == 4)
        return YES;
      continue;
    }
    consecutive = 0;
    if (n == 3 && [s isEqual:@"Mirrored"])
      separate(i);
    if (n == 8 || n == 15)
      setRate(v, hz);
  }
  return NO;
}
// Cue only after the temporary screen has settled. Keep it alive while
// waiting for the lid to reopen. The user always has a silent fallback.
static void tick(void) {
  [[NSRunLoop mainRunLoop]
      runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
}
static double wall(void) { return NSDate.date.timeIntervalSince1970; }
static void cue(NSString *name) {
  NSSound *sound = [NSSound soundNamed:name];
  if (!sound || ![sound play])
    NSBeep();
}
static int lidTrial(unsigned i) {
  Power p = readPower();
  if (p.lid != 0 || p.ac != 1 || p.battery < 20)
    return 16;
  cue(@"Ping");
  double deadline = wall() + 15;
  do {
    tick();
    p = readPower();
    if (p.ac != 1 || p.lid < 0)
      return 16;
  } while (!p.lid && wall() < deadline);
  if (!p.lid)
    return 17;
  alarm(31);
  double start = wall(), last = start, stable = 0;
  IOPMAssertionID t = 0;
  int code = 18;
  while (wall() - start < 22) {
    tick();
    double current = wall();
    if (current - last > 2 || current < last)
      break;
    last = current;
    p = readPower();
    if (p.lid != 1 || p.ac != 1 || p.battery < 20)
      break;
    BOOL ready = [health(i, 60) isEqual:@"Ready"];
    if (!ready) {
      if (stable || current - start > 4)
        break;
      continue;
    }
    if (!stable) {
      if (!renewGuard(&t, YES, 31)) {
        code = 15;
        break;
      }
      stable = current;
    }
    if (current - stable >= 17 && guardHeld(@(getpid())) == 1) {
      code = 0;
      break;
    }
  }
  if (code != 0)
    renewGuard(&t, NO, 4);
  cue(@"Glass");
  while (wall() - start < 30) {
    Power sample = readPower();
    if (sample.lid != 1)
      break;
    if (sample.ac != 1 || sample.battery < 20) {
      renewGuard(&t, NO, 4);
      code = 18;
    }
    tick();
  }
  if (readPower().lid != 0)
    code = 19;
  renewGuard(&t, NO, 4);
  return code;
}

int probeWorker(BOOL lid) {
  signal(SIGALRM, SIG_DFL);
  alarm(lid ? 55 : 24);
  if (readPower().lid != 0 || existingDisplay())
    return 10;
  if (!compatible())
    return 11;
  __attribute__((objc_precise_lifetime)) id v = createDisplay(60);
  if (!v)
    return 12;
  unsigned i = identifier(v);
  if (!settle(v, i, 60))
    return 13;
  if (lid)
    return lidTrial(i);
  if (!setRate(v, 30) || !settle(v, i, 30))
    return 14;
  IOPMAssertionID t = 0;
  if (!renewGuard(&t, YES, 4))
    return 15;
  BOOL held = guardHeld(@(getpid())) == 1;
  renewGuard(&t, NO, 4);
  if (!held || guardHeld(@(getpid())) != 0)
    return 15;
  return 0;
}

static NSDictionary *layout(void) {
  CGDirectDisplayID ids[32];
  uint32_t count = 0;
  if (CGGetOnlineDisplayList(32, ids, &count) || !count || count >= 32)
    return nil;
  NSMutableDictionary *screens = [NSMutableDictionary dictionary];
  for (unsigned j = 0; j < count; j++) {
    unsigned i = ids[j];
    CGDisplayModeRef mode = CGDisplayCopyDisplayMode(i);
    if (!mode)
      return nil;
    double hz = CGDisplayModeGetRefreshRate(mode);
    CGDisplayModeRelease(mode);
    // macOS reports zero when there is no fixed nominal rate.
    screens[@(i)] = @[
      @(lround(hz)), NSStringFromRect(CGDisplayBounds(i)),
      @(CGDisplayMirrorsDisplay(i)), @(CGDisplayIsMain(i)),
      @(CGDisplayPixelsWide(i)), @(CGDisplayPixelsHigh(i))
    ];
  }
  return screens;
}
static NSString *model(void) {
  char name[96] = {0};
  size_t len = sizeof name;
  if (sysctlbyname("hw.model", name, &len, NULL, 0) != 0)
    return @"unknown";
  return [NSString stringWithUTF8String:name] ?: @"unknown";
}
NSString *probeVersion(void) {
  return [NSString
      stringWithFormat:@"%@ (build %@) / macOS %@",
                       NSBundle.mainBundle
                               .infoDictionary[@"CFBundleShortVersionString"]
                           ?: @"dev",
                       NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]
                           ?: @"local",
                       NSProcessInfo.processInfo.operatingSystemVersionString];
}
static NSDictionary *result(NSString *outcome, NSString *restore) {
  return @{
    @"model" : model(),
    @"backend" : backend(),
    @"version" : probeVersion(),
    @"result" : outcome,
    @"layout" : restore
  };
}
NSString *probeSummary(NSDictionary *r) {
  if (!r)
    return @"Not tested";
  return [NSString
      stringWithFormat:@"Dummy-Poko %@\nBackend: %@\nModel: %@\nOpen-lid "
                       @"check: %@\nScreen layout: "
                       @"%@\nClosed-lid check: %@\nRemote access: untested",
                       r[@"version"], r[@"backend"], r[@"model"], r[@"result"],
                       r[@"layout"], r[@"lid"] ?: @"untested"];
}
NSDictionary *runProbe(BOOL lid) {
  NSDictionary *before = layout();
  if (!before || readPower().lid != 0 || existingDisplay() ||
      !CGDisplayIsBuiltin(CGMainDisplayID()) ||
      CGDisplayIsAsleep(CGMainDisplayID()))
    return result(
        @"SKIP: open lid, use built-in main screen and stop other instances",
        @"unchanged");
  NSTask *task = [NSTask new];
  task.executableURL = NSBundle.mainBundle.executableURL;
  task.arguments = @[ lid ? @"lid-worker" : @"probe-worker" ];
#if !defined(ONLY_A) && !defined(ONLY_B)
  task.arguments = [task.arguments arrayByAddingObject:backend()];
#endif

  // A second deadline in the parent covers hangs before worker main().
  dispatch_semaphore_t done = dispatch_semaphore_create(0);
  task.terminationHandler = ^(NSTask *finished) {
    dispatch_semaphore_signal(done);
  };
  if (![task launchAndReturnError:nil])
    return result(@"FAIL: launch", @"unchanged");
  BOOL timeout = dispatch_semaphore_wait(
                     done, dispatch_time(DISPATCH_TIME_NOW,
                                         (lid ? 56 : 25) * NSEC_PER_SEC)) != 0;
  if (timeout && task.running)
    kill(task.processIdentifier, SIGKILL);
  NSString *outcome = @"FAIL: worker exited unexpectedly";
  if (timeout ||
      (task.terminationReason == NSTaskTerminationReasonUncaughtSignal &&
       task.terminationStatus == SIGALRM))
    outcome = @"FAIL: timeout";
  else if (task.terminationReason == NSTaskTerminationReasonExit) {
    NSDictionary *codes = @{
      @16 : @"SKIP: check lid, AC and battery",
      @17 : @"SKIP: lid not closed",
      @18 : @"INCONCLUSIVE: interrupted or unstable",
      @19 : @"INCONCLUSIVE: reopen timeout",
      @0 : lid ? @"PASS: 60 Hz and guard stable for 17 s"
               : @"PASS: 1080p 60/30 Hz, guard acquire/release",
      @10 : @"SKIP: preconditions changed",
      @11 : @"FAIL: API compatibility",
      @12 : @"FAIL: screen creation",
      @13 : @"FAIL: 60 Hz or lid changed",
      @14 : @"FAIL: 30 Hz or lid changed",
      @15 : @"FAIL: guard"
    };
    outcome = codes[@(task.terminationStatus)] ?: outcome;
  }
  for (int n = 0; n < 15; n++) {
    usleep(200000);
    if (!existingDisplay() && [before isEqual:layout()])
      return result(outcome, @"matched");
  }
  return result(outcome, @"CHECK MANUALLY");
}
BOOL needsProbe(NSDictionary *r) {
  return !r || [r[@"result"] hasPrefix:@"SKIP:"] ||
         ![r[@"version"] isEqual:probeVersion()];
}
BOOL passed(NSDictionary *r) {
  return [r[@"backend"] isEqual:backend()] &&
         [r[@"result"] hasPrefix:@"PASS:"] &&
         [r[@"layout"] isEqual:@"matched"] &&
         [r[@"version"] isEqual:probeVersion()];
}
