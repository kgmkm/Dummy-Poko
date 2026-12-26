// Exercise menu construction without registering a second status item or
// starting the application's display/power controllers.
#import "Poko.h"
static unsigned simulatedRate, creations;
static NSString *fault;
static ScreenPresence mockPresence;
#define screenPresence() mockPresence
#define compatible() YES
static BOOL failCreation;
static unsigned rateWrites;
#define createDisplay(hz) (creations++, failCreation ? nil : [NSObject new])
#define setRate(d, h) (++rateWrites)

static NSString *fakeHealth(unsigned i, unsigned rate) {
  if (fault)
    return fault;
  return simulatedRate == rate ? @"Ready" : @"Mirrored";
}
#define health fakeHealth
#define identifier(d) 33u
#define main pokoApplicationMain
#import "../src/Menu.m"
#undef main
#undef health
#undef identifier
#include <assert.h>
@interface TestItem : NSObject
@property(strong) NSMenu *menu;
@end
@implementation TestItem
@end

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    for (unsigned rate = 30; rate <= 60; rate += 30) {
      Menu *m = [Menu new];
      [m setValue:@2 forKey:@"mode"];
      [m setValue:@30 forKey:@"hz"];
      [m setValue:@3 forKey:@"attempts"];
      [m setValue:@1 forKey:@"failures"];
      [m setValue:[NSObject new] forKey:@"display"];
      simulatedRate = 0;
      assert([[m inspect] containsString:@"paused"]);
      assert([[m inspect] containsString:@"paused"]);
      simulatedRate = rate;
      assert([[m inspect] isEqual:rate == 30 ? @"Ready" : @"Running at 60 Hz"]);
      assert(![[m valueForKey:@"repairsPaused"] boolValue]);
      assert([[m valueForKey:@"attempts"] intValue] == 3);
      [m setValue:@(now() - 61) forKey:@"healthySince"];
      [m setValue:@YES forKey:@"rateAttempted"];
      [m inspect];
      assert([[m valueForKey:@"attempts"] intValue] == 0);
      [m setValue:@YES forKey:@"blocked"];
      assert([[m inspect] containsString:@"paused"]);
    }
    Menu *remote = [Menu new];
    [remote setValue:@2 forKey:@"mode"];
    [remote setValue:@30 forKey:@"hz"];
    Power closed = {1, 1, 80};
    [remote setValue:[NSValue value:&closed withObjCType:@encode(Power)]
              forKey:@"power"];
    NSObject *original = [NSObject new];
    [remote setValue:original forKey:@"display"];
    for (NSString *s in @[ @"Offline", @"Identity mismatch", @"Asleep" ]) {
      fault = s;
      for (int n = 0; n < 5; n++)
        assert([[remote inspect] isEqual:s]);
      assert([remote valueForKey:@"display"] == original);
      assert(![[remote valueForKey:@"attempts"] intValue]);
    }
    fault = nil;
    [remote setValue:nil forKey:@"display"];
    mockPresence = ScreenUnknown;
    assert([[remote inspect] containsString:@"Cannot read"]);
    mockPresence = ScreenPresent;
    assert([[remote inspect] containsString:@"already exists"]);
    mockPresence = ScreenAbsent;
    assert([[remote inspect] containsString:@"Open lid"] && !creations);
    closed.lid = 0;
    [remote setValue:[NSValue value:&closed withObjCType:@encode(Power)]
              forKey:@"power"];
    assert([[remote inspect] isEqual:@"Starting"] && creations == 1);
    simulatedRate = 60;
    [remote setValue:@0 forKey:@"retryAt"];
    for (int j = 0; j < 6; j++) {
      [remote setValue:@0 forKey:@"rateRetryAt"];
      [remote inspect];
    }
    assert(rateWrites == 3);
    failCreation = YES;
    creations = 0;
    Menu *failed = [Menu new];
    [failed setValue:@2 forKey:@"mode"];
    [failed setValue:[NSValue value:&closed withObjCType:@encode(Power)]
              forKey:@"power"];
    for (int j = 0; j < 5; j++) {
      [failed setValue:@0 forKey:@"retryAt"];
      assert([[failed inspect] isEqual:@"Creation failed"]);
      assert([[failed inspect] isEqual:@"Waiting"]);
    }
    [failed setValue:@0 forKey:@"retryAt"];
    assert([[failed inspect] containsString:@"paused"] && creations == 5);
    NSDictionary *valid = @{
      @"backend" : backend(),
      @"version" : probeVersion(),
      @"result" : @"PASS: ok",
      @"layout" : @"matched"
    };
    assert(passed(valid) && !needsProbe(valid));
    assert(needsProbe(nil));
    NSMutableDictionary *stale = valid.mutableCopy;
    stale[@"version"] = [probeVersion()
        stringByReplacingOccurrencesOfString:@"(build "
                                  withString:@"(build previous-"];
    assert(!passed(stale) && needsProbe(stale));
    stale = valid.mutableCopy;
    stale[@"result"] = @"SKIP: lid";
    assert(!passed(stale) && needsProbe(stale));
    stale[@"result"] = @"FAIL: timeout";
    assert(!passed(stale) && !needsProbe(stale));
    for (NSString *key in valid) {
      NSMutableDictionary *bad = valid.mutableCopy;
      bad[key] = @"invalid";
      assert(!passed(bad));
    }
    Menu *controller = [Menu new];
    TestItem *stub = [TestItem new];
    NSMenu *menu = stub.menu = [NSMenu new];
    [controller setValue:stub forKey:@"item"];
    PokoStatus *ui = [PokoStatus new];
    [controller setValue:ui forKey:@"ui"];
    ui.mode = 2;
    ui.modeName = @"Server";
    ui.driver = @"B";
    ui.hz = 30;
    ui.state = @"Ready";
    ui.power = (Power){1, 1, 80};
    ui.guarded = YES;
    [controller setValue:@2 forKey:@"mode"];
    [controller setValue:@YES forKey:@"server"];
    [controller setValue:@30 forKey:@"hz"];
    NSString *suite = NSUUID.UUID.UUIDString;
    NSUserDefaults *prefs = [[NSUserDefaults alloc] initWithSuiteName:suite];
    assert([preferences(prefs)[@"hz"] intValue] == 30 &&
           ![preferences(prefs)[@"enabled"] boolValue]);
    for (int old = 0; old <= 3; old++) {
      [prefs setInteger:old forKey:@"mode"];
      NSDictionary *s = preferences(prefs);
      assert([s[@"enabled"] boolValue] == (old > 0));
      assert([s[@"server"] boolValue] == (old >= 2));
      assert([s[@"hz"] intValue] == (old == 1 || old == 2 ? 60 : 30));
    }
    [prefs removePersistentDomainForName:suite];
    NSButton *button = [NSButton new];
    [ui paint:(NSStatusBarButton *)button mascot:nil compact:NO];
    assert([button.title containsString:@"B 30Hz"] && button.image);
    [ui paint:(NSStatusBarButton *)button mascot:nil compact:YES];
    assert(button.title.length == 0 && button.image);
    [controller menuNeedsUpdate:menu];
    [menu update];
    assert(menu.itemArray.firstObject.view);
    assert([menu itemAtIndex:2].action == @selector(toggleDisplay:));
    assert([menu itemAtIndex:2].state && [menu itemAtIndex:3].state);
    assert([menu itemAtIndex:3].action == @selector(toggleServer:));
    assert([menu itemAtIndex:4].action == @selector(toggleOpenLid:));
    assert(![menu itemAtIndex:4].state);
    [controller setValue:@YES forKey:@"openLid"];
    [controller menuNeedsUpdate:menu];
    assert([menu itemAtIndex:4].state);
    NSMenuItem *sleepSettings = [menu itemAtIndex:5];
    assert(sleepSettings.action == @selector(openSleepSettings:));
    assert(sleepSettings.target == controller);
    if (getenv("POKO_TEST_SETTINGS"))
      [controller openSleepSettings:sleepSettings];
    NSMenu *rates = [menu itemAtIndex:7].submenu;
    assert([rates itemAtIndex:0].state && ![rates itemAtIndex:1].state);
    assert([rates itemAtIndex:1].tag == 60 && [rates itemAtIndex:0].tag == 30);
    NSMenu *drivers = [menu itemAtIndex:8].submenu;
    assert(drivers && drivers.numberOfItems == 4);
    for (NSMenuItem *row in drivers.itemArray)
      assert(!row.action);
    assert([menu itemAtIndex:10].submenu.itemArray.firstObject.action ==
           @selector(compact:));
    for (int flag = 0; flag <= 1; flag++)
      for (int hz = 30; hz <= 60; hz += 30) {
        [controller setValue:@(flag + 1) forKey:@"mode"];
        [controller setValue:@(flag) forKey:@"server"];
        [controller setValue:@(hz) forKey:@"hz"];
        [controller menuNeedsUpdate:menu];
        assert([menu itemAtIndex:3].state == flag);
        NSMenuItem *rateItem = [[menu itemAtIndex:7].submenu itemWithTag:hz];
        assert(rateItem.state && rateItem.action == @selector(selectRate:));
      }
    [controller setValue:@NO forKey:@"server"];
    [controller setValue:@0 forKey:@"mode"];
    [controller menuNeedsUpdate:menu];
    assert([menu itemAtIndex:8].submenu.itemArray.firstObject.action ==
           @selector(switchBackend:));
    for (int i = 0; i < 4; i++) {
      ui.testing = i == 0;
      ui.warning = i == 1;
      ui.mode = i == 2 ? 0 : 2;
      [ui paint:(NSStatusBarButton *)button mascot:nil compact:NO];
      assert(button.image && button.title.length > 0);
      if (i != 3)
        assert(![button.title containsString:@"30Hz"]);
    }
    puts("Status labels, compact mode, submenus and switch interlock passed");
  }
}
