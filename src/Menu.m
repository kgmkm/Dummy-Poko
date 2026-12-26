#import "StatusUI.h"
#import <ServiceManagement/ServiceManagement.h>
#import <os/log.h>
#define F(...) [NSString stringWithFormat:__VA_ARGS__]
static NSString *const bundle = @"local.dummy-poko.Menu";
static NSString *path(void) {
  return [NSTemporaryDirectory()
      stringByAppendingPathComponent:@"local.dummy-poko.status"];
}
static double now(void) { return NSDate.date.timeIntervalSince1970; }
static NSArray *modes(void) {
  return @[ @"Off", @"Virtual Display", @"Server" ];
}
// A disabled display has no active guard. Keep the server preference
// independently so the next enable restores the user's chosen policy.
static NSDictionary *preferences(NSUserDefaults *prefs) {
  NSDictionary *stored = [prefs dictionaryForKey:@"displaySettings"];
  if (stored)
    return stored;
  NSInteger legacy = [prefs integerForKey:@"mode"];
  return @{
    @"enabled" : @(legacy >= 1 && legacy <= 3),
    @"server" : @(legacy == 2 || legacy == 3),
    @"hz" : @(legacy == 1 || legacy == 2 ? 60 : 30)
  };
}
@interface Menu : NSObject <NSApplicationDelegate, NSMenuDelegate>
@end
static Menu *app;
@implementation Menu {
  NSWindow *controls;
  NSTextField *heading, *details;
  NSButton *menuButton, *lidButton;
  NSStatusItem *item;
  PokoStatus *ui;
  id display;
  NSInteger mode; // effective state: off, screen only, or guarded screen
  BOOL server, openLid;
  GuardKind activeGuard;
  unsigned hz;
  unsigned attempts, failures;
  IOPMAssertionID token;
  double started, lastLease, retryAt;
  NSString *state, *report;
  BOOL queued, blocked, initial, testing, lidTesting;
  double healthySince;
  NSImage *mascot;
  Power power;
  CableRecovery cable;
  IOPMAssertionID activity;
  double settleUntil, watchUntil;
  BOOL rateAttempted, fallback, repairsPaused, lowBattery, creationPaused;
  unsigned rateTries;
  double rateRetryAt;
  BOOL extraCreationTried, leaseRetryQueued;
}
- (void)schedule:(double)delay {
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, delay * NSEC_PER_SEC),
                 dispatch_get_main_queue(), ^{
                   [self check];
                 });
}
- (void)event {
  if (queued)
    return;
  queued = YES;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC),
                 dispatch_get_main_queue(), ^{
                   self->queued = NO;
                   [self check];
                 });
}
static void changed(void) {
  dispatch_async(dispatch_get_main_queue(), ^{
    [app event];
  });
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
  started = now();
  ui = [PokoStatus new];
  mascot = [[NSImage alloc]
      initWithContentsOfURL:[NSBundle.mainBundle URLForResource:@"menu"
                                                  withExtension:@"svg"]];
  mascot.template = YES;
  mascot.size = NSMakeSize(19, 19);
  NSDictionary *settings = preferences(NSUserDefaults.standardUserDefaults);
  openLid = [NSUserDefaults.standardUserDefaults boolForKey:@"openLidAwake"];
  server = [settings[@"server"] boolValue];
  hz = [settings[@"hz"] integerValue] == 60 ? 60 : 30;
  mode = [settings[@"enabled"] boolValue] ? (server ? 2 : 1) : 0;
  item = [NSStatusBar.systemStatusBar
      statusItemWithLength:NSVariableStatusItemLength];
  item.menu = [NSMenu new];
  item.menu.delegate = self;
  watchPower(changed);
  for (NSString *name in @[
         NSWorkspaceDidWakeNotification, NSWorkspaceScreensDidWakeNotification,
         NSWorkspaceWillSleepNotification
       ]) {
    [NSWorkspace.sharedWorkspace.notificationCenter
        addObserverForName:name
                    object:nil
                     queue:NSOperationQueue.mainQueue
                usingBlock:^(NSNotification *n) {
                  changed();
                }];
  }
  NSTimer *timer = [NSTimer timerWithTimeInterval:20
                                          repeats:YES
                                            block:^(NSTimer *t) {
                                              [self check];
                                            }];
  [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
  NSDictionary *last =
      [NSUserDefaults.standardUserDefaults dictionaryForKey:resultKey()];
  if (!passed(last) || !compatible())
    mode = 0;
  if (needsProbe(last) && compatible() && readPower().lid == 0 &&
      !existingDisplay())
    [self testHardware:nil];
  [self check];
}
- (void)refreshWindow {
  if (!controls)
    return;
  NSDictionary *last =
      [NSUserDefaults.standardUserDefaults dictionaryForKey:resultKey()];
  heading.stringValue = F(@"%@ · %@ · %@", backend(), modes()[mode], state);
  details.stringValue=testing?state:(last[@"lid"]?:last[@"result"]?:@"Not tested");
  lidButton.enabled = !testing && !mode && passed(last);
  menuButton.enabled = !testing;
}
- (void)showActions:(id)sender {
  [item.menu popUpMenuPositioningItem:nil
                           atLocation:NSMakePoint(0, 0)
                               inView:menuButton];
}
- (void)showControls:(id)sender {
  if (!controls) {
    controls = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(0, 0, 440, 178)
                  styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                    backing:NSBackingStoreBuffered
                      defer:NO];
    controls.title = @"Dummy-Poko";
    controls.releasedWhenClosed = NO;
    controls.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace;
    heading = [NSTextField labelWithString:@""];
    heading.font = [NSFont boldSystemFontOfSize:18];
    heading.frame = NSMakeRect(22, 125, 396, 26);
    details = [NSTextField wrappingLabelWithString:@""];
    details.textColor = NSColor.secondaryLabelColor;
    details.frame = NSMakeRect(22, 64, 396, 52);
    lidButton = [NSButton buttonWithTitle:@"Test with lid closed…"
                                   target:self
                                   action:@selector(testHardware:)];
    lidButton.tag = 20;
    lidButton.frame = NSMakeRect(208, 18, 216, 36);
    menuButton = [NSButton buttonWithTitle:@"All controls ▾"
                                    target:self
                                    action:@selector(showActions:)];
    menuButton.frame = NSMakeRect(16, 18, 174, 36);
    for (NSView *v in @[ heading, details, lidButton, menuButton ])
      [controls.contentView addSubview:v];
  }
  [self refreshWindow];
  [controls center];
  [NSApp activateIgnoringOtherApps:YES];
  [controls makeKeyAndOrderFront:nil];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender
                    hasVisibleWindows:(BOOL)flag {
  [self showControls:nil];
  return NO;
}
- (void)testHardware:(id)sender {
  if (testing || mode)
    return;
  BOOL lid = sender && [sender tag] == 20;
  if (lid) {
    NSAlert *a = [NSAlert new];
    a.messageText = @"Optional closed-lid test · AC power required";
    a.informativeText =
        @"Stay beside the Mac. Close within 15 s of Ping. Reopen at Glass or "
        @"after 30 s even if silent. No Ping? Keep "
        @"open."
        @"\n\n電源をつないだまま、開始音（Ping）から15秒以内に蓋を閉じてくださ"
        @"い。終了音（Glass）で開けてください。無音でも閉じて30秒で開けます。開"
        @"始音が聞こえなければ開けたままお待ちください。";
    [a addButtonWithTitle:@"Cancel"];
    [a addButtonWithTitle:@"Start"];
    if (a.runModal != NSAlertSecondButtonReturn)
      return;
  }
  lidTesting = lid;
  testing = YES;
  [self saveSettings];
  if (!lid)
    [NSUserDefaults.standardUserDefaults removeObjectForKey:resultKey()];
  [self check];
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
    NSDictionary *r = runProbe(lid);
    dispatch_async(dispatch_get_main_queue(), ^{
      NSMutableDictionary *saved =
          lid ? [[NSUserDefaults.standardUserDefaults
                    dictionaryForKey:resultKey()] mutableCopy]
              : [r mutableCopy];
      if (lid)
        saved[@"lid"] = F(@"%@ / %@", r[@"result"], r[@"layout"]);
      [NSUserDefaults.standardUserDefaults setObject:saved forKey:resultKey()];
      self->testing = NO;
      [self check];
    });
  });
}
- (void)copyTest:(id)sender {
  NSString *summary = probeSummary(
      [NSUserDefaults.standardUserDefaults dictionaryForKey:resultKey()]);
  [NSPasteboard.generalPasteboard clearContents];
  [NSPasteboard.generalPasteboard setString:summary
                                    forType:NSPasteboardTypeString];
}
- (void)recover {
  if (attempts >= 3) {
    creationPaused = YES;
    retryAt = now() + 120;
    return;
  }
  attempts++;
  switch (attempts) {
  case 1:
    retryAt = now() + 2;
    break;
  case 2:
    retryAt = now() + 5;
    break;
  default:
    retryAt = now() + 15;
  }
  [self schedule:retryAt - now() + 0.1];
}
- (NSString *)inspect {
  if (testing)
    return lidTesting ? @"Lid test · reopen within 30 s"
                      : @"Testing… keep lid open";
  if (!mode) {
    NSDictionary *last =
        [NSUserDefaults.standardUserDefaults dictionaryForKey:resultKey()];
    return passed(last) ? @"Test passed" : @"Check test result";
  }
  if (blocked)
    return @"Recovery paused — retry from menu";
  if (now() < retryAt && !display)
    return @"Waiting";
  if (!display) {
    if (!compatible()) {
      blocked = YES;
      return @"Incompatible macOS";
    }
    ScreenPresence presence = screenPresence();
    if (presence == ScreenUnknown)
      return @"Cannot read display list";
    if (presence == ScreenPresent)
      return @"Display already exists";
    if (power.lid != 0)
      return @"Open lid to create display";
    // One delayed attempt per recovery cycle, never an infinite create loop.
    if (creationPaused) {
      if (extraCreationTried)
        return @"Creation paused — retry from menu";
      extraCreationTried = YES;
    }
    display = createDisplay(hz);
    if (!display) {
      [self recover];
      return @"Creation failed";
    }
    creationPaused = NO;
    rateTries = 0;
    rateRetryAt = 0;
    rateAttempted = NO;
    initial = YES;
    retryAt = now() + 1;
    [self schedule:1.1];
    return @"Starting";
  }
  unsigned i = identifier(display);
  NSString *result = health(i, hz);
  if ([result isEqual:@"Identity mismatch"]) {
    if (![state isEqual:result])
      os_log_error(OS_LOG_DEFAULT,
                   "Unexpected identity for display %u; no changes made", i);
    healthySince = 0;
    return result;
  }
  BOOL alternate = ![result isEqual:@"Ready"] &&
                   [health(i, hz == 30 ? 60 : 30) isEqual:@"Ready"];
  // Exhaustion stops mutations, never read-only checks on our live display.
  if ([result isEqual:@"Ready"] || alternate) {
    initial = NO;
    failures = 0;
    if (repairsPaused)
      os_log(OS_LOG_DEFAULT, "Display %u usable again after retry limit", i);
    repairsPaused = NO;
    if (!healthySince)
      healthySince = now();
    if (now() - healthySince > 60) {
      attempts = 0;
      extraCreationTried = NO;
    }
    if (alternate) {
      if (!rateAttempted && attempts < 3 && power.lid == 0 &&
          now() >= retryAt && now() >= settleUntil && now() >= rateRetryAt) {
        rateTries++;
        rateAttempted = rateTries >= 3;
        rateRetryAt = now() + (rateTries == 1 ? 5 : 15);
        setRate(display, hz);
        [self schedule:1];
        if (!rateAttempted)
          [self schedule:rateRetryAt - now() + 0.1];
      }
      fallback = YES;
      return hz == 30 ? @"Running at 60 Hz" : @"Running at 30 Hz";
    }
    return result;
  }
  healthySince = 0;
  if ([result isEqual:@"Asleep"] || power.lid < 0 ||
      (power.lid != 0 && [result isEqual:@"Offline"])) {
    failures = 0;
    return result;
  }
  if (now() < retryAt)
    return @"Waiting";
  if (repairsPaused)
    return F(@"Recovery paused · %@", result);
  if (initial && [result isEqual:@"Mirrored"] && now() >= settleUntil) {
    separate(i);
    initial = NO;
    retryAt = now() + 0.7;
    [self schedule:0.8];
    return @"Extending";
  }
  initial = NO;
  if (now() < settleUntil || (power.lid == 1 && power.ac != 1))
    return result;
  if (++failures < 2) {
    retryAt = now() + 1;
    [self schedule:1.1];
    return result;
  }
  failures = 0;
  if (attempts >= 3) {
    repairsPaused = YES;
    os_log_error(OS_LOG_DEFAULT, "Display %u repairs paused: %{public}@", i,
                 result);
    return F(@"Recovery paused · %@", result);
  }
  if ([result isEqual:@"Mirrored"])
    separate(i);
  else if ([result isEqual:@"Offline"]) {
    if (readPower().lid != 0)
      return result;
    display = nil;
  } else
    setRate(display, hz);
  os_log(OS_LOG_DEFAULT, "Display %u repair %u/3: %{public}@", i, attempts + 1,
         result);
  [self recover];
  return result;
}
- (void)check {
  @try {
    fallback = NO;
    Power previous = power;
    power = readPower();
    if (mode && display &&
        (previous.lid != power.lid || previous.ac != power.ac)) {
      rateAttempted = NO;
      rateTries = 0;
      rateRetryAt = 0;
      settleUntil = now() + 4;
      failures = 0;
      [self schedule:4.1];
    }
    state = [self inspect];
  } @catch (NSException *e) {
    blocked = YES;
    state = e.name;
    os_log_error(OS_LOG_DEFAULT, "Display exception: %{public}@", e.name);
  }
  BOOL ready = [state isEqual:@"Ready"] || fallback;
  BOOL batteryOK = batteryAllowsGuard(power.battery, &lowBattery);
  BOOL serving = mode >= 2 && batteryOK;
  BOOL asleep = display && !blocked && !testing && [state isEqual:@"Asleep"];
  BOOL canRecover = serving && display && !blocked && !testing;
  CableAction action = cableStep(&cable, power, canRecover, ready, asleep, now());
  if (activity && (!eligible(power, canRecover, ready || asleep) ||
                   now() >= watchUntil || action == CableWake)) {
    IOPMAssertionRelease(activity);
    activity = 0;
  }
  if (action == CableWatch && now() >= watchUntil) {
    watchUntil = now() + 30;
    for (int delay = 1; delay <= 30; delay++)
      [self schedule:delay];
    os_log(OS_LOG_DEFAULT,
           "AC restored with lid closed; checking for 30 seconds");
  }
  if (action == CableWake) {
    IOReturn err = IOPMAssertionDeclareUserActivity(
        CFSTR("Dummy-Poko AC restored"), kIOPMUserActiveLocal, &activity);
    os_log(OS_LOG_DEFAULT, "AC restore wake request result %x", err);
  }
  GuardKind need = serverGuard(power, serving, ready, asleep,
                               openLid && batteryOK && !testing);
  if (need != activeGuard || !token || now() - lastLease >= 15 ||
      now() < lastLease || guardHeld(@(getpid())) != (int)need) {
    BOOL acquired = refreshLease(&token, activeGuard, need, 60);
    activeGuard = token ? need : GuardOff;
    if (acquired || !token)
      lastLease = now();
    if (!acquired && need != GuardOff && !leaseRetryQueued) {
      leaseRetryQueued = YES;
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC),
                     dispatch_get_main_queue(), ^{
                       self->leaseRetryQueued = NO;
                       [self check];
                     });
    }
  }
  BOOL warn = (mode && !ready &&
               !(asleep && (power.lid == 0 || activeGuard == GuardStandby))) ||
              (need && !token) ||
              ((mode >= 2 || openLid) &&
               (power.lid < 0 || power.ac < 0 || power.battery < 0));
  ui.mode = mode;
  ui.modeName = modes()[mode];
  ui.state = state;
  ui.power = power;
  ui.driver = backend();
  ui.hz = fallback ? (hz == 30 ? 60 : 30) : hz;
  ui.testing = testing;
  ui.warning = warn;
  ui.guarded = activeGuard == GuardDisplay;
  ui.systemAwake = activeGuard == GuardSystem || activeGuard == GuardStandby;
  [self updateButton];
  report = F(@"%@ · %@\nDisplay %u · 1920×1080 @ %u Hz (target)\nLid %@ · %@ · "
             @"Battery %@\nGuard %@ · Lease %.0f s\nUptime %.0f min · Retries "
             @"%u/3\nChecked %@",
             modes()[mode], state, display ? identifier(display) : 0, hz,
             power.lid < 0 ? @"?"
             : power.lid   ? @"closed"
                           : @"open",
             power.ac < 0 ? @"?"
             : power.ac   ? @"AC"
                          : @"Battery",
             power.battery < 0 ? @"?" : F(@"%d%%", power.battery),
             activeGuard == GuardStandby  ? @"Closed standby (system only)"
             : activeGuard == GuardSystem ? @"System only"
             : token                      ? @"ON"
                                          : @"OFF",
             token ? MAX(0, 60 - now() + lastLease) : 0.,
             (now() - started) / 60, attempts,
             [NSDateFormatter
                 localizedStringFromDate:NSDate.date
                               dateStyle:NSDateFormatterShortStyle
                               timeStyle:NSDateFormatterMediumStyle]);
  report = F(@"%@\nBackend: %@ (%@)", report, backend(),
             [NSUserDefaults.standardUserDefaults stringForKey:@"backend"]
                 ?: @"Auto");
  if (lowBattery && (openLid || mode >= 2))
    report = F(@"%@\nGuard paused until battery reaches 22%%", report);
  item.button.toolTip = [@"Dummy-Poko\n" stringByAppendingString:report];
  [self refreshWindow];
  NSDictionary *snapshot = @{
    @"time" : @(now()),
    @"pid" : @(getpid()),
    @"ok" : @(!warn),
    @"report" : report,
    @"guard" : @(activeGuard)
  };
  [snapshot writeToFile:path() atomically:YES];
}
- (NSMenuItem *)entry:(NSMenu *)menu
                title:(NSString *)title
               action:(SEL)action {
  NSMenuItem *entry = [menu addItemWithTitle:title
                                      action:action
                               keyEquivalent:@""];
  entry.target = self;
  return entry;
}
- (NSMenu *)group:(NSString *)title symbol:(NSString *)symbol {
  NSMenuItem *row = [self entry:item.menu title:title action:NULL];
  row.image = [NSImage imageWithSystemSymbolName:symbol
                        accessibilityDescription:nil];
  row.submenu = [[NSMenu alloc] initWithTitle:title];
  return row.submenu;
}
- (void)compact:(id)sender {
  NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
  [prefs setBool:![prefs boolForKey:@"compact"] forKey:@"compact"];
  [self updateButton];
}
- (void)updateButton {
  [ui paint:item.button
       mascot:mascot
      compact:[NSUserDefaults.standardUserDefaults boolForKey:@"compact"]];
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
  [menu removeAllItems];
  NSMenuItem *header = [self entry:menu title:@"Dummy-Poko" action:NULL];
  header.view = ui.header;
  [menu addItem:NSMenuItem.separatorItem];
  if (testing) {
    [self entry:menu
          title:label(@"操作画面を開く…", @"Open controls…")
         action:@selector(showControls:)];
    return;
  }
  NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
  NSDictionary *last = [prefs dictionaryForKey:resultKey()];
  BOOL canRun = passed(last) && compatible();
  NSMenuItem *screen =
      [self entry:menu
            title:label(@"仮想ディスプレイを有効化", @"Enable virtual display")
           action:mode || canRun ? @selector(toggleDisplay:) : NULL];
  screen.state = mode != 0;
  NSMenuItem *guard = [self entry:menu
                            title:label(@"サーバー運用（消灯抑制）",
                                        @"Server (prevent display sleep)")
                           action:@selector(toggleServer:)];
  guard.state = server;
  if (!mode && server)
    [self entry:menu
          title:label(@"画面を有効にすると適用されます",
                      @"Applies when the display is enabled")
         action:NULL];
  NSMenuItem *awake = [self entry:menu
                            title:label(@"開蓋時に本体のスリープを防ぐ（AC）",
                                        @"Keep Mac awake with lid open (AC)")
                           action:@selector(toggleOpenLid:)];
  awake.state = openLid;
  awake.toolTip =
      label(@"画面は消灯できます。仮想画面がオフでも有効です。",
            @"Allows display sleep, even with the virtual display disabled.");
  NSMenuItem *sleepSettings =
      [self entry:menu
            title:label(@"内蔵ディスプレイ消灯設定を開く",
                        @"Display sleep settings…")
           action:@selector(openSleepSettings:)];
  sleepSettings.toolTip =
      label(@"システム設定の「ロック画面」で消灯までの時間を設定します。",
            @"Set the display timeout in System Settings → Lock Screen.");
  sleepSettings.image =
      [NSImage imageWithSystemSymbolName:@"arrow.up.forward.square"
                accessibilityDescription:nil];
  if ((blocked || repairsPaused || creationPaused) && mode)
    [self entry:menu
          title:label(@"復旧を再試行…", @"Retry recovery…")
         action:@selector(retry:)];
  [menu addItem:NSMenuItem.separatorItem];
  NSMenu *rates =
      [self group:F(@"%@    %u Hz",
                    label(@"リフレッシュレート", @"Refresh rate"), hz)
           symbol:@"waveform"];
  for (NSNumber *value in @[ @30, @60 ]) {
    NSMenuItem *row =
        [self entry:rates
              title:value.intValue == 30
                        ? label(@"30 Hz（初期値）", @"30 Hz (default)")
                        : @"60 Hz"
             action:@selector(selectRate:)];
    row.tag = value.intValue;
    row.state = row.tag == hz;
  }
  NSString *choice = [prefs stringForKey:@"backend"] ?: @"Auto";
  NSMenu *drivers =
      [self group:F(@"%@    %@", label(@"バックエンド", @"Backend"), choice)
           symbol:@"cpu"];
  if (mode)
    [self entry:drivers
          title:label(@"切替前に蓋を開けて停止してください",
                      @"Open lid and disable the display to switch")
         action:NULL];
  for (NSInteger j = 0; j < 3; j++) {
    NSString *key = @[ @"Auto", @"A", @"B" ][j];
    NSString *title = @[
      @"Auto   ·   A → B", @"A   ·   CoreGraphics",
      label(@"B   ·   CoreDisplay（実験版）",
            @"B   ·   CoreDisplay (experimental)")
    ][j];
    BOOL available = j == 0 || (j == 1 ? compatibleA() : compatibleB());
    NSMenuItem *entry =
        [self entry:drivers
              title:available
                        ? title
                        : F(@"%@ — %@", title, label(@"非対応", @"Unavailable"))
             action:!mode && available ? @selector(switchBackend:) : NULL];
    entry.tag = j;
    entry.state = [choice isEqual:key];
  }
  NSMenu *checks = [self group:label(@"テストと診断", @"Tests & Diagnostics")
                        symbol:@"stethoscope"];
  [self entry:checks
        title:last[@"result"] ?: label(@"未テスト", @"Not tested")
       action:NULL];
  if (last[@"layout"])
    [self entry:checks title:F(@"Layout · %@", last[@"layout"]) action:NULL];
  if (last[@"lid"])
    [self entry:checks title:last[@"lid"] action:NULL];
  if (mode)
    [self entry:checks
          title:label(@"テストは停止中に実行できます",
                      @"Disable the display before testing")
         action:NULL];
  [self entry:checks
        title:label(@"30秒チェック…", @"Run 30-second check…")
       action:mode ? NULL : @selector(testHardware:)];
  [self entry:checks
        title:label(@"閉蓋テスト…", @"Test with lid closed…")
       action:!mode && canRun ? @selector(testHardware:) : NULL]
      .tag = 20;
  [checks addItem:NSMenuItem.separatorItem];
  [self entry:checks
        title:label(@"互換性レポートをコピー", @"Copy compatibility report")
       action:@selector(copyTest:)];
  [self entry:checks
        title:label(@"診断情報をコピー", @"Copy diagnostics")
       action:@selector(copyInfo:)];
  NSMenu *options = [self group:label(@"設定", @"Settings")
                         symbol:@"gearshape"];
  [self entry:options
        title:label(@"アイコンのみ表示", @"Show icon only")
       action:@selector(compact:)]
      .state = [prefs boolForKey:@"compact"];
  SMAppServiceStatus status = SMAppService.mainAppService.status;
  [self entry:options
        title:status == SMAppServiceStatusRequiresApproval
                  ? label(@"ログイン項目で許可…", @"Approve in Login Items…")
                  : label(@"ログイン時に起動", @"Start at Login")
       action:@selector(login:)]
      .state = status == SMAppServiceStatusEnabled;
  [self entry:options
        title:label(@"Dummy-Pokoについて", @"About Dummy-Poko")
       action:@selector(about:)];
  [menu addItem:NSMenuItem.separatorItem];
  [self entry:menu
        title:label(@"操作画面を開く…", @"Open controls…")
       action:@selector(showControls:)];
  [self entry:menu
        title:label(@"Dummy-Pokoを終了", @"Quit Dummy-Poko")
       action:@selector(quit:)];
}
- (void)switchBackend:(NSMenuItem *)sender {
  if (testing || mode || display)
    return;
  if (readPower().lid != 0 || existingDisplay() ||
      !CGDisplayIsBuiltin(CGMainDisplayID())) {
    NSAlert *a = [NSAlert new];
    a.messageText =
        @"Open the lid and wait for the internal main display to return.";
    [a runModal];
    return;
  }
  NSString *choice = @[ @"Auto", @"A", @"B" ][sender.tag];
  chooseBackend(choice);
  [NSUserDefaults.standardUserDefaults setObject:choice forKey:@"backend"];
  [self saveSettings];
  creationPaused = extraCreationTried = repairsPaused = blocked = NO;
  attempts = failures = 0;
  [self check];
  if (compatible() && !passed([NSUserDefaults.standardUserDefaults
                          dictionaryForKey:resultKey()]))
    [self testHardware:nil];
}
- (BOOL)confirm {
  if (!display || readPower().lid == 0)
    return YES;
  NSAlert *a = [NSAlert new];
  a.messageText = @"Remote access may disconnect";
  a.informativeText =
      @"Changing or stopping the display with the lid closed can put this Mac "
      @"to sleep. 蓋を閉じていると接続が切れる場合があります。";
  [a addButtonWithTitle:@"Cancel"];
  [a addButtonWithTitle:@"Continue"];
  return a.runModal == NSAlertSecondButtonReturn;
}
- (void)saveSettings {
  [NSUserDefaults.standardUserDefaults setObject:@{
    @"enabled" : @(mode != 0),
    @"server" : @(server),
    @"hz" : @(hz)
  }
                                          forKey:@"displaySettings"];
}
- (void)resetRecovery {
  rateAttempted = NO;
  rateTries = 0;
  rateRetryAt = 0;
  cable = (CableRecovery){0};
  creationPaused = extraCreationTried = repairsPaused = blocked = NO;
  attempts = failures = 0;
  retryAt = healthySince = 0;
}
- (void)retry:(id)sender {
  if (testing || !mode || ![self confirm])
    return;
  [self resetRecovery];
  [self check];
}
- (void)toggleDisplay:(id)sender {
  if (testing)
    return;
  if (mode) {
    if (![self confirm])
      return;
    mode = 0;
    display = nil;
  } else {
    if (!compatible() || !passed([NSUserDefaults.standardUserDefaults
                             dictionaryForKey:resultKey()]))
      return;
    mode = server ? 2 : 1;
  }
  [self resetRecovery];
  [self saveSettings];
  [self check];
}
- (void)openSleepSettings:(id)sender {
  NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.Lock-"
                                    @"Screen-Settings.extension"];
  if (![NSWorkspace.sharedWorkspace openURL:url]) {
    NSAlert *alert = [NSAlert new];
    alert.messageText =
        label(@"「システム設定」から「ロック画面」を開いてください。",
              @"Open System Settings → Lock Screen.");
    [alert runModal];
  }
}
- (void)toggleOpenLid:(id)sender {
  if (testing)
    return;
  openLid = !openLid;
  [NSUserDefaults.standardUserDefaults setBool:openLid forKey:@"openLidAwake"];
  [self check];
}
- (void)toggleServer:(id)sender {
  if (testing)
    return;
  if (server && mode && ![self confirm])
    return;
  if (!server) {
    NSAlert *a = [NSAlert new];
    a.messageText = @"Keep the display awake while unattended?";
    a.informativeText =
        @"On AC with the lid closed, automatic locking may not occur. Lock "
        @"manually before leaving. "
        @"自動ロックが働かない場合があります。離席時は手動でロックしてください"
        @"。";
    [a addButtonWithTitle:@"Cancel"];
    [a addButtonWithTitle:@"Enable"];
    if (a.runModal != NSAlertSecondButtonReturn)
      return;
  }
  server = !server;
  if (mode)
    mode = server ? 2 : 1;
  [self saveSettings];
  [self check];
}
- (void)selectRate:(NSMenuItem *)sender {
  NSInteger requested = sender.tag;
  if (testing || (requested != 30 && requested != 60) || requested == hz)
    return;
  if (display && ![self confirm])
    return;
  if (display) {
    @try {
      if (!setRate(display, (unsigned)requested)) {
        NSAlert *a = [NSAlert new];
        a.messageText = label(@"周波数を変更できませんでした",
                              @"Refresh rate change failed");
        [a runModal];
        return;
      }
    } @catch (NSException *e) {
      blocked = YES;
      [self check];
      return;
    }
  }
  hz = (unsigned)requested;
  [self resetRecovery];
  [self saveSettings];
  [self check];
}
- (void)login:(id)sender {
  SMAppService *service = SMAppService.mainAppService;
  if (service.status == SMAppServiceStatusRequiresApproval) {
    [SMAppService openSystemSettingsLoginItems];
    return;
  }
  NSError *err = nil;
  if (service.status == SMAppServiceStatusEnabled)
    [service unregisterAndReturnError:&err];
  else
    [service registerAndReturnError:&err];
  if (err)
    [[NSAlert alertWithError:err] runModal];
}
- (void)copyInfo:(id)sender {
  [NSPasteboard.generalPasteboard clearContents];
  [NSPasteboard.generalPasteboard setString:report
                                    forType:NSPasteboardTypeString];
}
- (void)about:(id)sender {
  [NSApp orderFrontStandardAboutPanel:nil];
}
- (void)quit:(id)sender {
  if ([self confirm])
    [NSApp terminate:nil];
}
- (void)applicationWillTerminate:(NSNotification *)n {
  if (activity)
    IOPMAssertionRelease(activity);
  renewGuard(&token, NO, 60);
  unlink(path().fileSystemRepresentation);
}
@end
static int status(void) {
  NSDictionary *s = [NSDictionary dictionaryWithContentsOfFile:path()];
  NSRunningApplication *running = [NSRunningApplication
      runningApplicationWithProcessIdentifier:[s[@"pid"] intValue]];
  if (!s || ![running.bundleIdentifier isEqual:bundle] ||
      now() - [s[@"time"] doubleValue] > 45) {
    puts("Stopped or stale");
    return 1;
  }
  puts([s[@"report"] UTF8String]);
  int held = guardHeld(s[@"pid"]);
  if (held != [s[@"guard"] intValue]) {
    puts("Guard assertion mismatch");
    return 1;
  }
  return [s[@"ok"] boolValue] ? 0 : 1;
}
int main(int argc, char **argv) {
  @autoreleasepool {
    if (argc == 3 &&
        (!strcmp(argv[1], "probe-worker") || !strcmp(argv[1], "lid-worker"))) {
      chooseBackend([NSString stringWithUTF8String:argv[2]]);
      return probeWorker(!strcmp(argv[1], "lid-worker"));
    }
    if (argc == 2 && !strcmp(argv[1], "report")) {
      NSDictionary *r =
          [NSUserDefaults.standardUserDefaults dictionaryForKey:resultKey()];
      puts([probeSummary(r) UTF8String]);
      if (!r)
        return 2;
      if (r[@"lid"] && (![r[@"lid"] hasPrefix:@"PASS:"] ||
                        ![r[@"lid"] hasSuffix:@"/ matched"]))
        return 1;
      return passed(r) ? 0 : 1;
    }
    if (argc == 2 && !strcmp(argv[1], "status"))
      return status();
    if (argc == 2 && !strcmp(argv[1], "unregister")) {
      SMAppService *s = SMAppService.mainAppService;
      if (s.status == SMAppServiceStatusEnabled ||
          s.status == SMAppServiceStatusRequiresApproval)
        return [s unregisterAndReturnError:nil] ? 0 : 1;
      return 0;
    }
    [NSApplication sharedApplication];
    if ([NSRunningApplication runningApplicationsWithBundleIdentifier:bundle]
            .count > 1)
      return 1;
    app = [Menu new];
    NSApp.delegate = app;
    [NSApp run];
    return 0;
  }
}
