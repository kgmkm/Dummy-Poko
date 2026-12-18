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
BOOL compatibleA(void) {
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

unsigned identifierA(id display) { return [(VD *)display displayID]; }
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
id createDisplayA(unsigned hz) {
  if (!compatibleA() || existingDisplay())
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
