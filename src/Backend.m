#import "Poko.h"

// No second creation attempt after an ambiguous failure. Auto only falls
// back on a preflight mismatch, before touching the display configuration.
NSString *resolveBackend(NSString *choice, BOOL hasA, BOOL hasB) {
  if ([choice isEqual:@"Auto"])
    return hasA ? @"A" : hasB ? @"B" : @"Unavailable";
  if ([choice isEqual:@"A"] || [choice isEqual:@"B"])
    return choice;
  return @"Unavailable";
}

#if defined(ONLY_A) || defined(ONLY_B)
// Keep research binaries physically independent.
#ifdef ONLY_A
#define SINGLE(name) name##A
NSString *backend(void) { return @"A"; }
#else
#define SINGLE(name) name##B
NSString *backend(void) { return @"B"; }
#endif
BOOL compatible(void) { return SINGLE(compatible)(); }
id createDisplay(unsigned hz) { return SINGLE(createDisplay)(hz); }
unsigned identifier(id d) { return SINGLE(identifier)(d); }
#else
static NSString *selected;
void chooseBackend(NSString *choice) {
  BOOL a = [choice isEqual:@"Auto"] && compatibleA();
  selected = resolveBackend(choice, a,
                            !a && [choice isEqual:@"Auto"] && compatibleB());
}
NSString *backend(void) {
  if (!selected)
    chooseBackend([NSUserDefaults.standardUserDefaults stringForKey:@"backend"]
                      ?: @"Auto");
  return selected;
}
BOOL compatible(void) {
  if ([backend() isEqual:@"A"])
    return compatibleA();
  return [backend() isEqual:@"B"] && compatibleB();
}
id createDisplay(unsigned hz) {
  if (!compatible() || existingDisplay())
    return nil;
  return [backend() isEqual:@"A"] ? createDisplayA(hz) : createDisplayB(hz);
}
unsigned identifier(id d) {
  if (!d)
    return 0;
  return [backend() isEqual:@"A"] ? identifierA(d) : identifierB(d);
}
#endif
NSString *resultKey(void) {
  return [@"compatibility." stringByAppendingString:backend()];
}
