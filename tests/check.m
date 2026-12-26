#import "Poko.h"
#include <assert.h>
int main(int argc, char **argv) {
  @autoreleasepool {
    for (int lid = -1; lid <= 1; lid++)
      for (int ac = -1; ac <= 1; ac++)
        for (int b = -1; b <= 21; b++)
          for (int s = 0; s < 2; s++)
            for (int h = 0; h < 2; h++) {
              Power p = {lid, ac, b};
              assert(guardFor(p, s, h, NO) ==
                     (eligible(p, s, h) ? GuardDisplay : GuardOff));
              assert(guardFor(p, s, h, YES) ==
                     (lid == 0 && ac == 1 && b >= 20 ? GuardSystem
                      : eligible(p, s, h)            ? GuardDisplay
                                                     : GuardOff));
              assert(serverGuard(p, s, h, !h, NO) ==
                     (s && lid == 1 && ac == 1 && b >= 20
                          ? (h ? GuardDisplay : GuardStandby)
                          : GuardOff));
              assert(serverGuard(p, s, NO, NO, NO) == GuardOff);
              assert(eligible(p, s, h) ==
                     (lid == 1 && ac == 1 && b >= 20 && s && h));
            }
    Power ac = {1, 1, 94}, battery = {1, 0, 94};
    BOOL low = NO;
    assert(batteryAllowsGuard(20, &low));
    for (int b = 19; b < 22; b++)
      assert(!batteryAllowsGuard(b, &low));
    assert(!batteryAllowsGuard(-1, &low) && low);
    assert(batteryAllowsGuard(22, &low) && !low);
    assert(batteryAllowsGuard(20, &low));
    assert(!batteryAllowsGuard(-1, &low));
    CableRecovery cable = {0};
    assert(cableStep(&cable, ac, YES, YES, NO, 0) == CableIdle);
    assert(cableStep(&cable, battery, YES, NO, NO, 1) == CableIdle);
    assert(cableStep(&cable, ac, YES, NO, NO, 4) == CableWatch);
    assert(cableStep(&cable, ac, YES, YES, NO, 5) == CableWatch);
    assert(cableStep(&cable, ac, YES, YES, NO, 6) == CableWake);
    assert(cableStep(&cable, ac, YES, YES, NO, 7) == CableIdle);
    // AC returns, then the display goes back to sleep one second later.
    CableRecovery h3 = {0};
    assert(cableStep(&h3, ac, YES, NO, YES, 0) == CableIdle);
    assert(cableStep(&h3, battery, YES, NO, YES, 1) == CableIdle);
    assert(cableStep(&h3, ac, YES, NO, YES, 4) == CableIdle);
    assert(cableStep(&h3, ac, YES, YES, NO, 5) == CableIdle);
    assert(cableStep(&h3, battery, YES, NO, YES, 6) == CableIdle);
    assert(cableStep(&h3, ac, YES, YES, NO, 11) == CableWatch);
    assert(cableStep(&h3, ac, YES, NO, YES, 12) == CableWatch);
    assert(cableStep(&h3, ac, YES, NO, YES, 13) == CableWake);
    assert(cableStep(&h3, ac, YES, NO, YES, 14) == CableIdle);
    assert(cableStep(&h3, ac, YES, YES, NO, 15) == CableIdle);
    for (int test = 0; test < 7; test++) {
      cableStep(&cable, ac, YES, YES, NO, 10);
      cableStep(&cable, battery, YES, NO, NO, 11);
      Power restored = ac;
      if (test == 0)
        restored.lid = 0;
      if (test == 1)
        restored.ac = -1;
      if (test == 2)
        restored.battery = 19;
      double t = test == 3 ? 45 : 14;
      cableStep(&cable, restored, test != 4, YES, NO, t);
      double checkAt = t + (test == 6 ? 10 : 3);
      CableRecovery sleeping = cable;
      assert(cableStep(&cable, ac, YES, test != 5, NO, checkAt) != CableWake);
      if (test != 5) // Case 5 models an unavailable display, not sleep.
        assert(cableStep(&sleeping, ac, YES, NO, YES, checkAt) != CableWake);
      assert(cableStep(&cable, ac, YES, YES, NO, t + 12) == CableIdle);
    }
    assert([resolveBackend(@"Auto", YES, YES) isEqual:@"A"]);
    assert([resolveBackend(@"Auto", NO, YES) isEqual:@"B"]);
    assert([resolveBackend(@"Auto", NO, NO) isEqual:@"Unavailable"]);
    assert([resolveBackend(@"A", NO, YES) isEqual:@"A"]);
    assert([resolveBackend(@"B", YES, NO) isEqual:@"B"]);
    assert([resolveBackend(@"invalid", YES, YES) isEqual:@"Unavailable"]);
    chooseBackend(@"Auto");
    if (!compatible())
      return 11;
    Power p = readPower();
    printf("lid=%d ac=%d battery=%d\n", p.lid, p.ac, p.battery);
    if (argc == 2 && !strcmp(argv[1], "lease")) {
      IOPMAssertionID t = 0;
      assert(renewLease(&t, GuardSystem, 4));
      sleep(1);
      assert(guardHeld(@(getpid())) == GuardSystem);
      sleep(5);
      assert(guardHeld(@(getpid())) == GuardOff);
      t = 0;
      assert(renewLease(&t, GuardStandby, 4));
      sleep(1);
      assert(guardHeld(@(getpid())) == GuardStandby);
      assert(refreshLease(&t, GuardStandby, GuardDisplay, 4));
      sleep(1);
      assert(guardHeld(@(getpid())) == 1);
      sleep(6);
      assert(guardHeld(@(getpid())) == 0);
      assert(renewGuard(&t, YES, 4));
      renewGuard(&t, NO, 4);
      assert(guardHeld(@(getpid())) == 0);
    }
    if (argc == 2 && !strcmp(argv[1], "display")) {
      assert(p.lid == 0 && !existingDisplay());
      id v = createDisplay(30);
      assert(v);
      for (unsigned hz = 30; hz <= 60; hz += 30) {
        if (hz == 60)
          assert(setRate(v, hz));
        [[NSRunLoop mainRunLoop]
            runUntilDate:[NSDate dateWithTimeIntervalSinceNow:2]];
        unsigned i = identifier(v);
        if (CGDisplayIsInMirrorSet(i)) {
          assert(separate(i));
          sleep(1);
        }
        if (![health(i, hz) isEqual:@"Ready"]) {
          assert(setRate(v, hz));
          sleep(1);
        }
        NSLog(@"%u Hz: %@", hz, health(i, hz));
        assert([health(i, hz) isEqual:@"Ready"]);
      }
    }
  }
}
