// macOS private CoreGraphics API. Build with -fobjc-arc -framework AppKit.
#import "Poko.h"
#import <objc/runtime.h>
@interface VDDescriptor : NSObject
@property(copy) NSString *name;
@property(strong) dispatch_queue_t queue;
@property unsigned vendorID, productID, serialNum, maxPixelsWide, maxPixelsHigh;
@property CGSize sizeInMillimeters;
@property CGPoint redPrimary, greenPrimary, bluePrimary, whitePoint;
@end
@interface VDMode : NSObject
- (instancetype)initWithWidth:(unsigned)w
                       height:(unsigned)h
                  refreshRate:(double)hz;
@end
@interface VDSettings : NSObject
@property(copy) NSArray *modes;
@end
@interface VD : NSObject
- (instancetype)initWithDescriptor:(VDDescriptor *)d;
- (BOOL)applySettings:(VDSettings *)s;
@property(readonly) unsigned displayID;
@end

// Compare individual type encodings, ignoring ABI-specific stack offsets.
BOOL compatible(void) {
  NSDictionary *schema = @{
    @"CGVirtualDisplayDescriptor" : @{
      @"setName:" : @"v@",
      @"setQueue:" : @"v@",
      @"setVendorID:" : @"vI",
      @"setProductID:" : @"vI",
      @"setSerialNum:" : @"vI",
      @"setMaxPixelsWide:" : @"vI",
      @"setMaxPixelsHigh:" : @"vI",
      @"setSizeInMillimeters:" : @"vS",
      @"setRedPrimary:" : @"vP",
      @"setGreenPrimary:" : @"vP",
      @"setBluePrimary:" : @"vP",
      @"setWhitePoint:" : @"vP"
    },
    @"CGVirtualDisplayMode" : @{@"initWithWidth:height:refreshRate:" : @"@IId"},
    @"CGVirtualDisplaySettings" : @{@"setModes:" : @"v@"},
    @"CGVirtualDisplay" : @{
      @"initWithDescriptor:" : @"@@",
      @"applySettings:" : @"B@",
      @"displayID" : @"I"
    }
  };
  for (NSString *key in schema) {
    Class cls = NSClassFromString(key);
    if (!cls)
      return NO;
    for (NSString *selector in schema[key]) {
      NSMethodSignature *sig = [cls
          instanceMethodSignatureForSelector:NSSelectorFromString(selector)];
      NSString *expected = schema[key][selector];
      if (!sig || sig.numberOfArguments != expected.length + 1)
        return NO;
      for (NSUInteger i = 0; i < expected.length; i++) {
        const char *actual =
            i ? [sig getArgumentTypeAtIndex:i + 1] : sig.methodReturnType;
        char code = [expected characterAtIndex:i];
        char scalar[] = {code, 0};
        if (strcmp(actual, code == 'S'   ? @encode(CGSize)
                           : code == 'P' ? @encode(CGPoint)
                                         : scalar))
          return NO;
      }
    }
  }
  return YES;
}

BOOL existingDisplay(void) {
  CGDirectDisplayID ids[32];
  uint32_t n = 0;
  if (CGGetOnlineDisplayList(32, ids, &n))
    return YES;
  for (unsigned j = 0; j < n; j++) {
    unsigned i = ids[j];
    if (CGDisplayVendorNumber(i) == 0x1234 && CGDisplayModelNumber(i) == 1080 &&
        CGDisplaySerialNumber(i) == 7319)
      return YES;
  }
  return NO;
}
unsigned identifier(id display) { return [(VD *)display displayID]; }
BOOL setRate(id display, unsigned hz) {
  unsigned i = identifier(display);
  if (!i)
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
      ok = CGDisplaySetDisplayMode(i, m, NULL) == kCGErrorSuccess;
      break;
    }
  }
  CFRelease(modes);
  return ok;
}
static BOOL configure(id display, unsigned hz) {
  VDMode *mode = [(VDMode *)[NSClassFromString(@"CGVirtualDisplayMode") alloc]
      initWithWidth:1920
             height:1080
        refreshRate:hz];
  VDSettings *s = [NSClassFromString(@"CGVirtualDisplaySettings") new];

  if (!mode || !s)
    return NO;
  VDMode *other = [(VDMode *)[NSClassFromString(@"CGVirtualDisplayMode") alloc]
      initWithWidth:1920
             height:1080
        refreshRate:90 - hz];
  if (!other)
    return NO;
  s.modes = @[ mode, other ];
  return [(VD *)display applySettings:s];
}
id createDisplay(unsigned hz) {
  if (!compatible() || existingDisplay())
    return nil;
  VDDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
  d.name = @"Server Display";
  d.queue = dispatch_get_main_queue();
  d.vendorID = 0x1234;
  d.productID = 1080;
  d.serialNum = 7319;
  d.maxPixelsWide = 1920;
  d.maxPixelsHigh = 1080;
  d.sizeInMillimeters = CGSizeMake(531, 299);
  d.redPrimary = CGPointMake(.64, .33);
  d.greenPrimary = CGPointMake(.30, .60);
  d.bluePrimary = CGPointMake(.15, .06);
  d.whitePoint = CGPointMake(.3127, .329);

  VD *v = [(VD *)[NSClassFromString(@"CGVirtualDisplay") alloc]
      initWithDescriptor:d];
  return configure(v, hz) ? v : nil;
}
BOOL separate(unsigned i) {
  CGDirectDisplayID ids[16];
  uint32_t n = 0;
  if (CGGetOnlineDisplayList(16, ids, &n))
    return NO;
  CGDisplayConfigRef cfg;
  if (CGBeginDisplayConfiguration(&cfg))
    return NO;
  for (unsigned j = 0; j < n; j++) {
    if (ids[j] == i || CGDisplayMirrorsDisplay(ids[j]) == i) {
      if (CGConfigureDisplayMirrorOfDisplay(cfg, ids[j],
                                            kCGNullDirectDisplay)) {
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
