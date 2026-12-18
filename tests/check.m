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
              assert(eligible(p, s, h) ==
                     (lid == 1 && ac == 1 && b >= 20 && s && h));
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
      assert(renewGuard(&t, YES, 4));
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
