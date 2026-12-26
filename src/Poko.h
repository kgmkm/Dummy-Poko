#import <AppKit/AppKit.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
typedef struct {
  int lid, ac, battery;
} Power;
Power readPower(void);
BOOL eligible(Power p, BOOL server, BOOL healthy);
typedef enum {
  GuardOff,
  GuardDisplay,
  GuardSystem,
  GuardStandby = 4
} GuardKind;
GuardKind guardFor(Power p, BOOL server, BOOL healthy, BOOL openLid);
BOOL batteryAllowsGuard(int battery, BOOL *low);
GuardKind serverGuard(Power p, BOOL server, BOOL ready, BOOL asleep,
                      BOOL openLid);
BOOL refreshLease(IOPMAssertionID *token, GuardKind current, GuardKind need,
                  double seconds);
BOOL renewLease(IOPMAssertionID *token, GuardKind kind, double seconds);
BOOL renewGuard(IOPMAssertionID *token, BOOL needed, double seconds);
void watchPower(void (*changed)(void));
BOOL compatible(void);
typedef enum { ScreenUnknown, ScreenAbsent, ScreenPresent } ScreenPresence;
ScreenPresence screenPresence(void);
BOOL existingDisplay(void);
BOOL matchesDisplay(unsigned i);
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
BOOL needsProbe(NSDictionary *result);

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

// Only a witnessed short power interruption can arm a single wake request.
typedef struct {
  int phase;
  double lost, restored;
} CableRecovery;
typedef enum { CableIdle, CableWatch, CableWake } CableAction;
CableAction cableStep(CableRecovery *r, Power p, BOOL serving, BOOL ready,
                      BOOL asleep, double t);
