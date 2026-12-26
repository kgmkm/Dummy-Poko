#import "Poko.h"
BOOL matchesDisplay(unsigned i) {
  return i && !CGDisplayIsBuiltin(i) && CGDisplayVendorNumber(i) == 0x1234 &&
         CGDisplayModelNumber(i) == 1080 && CGDisplaySerialNumber(i) == 7319;
}
ScreenPresence screenPresence(void) {
  CGDirectDisplayID ids[32];
  uint32_t n = 0;
  if (CGGetOnlineDisplayList(32, ids, &n) || !n || n >= 32)
    return ScreenUnknown;
  for (unsigned j = 0; j < n; j++) {
    unsigned i = ids[j];
    if (matchesDisplay(i))
      return ScreenPresent;
  }
  return ScreenAbsent;
}
// Probe and backend preflight must fail closed on an indeterminate list.
BOOL existingDisplay(void) { return screenPresence() != ScreenAbsent; }
BOOL setRate(id display, unsigned hz) {
  unsigned i = identifier(display);
  if (!matchesDisplay(i))
    return NO;
  CFArrayRef modes = CGDisplayCopyAllDisplayModes(i, NULL);
  if (!modes)
    return NO;
  BOOL ok = NO;
  for (CFIndex j = 0; j < CFArrayGetCount(modes); j++) {
    CGDisplayModeRef m = (CGDisplayModeRef)CFArrayGetValueAtIndex(modes, j);
    if (CGDisplayModeGetPixelWidth(m) == 1920 &&
        CGDisplayModeGetPixelHeight(m) == 1080 &&
        fabs(CGDisplayModeGetRefreshRate(m) - hz) < 0.5) {
      ok = matchesDisplay(i) &&
           CGDisplaySetDisplayMode(i, m, NULL) == kCGErrorSuccess;
      break;
    }
  }
  CFRelease(modes);
  return ok;
}
BOOL separate(unsigned i) {
  if (!matchesDisplay(i))
    return NO;
  CGDirectDisplayID ids[16];
  uint32_t n = 0;
  if (CGGetOnlineDisplayList(16, ids, &n))
    return NO;
  CGDisplayConfigRef cfg;
  if (CGBeginDisplayConfiguration(&cfg))
    return NO;
  for (unsigned j = 0; j < n; j++) {
    if (ids[j] == i || CGDisplayMirrorsDisplay(ids[j]) == i) {
      if (!matchesDisplay(i) || CGConfigureDisplayMirrorOfDisplay(
                                    cfg, ids[j], kCGNullDirectDisplay)) {
        CGCancelDisplayConfiguration(cfg);
        return NO;
      }
    }
  }
  if (CGCompleteDisplayConfiguration(cfg, kCGConfigureForAppOnly))
    return NO;

  return YES;
}
NSString *health(unsigned i, unsigned hz) {
  if (!i || !CGDisplayIsOnline(i))
    return @"Offline";
  if (!matchesDisplay(i))
    return @"Identity mismatch";
  if (CGDisplayIsInMirrorSet(i))
    return @"Mirrored";
  if (CGDisplayIsAsleep(i))
    return @"Asleep";
  if (!CGDisplayIsActive(i))
    return @"Inactive";
  CGDisplayModeRef mode = CGDisplayCopyDisplayMode(i);
  if (!mode)
    return @"No mode";
  double rate = CGDisplayModeGetRefreshRate(mode);
  size_t w = CGDisplayModeGetPixelWidth(mode),
         h = CGDisplayModeGetPixelHeight(mode);
  CGDisplayModeRelease(mode);
  if (w != 1920 || h != 1080 || fabs(rate - hz) > 0.5)
    return [NSString stringWithFormat:@"%zux%zu %.1f Hz", w, h, rate];
  return @"Ready";
}
