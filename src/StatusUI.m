#import "StatusUI.h"
@implementation PokoStatus
- (NSString *)title {
  if (_testing)
    return label(@"テスト中", @"Testing");
  if (_systemAwake && !_mode)
    return label(@"本体稼働中", @"Mac awake");
  if (!_mode)
    return label(@"停止中", @"Off");
  return _warning ? label(@"要確認", @"Check") : _modeName;
}
- (NSString *)guardLabel {
  if (_systemAwake)
    return label(@"本体のみ抑制", @"Mac awake");
  if (_guarded)
    return label(@"消灯抑制中", @"Guard on");
  if (_mode < 2)
    return label(@"消灯抑制なし", @"Guard off");
  return label(@"消灯抑制待機中", @"Guard idle");
}
- (void)paint:(NSStatusBarButton *)button
       mascot:(NSImage *)icon
      compact:(BOOL)compact {
  NSString *symbol = _testing       ? @"hourglass"
                     : _warning     ? @"exclamationmark.triangle.fill"
                     : _systemAwake ? @"bolt.fill"
                     : !_mode       ? @"power"
                     : _guarded     ? @"bolt.fill"
                                    : @"display";
  button.image =
      (_mode && !_warning && !_testing && !_guarded && !_systemAwake && icon)
          ? icon
          : [NSImage imageWithSystemSymbolName:symbol
                      accessibilityDescription:self.title];
  button.imagePosition = NSImageLeft;
  button.font = [NSFont monospacedDigitSystemFontOfSize:12
                                                 weight:NSFontWeightMedium];
  NSString *text = _testing || _warning || !_mode
                       ? self.title
                       : [NSString stringWithFormat:@"%@ %uHz", _driver, _hz];
  button.title = compact ? @"" : [@" " stringByAppendingString:text];
  [button setAccessibilityLabel:[NSString
                                    stringWithFormat:@"Dummy-Poko, %@, %@, %@",
                                                     self.title, text,
                                                     self.guardLabel]];
}
- (NSView *)header {
  NSView *box = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 305, 106)];
  NSColor *teal = [NSColor
        colorWithName:nil
      dynamicProvider:^NSColor *(NSAppearance *appearance) {
        NSString *match = [appearance bestMatchFromAppearancesWithNames:@[
          NSAppearanceNameAqua, NSAppearanceNameDarkAqua
        ]];
        return
            [match isEqual:NSAppearanceNameDarkAqua]
                ? [NSColor colorWithSRGBRed:0.31 green:0.90 blue:0.82 alpha:1]
                : [NSColor colorWithSRGBRed:0.0 green:0.39 blue:0.36 alpha:1];
      }];
  NSColor *accent = _testing                  ? NSColor.systemBlueColor
                    : _warning                ? NSColor.systemOrangeColor
                    : (_mode || _systemAwake) ? teal
                                              : NSColor.secondaryLabelColor;
  NSImageView *logo = [NSImageView
      imageViewWithImage:[[NSImage alloc]
                             initWithContentsOfFile:[NSBundle.mainBundle
                                                        pathForResource:@"menu"
                                                                 ofType:@"svg"]]
                             ?: [NSImage imageWithSystemSymbolName:@"display"
                                          accessibilityDescription:nil]];
  logo.image.template = YES;
  logo.contentTintColor = accent;
  logo.imageScaling = NSImageScaleProportionallyUpOrDown;
  logo.frame = NSMakeRect(17, 74, 22, 22);
  [box addSubview:logo];
  void (^line)(NSString *, NSRect, NSFont *, NSColor *, NSTextAlignment) =
      ^(NSString *text, NSRect rect, NSFont *font, NSColor *color,
        NSTextAlignment align) {
        NSTextField *field = [NSTextField labelWithString:text];
        field.frame = rect;
        field.alignment = align;
        field.font = font;
        field.textColor = color;
        field.lineBreakMode = NSLineBreakByTruncatingTail;
        field.toolTip = text;
        [box addSubview:field];
      };
  NSFont *regular = [NSFont systemFontOfSize:12];
  NSFont *bold = [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
  line(@"Dummy-Poko", NSMakeRect(45, 74, 110, 20), bold, NSColor.labelColor,
       NSTextAlignmentLeft);
  line(self.title, NSMakeRect(155, 74, 131, 20), bold, accent,
       NSTextAlignmentRight);
  NSString *info =
      _testing || _warning ? _state
      : !_mode ? label(@"仮想ディスプレイは停止中", @"Virtual display off")
               : [NSString stringWithFormat:
                               @"1920 × 1080    ·    %u Hz    ·    Backend %@",
                               _hz, _driver];
  line(info, NSMakeRect(18, 50, 270, 19), regular, NSColor.labelColor,
       NSTextAlignmentLeft);
  NSString *lid = _power.lid < 0 ? @"?"
                  : _power.lid   ? label(@"閉蓋", @"Lid closed")
                                 : label(@"開蓋", @"Lid open");
  NSString *source = _power.ac < 0 ? @"?"
                     : _power.ac   ? @"AC"
                                   : label(@"バッテリー", @"Battery");
  NSString *battery = _power.battery < 0
                          ? @"?"
                          : [NSString stringWithFormat:@"%d%%", _power.battery];
  line([NSString stringWithFormat:@"%@  ·  %@  %@", lid, source, battery],
       NSMakeRect(18, 29, 165, 18), regular, NSColor.secondaryLabelColor,
       NSTextAlignmentLeft);
  line(self.guardLabel, NSMakeRect(175, 29, 111, 18), regular,
       (_guarded || _systemAwake) ? accent : NSColor.secondaryLabelColor,
       NSTextAlignmentRight);
  line(_systemAwake
           ? label(@"画面は通常どおり消灯できます", @"Display sleep is allowed")
       : _mode >= 2 ? label(@"離席時は手動で画面をロック",
                            @"Lock manually before stepping away")
                    : label(@"設定は次回起動時も維持されます",
                            @"Settings are remembered on relaunch"),
       NSMakeRect(18, 7, 270, 17), [NSFont systemFontOfSize:11],
       NSColor.secondaryLabelColor, NSTextAlignmentLeft);
  return box;
}
@end
