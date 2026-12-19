// Exercise menu construction without registering a second status item or
// starting the application's display/power controllers.
#define main pokoApplicationMain
#import "../src/Menu.m"
#undef main
#include <assert.h>
@interface TestItem : NSObject
@property(strong) NSMenu *menu;
@end
@implementation TestItem
@end

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    Menu *controller = [Menu new];
    TestItem *stub = [TestItem new];
    NSMenu *menu = stub.menu = [NSMenu new];
    [controller setValue:stub forKey:@"item"];
    PokoStatus *ui = [PokoStatus new];
    [controller setValue:ui forKey:@"ui"];
    ui.mode = 3;
    ui.modeName = @"Eco Server";
    ui.driver = @"B";
    ui.hz = 30;
    ui.state = @"Ready";
    ui.power = (Power){1, 1, 80};
    ui.guarded = YES;
    [controller setValue:@3 forKey:@"mode"];
    NSButton *button = [NSButton new];
    [ui paint:(NSStatusBarButton *)button mascot:nil compact:NO];
    assert([button.title containsString:@"B 30Hz"] && button.image);
    [ui paint:(NSStatusBarButton *)button mascot:nil compact:YES];
    assert(button.title.length == 0 && button.image);
    [controller menuNeedsUpdate:menu];
    [menu update];
    assert(menu.itemArray.firstObject.view);
    assert([menu itemAtIndex:2].action == @selector(selectMode:));
    assert([menu itemAtIndex:5].state == NSControlStateValueOn);
    NSMenu *drivers = [menu itemAtIndex:7].submenu;
    assert(drivers && drivers.numberOfItems == 4);
    for (NSMenuItem *row in drivers.itemArray)
      assert(!row.action);
    assert([menu itemAtIndex:9].submenu.itemArray.firstObject.action ==
           @selector(compact:));
    [controller setValue:@0 forKey:@"mode"];
    [controller menuNeedsUpdate:menu];
    assert([menu itemAtIndex:7].submenu.itemArray.firstObject.action ==
           @selector(switchBackend:));
    for (int i = 0; i < 4; i++) {
      ui.testing = i == 0;
      ui.warning = i == 1;
      ui.mode = i == 2 ? 0 : 3;
      [ui paint:(NSStatusBarButton *)button mascot:nil compact:NO];
      assert(button.image && button.title.length > 0);
      if (i != 3)
        assert(![button.title containsString:@"30Hz"]);
    }
    puts("Status labels, compact mode, submenus and switch interlock passed");
  }
}
