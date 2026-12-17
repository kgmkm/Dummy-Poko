// macOS private CoreGraphics API. Build with -fobjc-arc -framework AppKit.
#import <AppKit/AppKit.h>
@interface VDDescriptor:NSObject
@property(copy) NSString *name;
@property(strong) dispatch_queue_t queue;
@property unsigned vendorID,productID,serialNum,maxPixelsWide,maxPixelsHigh;
@property CGSize sizeInMillimeters;
@property CGPoint redPrimary,greenPrimary,bluePrimary,whitePoint;
@end
@interface VDMode:NSObject
-(instancetype)initWithWidth:(unsigned)w height:(unsigned)h refreshRate:(double)hz;
@end
@interface VDSettings:NSObject
@property(copy) NSArray *modes;
@end
@interface VD:NSObject
-(instancetype)initWithDescriptor:(VDDescriptor*)d;
-(BOOL)applySettings:(VDSettings*)s;
@property(readonly) unsigned displayID;
@end
int main(void){ @autoreleasepool {
 VDDescriptor *d=[NSClassFromString(@"CGVirtualDisplayDescriptor") new];
 d.name=@"Server Display"; d.queue=dispatch_get_main_queue();
 d.vendorID=0x1234; d.productID=1080; d.serialNum=7319;
 d.maxPixelsWide=1920; d.maxPixelsHigh=1080;
 d.sizeInMillimeters=CGSizeMake(531,299);
 d.redPrimary=CGPointMake(.64,.33); d.greenPrimary=CGPointMake(.30,.60);
 d.bluePrimary=CGPointMake(.15,.06); d.whitePoint=CGPointMake(.3127,.329);
 VDMode *mode=[(VDMode*)[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:1920 height:1080 refreshRate:60];
 VDSettings *s=[NSClassFromString(@"CGVirtualDisplaySettings") new];
 if(!mode || !s || !d) return 1;
 s.modes=@[mode];
 __attribute__((objc_precise_lifetime)) VD *v=[(VD*)[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
 if(![v applySettings:s]) { NSLog(@"Display setup failed"); return 2; }
 unsigned i=v.displayID;
 [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1]];
 if(CGDisplayIsInMirrorSet(i)){
   CGDirectDisplayID ids[16]; uint32_t n=0;
   if(CGGetOnlineDisplayList(16,ids,&n)) return 3;
   CGDisplayConfigRef cfg;
   if(CGBeginDisplayConfiguration(&cfg)) return 4;
   for(unsigned j=0;j<n;j++){
     if(ids[j]==i || CGDisplayMirrorsDisplay(ids[j])==i){
       if(CGConfigureDisplayMirrorOfDisplay(cfg,ids[j],kCGNullDirectDisplay)){
         CGCancelDisplayConfiguration(cfg); return 5;
       }
     }
   }
   if(CGCompleteDisplayConfiguration(cfg,kCGConfigureForAppOnly)) return 6;
   [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1]];
 }
 CGRect b=CGDisplayBounds(i);
 NSLog(@"ID=%u active=%d builtin=%d mirrored=%d bounds=%.0f,%.0f %.0fx%.0f screens=%lu",i,CGDisplayIsActive(i),CGDisplayIsBuiltin(i),CGDisplayIsInMirrorSet(i),b.origin.x,b.origin.y,b.size.width,b.size.height,(unsigned long)NSScreen.screens.count);
 [[NSRunLoop mainRunLoop] run];
 return 0;
}}
