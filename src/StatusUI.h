#import "Poko.h"

static inline NSString *label(NSString *ja, NSString *en) {
  return [NSLocale.preferredLanguages.firstObject hasPrefix:@"ja"] ? ja : en;
}
@interface PokoStatus : NSObject
@property NSInteger mode;
@property BOOL testing, warning, guarded, systemAwake;
@property(copy) NSString *state, *driver, *modeName;
@property unsigned hz;
@property Power power;
- (void)paint:(NSStatusBarButton *)button
       mascot:(NSImage *)icon
      compact:(BOOL)compact;
- (NSView *)header;
@end
