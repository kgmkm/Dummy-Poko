#import <AppKit/AppKit.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
typedef struct {
  int lid, ac, battery;
} Power;
Power readPower(void);
BOOL eligible(Power p, BOOL server, BOOL healthy);
BOOL renewGuard(IOPMAssertionID *token, BOOL needed, double seconds);
void watchPower(void (*changed)(void));
BOOL compatible(void);
BOOL existingDisplay(void);
id createDisplay(unsigned hz);
BOOL setRate(id display, unsigned hz);
unsigned identifier(id display);
BOOL separate(unsigned i);
NSString *health(unsigned i, unsigned hz);
int guardHeld(NSNumber *pid);
int probeWorker(BOOL lid);
NSDictionary *runProbe(BOOL lid);
NSString *probeSummary(NSDictionary *result);
NSString *probeVersion(void);
BOOL passed(NSDictionary *result);

// Backend choice is pinned while a screen or a probe is active.
BOOL compatibleA(void);
BOOL compatibleB(void);
id createDisplayA(unsigned hz);
id createDisplayB(unsigned hz);
unsigned identifierA(id display);
unsigned identifierB(id display);
NSString *resolveBackend(NSString *choice, BOOL hasA, BOOL hasB);
void chooseBackend(NSString *choice);
NSString *backend(void);
NSString *resultKey(void);
