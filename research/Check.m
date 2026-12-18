#import "Poko.h"
int main(int argc, char **argv) {
  @autoreleasepool {
    if (argc != 2)
      return 64;
    if (!strcmp(argv[1], "probe-worker"))
      return probeWorker(NO);
    if (!strcmp(argv[1], "lid-worker"))
      return probeWorker(YES);
    if (!strcmp(argv[1], "preflight"))
      return compatible() ? 0 : 11;
    BOOL lid = !strcmp(argv[1], "lid");
    if (!lid && strcmp(argv[1], "check"))
      return 64;
    unsigned i = CGMainDisplayID();
    Power p = readPower();
    uint32_t n = 0;
    CGDirectDisplayID ids[32];
    if (CGGetOnlineDisplayList(32, ids, &n) || n != 1 ||
        !CGDisplayIsBuiltin(i) || p.lid != 0 || p.ac != 1 || p.battery < 20) {
      puts("SKIP: require open lid, AC, battery >=20%, built-in only");
      return 10;
    }
    NSDictionary *r = runProbe(lid);
    printf("%s / layout: %s\n", [r[@"result"] UTF8String],
           [r[@"layout"] UTF8String]);
    if (![r[@"layout"] isEqual:@"matched"])
      return 20;
    return passed(r) ? 0 : 21;
  }
}
