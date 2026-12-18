// Experimental ABI observed on 25G83 arm64 only. Build separately from the app.
#import "Poko.h"
#import <dlfcn.h>
#import <sys/sysctl.h>
typedef void *(*Create)(NSDictionary *, dispatch_queue_t, void *, void *,
                        CGDirectDisplayID *);
typedef BOOL (*Apply)(void *, NSDictionary *);
typedef void (*Destroy)(void *);
@interface ProbeDisplay : NSObject {
@public
  CGDirectDisplayID displayID;
}
@property void *handle;
@property Destroy destroy;
@end
@implementation ProbeDisplay
- (void)dealloc {
  if (_handle)
    _destroy(_handle);
}
@end
static NSDictionary *mode(unsigned hz) {
  return @{
    @"CDVirtualDisplayModeWidth" : @1920u,
    @"CDVirtualDisplayModeHeight" : @1080u,
    @"CDVirtualDisplayModeRefreshRate" : @((double)hz),
    @"CDVirtualDisplayModeEOTF" : @0u
  };
}
static void *library(void) {
  static void *lib;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    lib = dlopen("/System/Library/Frameworks/CoreDisplay.framework/CoreDisplay",
                 RTLD_LOCAL | RTLD_LAZY);
  });
  return lib;
}
static BOOL hasSymbols(void);
BOOL compatibleB(void) {
#if !defined(__arm64__)
  return NO;
#endif
  char build[64] = {0};
  size_t len = sizeof build;
  if (sysctlbyname("kern.osversion", build, &len, NULL, 0) ||
      strcmp(build, "25G83"))
    return NO;
  return hasSymbols();
}
static BOOL hasSymbols(void) {
  void *lib = library();
  if (!lib)
    return NO;
  return dlsym(lib, "CDVirtualDisplayCreateWithOptions") &&
         dlsym(lib, "CDVirtualDisplayApplySettingsDictionary") &&
         dlsym(lib, "CDVirtualDisplayDestroy");
}
id createDisplayB(unsigned hz) {
  if (!compatibleB())
    return nil;
  void *lib = library();
  Create create = dlsym(lib, "CDVirtualDisplayCreateWithOptions");
  Apply apply = dlsym(lib, "CDVirtualDisplayApplySettingsDictionary");
  Destroy destroy = dlsym(lib, "CDVirtualDisplayDestroy");
  if (!create || !apply || !destroy)
    return nil;
  NSDictionary *info = @{
    @"DisplayVendorID" : @4660u,
    @"DisplayProductID" : @1080u,
    @"DisplaySerialNumber" : @7319u,
    @"DisplayRedPointX" : @0.64,
    @"DisplayRedPointY" : @0.33,
    @"DisplayGreenPointX" : @0.30,
    @"DisplayGreenPointY" : @0.60,
    @"DisplayBluePointX" : @0.15,
    @"DisplayBluePointY" : @0.06,
    @"DisplayWhitePointX" : @0.3127,
    @"DisplayWhitePointY" : @0.329
  };
  NSDictionary *options = @{
    @"VirtualDisplayHorizontalImageSize" : @531.0,
    @"VirtualDisplayVerticalImageSize" : @299.0,
    @"VirtualDisplayMaxPixelsWide" : @1920u,
    @"VirtualDisplayMaxPixelsHigh" : @1080u,
    @"VirtualDisplayName" : @"Server Display",
    @"com.apple.windowserver.virtualDisplayInfoDictionary" : info
  };
  ProbeDisplay *d = [ProbeDisplay new];
  d.destroy = destroy;

  d.handle = create(options, dispatch_get_main_queue(), NULL,
                    (__bridge void *)d, &d->displayID);
  if (!d.handle || !d->displayID)
    return nil;

  NSDictionary *settings = @{
    @"CDVirtualDisplayHiDPIMode" : @2u,
    @"CDVirtualDisplayIsReferenceKey" : @NO,
    @"CDVirtualDisplayModeList" : @[ mode(hz), mode(90 - hz) ],
    @"CDVirtualDisplayRefreshDeadlineKey" : @0.0,
    @"CDVirtualDisplayRotationMode" : @0u
  };
  if (!apply(d.handle, settings))
    return nil;
  return d;
}
unsigned identifierB(id d) { return d ? ((ProbeDisplay *)d)->displayID : 0; }
