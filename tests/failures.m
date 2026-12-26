// Inject failures at the OS boundary. No real display or power changes.
#import "Poko.h"
#import <IOKit/ps/IOPSKeys.h>
#import <IOKit/ps/IOPowerSources.h>
#include <assert.h>
#import <os/log.h>

static int releases;
static IOReturn releaseTestToken(IOPMAssertionID token) {
  assert(token == 42);
  releases++;
  return kIOReturnSuccess;
}
static IOReturn fakeAssertions(CFDictionaryRef *out) {
  NSDictionary *entry =
      @{(__bridge NSString *)kIOPMAssertionNameKey : @"Dummy-Poko Server"};
  *out = CFBridgingRetain(@{@(getpid()) : @[ entry ]});
  return kIOReturnSuccess;
}
#define IOPMAssertionCreateWithDescription(...) kIOReturnError
#define IOPMAssertionRelease releaseTestToken
#define IOPMCopyAssertionsByProcess fakeAssertions
#import "../src/DisplayGuard.m"

static int listError, writes;
static unsigned serial;
static CGError list(uint32_t cap, CGDirectDisplayID *ids, uint32_t *n) {
  *n = 1;
  ids[0] = 99;
  return listError;
}
unsigned identifier(id d) { return 99; }
#define CGGetOnlineDisplayList list
#define CGDisplayIsBuiltin(d) false
#define CGDisplayIsOnline(d) true
#define CGDisplayVendorNumber(d) 0x1234
#define CGDisplayModelNumber(d) 1080
#define CGDisplaySerialNumber(d) serial
#define CGDisplayCopyAllDisplayModes(d, opts) (writes++, NULL)
#define CGBeginDisplayConfiguration(cfg) (writes++, kCGErrorFailure)
#import "../src/DisplayChecks.m"

int main(void) {
  @autoreleasepool {
    IOPMAssertionID t = 42;
    assert(!refreshLease(&t, GuardDisplay, GuardDisplay, 60));
    assert(t == 42 && releases == 0);
    assert(!refreshLease(&t, GuardDisplay, GuardStandby, 60));
    assert(!t && releases == 1);
    t = 42;
    refreshLease(&t, GuardDisplay, GuardOff, 60);
    assert(!t && releases == 2);
    listError = kCGErrorFailure;
    assert(screenPresence() == ScreenUnknown && existingDisplay());
    listError = 0;
    assert(screenPresence() == ScreenAbsent);
    assert([health(99, 30) isEqual:@"Identity mismatch"]);
    assert(!separate(99) && !setRate(nil, 30) && writes == 0);
    serial = 7319;
    assert(screenPresence() == ScreenPresent);
    puts("Lease refresh failure, transition, enumeration and identity checks "
         "passed");
  }
}
