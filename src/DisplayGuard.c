#include <CoreGraphics/CoreGraphics.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/ps/IOPSKeys.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <stdio.h>
#include <unistd.h>
#include <time.h>

static bool closed(void) {
    io_service_t root=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("IOPMrootDomain"));
    if(!root) return false;
    CFTypeRef lid=IORegistryEntryCreateCFProperty(root,CFSTR("AppleClamshellState"),NULL,0);
    IOObjectRelease(root);
    bool yes=lid && CFEqual(lid,kCFBooleanTrue);
    if(lid) CFRelease(lid);
    return yes;
}
static bool plugged(void) {
    CFTypeRef info=IOPSCopyPowerSourcesInfo();
    if(!info) return false;
    CFStringRef kind=IOPSGetProvidingPowerSourceType(info);
    bool ac=kind && CFEqual(kind,CFSTR(kIOPSACPowerValue));
    CFRelease(info);
    return ac;
}
static bool server(void) {
    CGDirectDisplayID ids[16]; uint32_t count=0;
    if(CGGetOnlineDisplayList(16,ids,&count)) return false;
    for(unsigned i=0;i<count;i++)
        if(CGDisplayVendorNumber(ids[i])==0x1234 && CGDisplayModelNumber(ids[i])==1080 &&
           CGDisplaySerialNumber(ids[i])==7319) return true;
    return false;
}
int main(int argc,char **argv) {
    IOPMAssertionID assertion=kIOPMNullAssertionID;
    for(;;sleep(2)) {
        bool lid=closed(), ac=plugged(), display=server();
        if(argc>1) {printf("closed=%d AC=%d server=%d\n",lid,ac,display);return 0;}
        bool need=lid && ac && display;
        if(need==(assertion!=kIOPMNullAssertionID)) continue;
        if(need) {
            if(IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep,
              kIOPMAssertionLevelOn,CFSTR("Server Display: closed on AC"),&assertion)!=kIOReturnSuccess) return 1;
        } else {
            if(IOPMAssertionRelease(assertion)!=kIOReturnSuccess) return 2;
            assertion=kIOPMNullAssertionID;
        }
        time_t now=time(NULL);
        fprintf(stderr,"guard=%d closed=%d AC=%d server=%d %s",need,lid,ac,display,ctime(&now));
    }
}
