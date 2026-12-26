#include <SystemConfiguration/SystemConfiguration.h>
#include <stdio.h>

static void check(const char *name)
{
    SCNetworkConnectionFlags flags = 0;
    SCNetworkReachabilityRef ref;
    Boolean ok;
    int error;

    printf("RRNET2: Checking %s\n", name);

    ref = SCNetworkReachabilityCreateWithName(NULL, name);
    if (!ref) {
        printf("RRNET2: Create failed\n");
        return;
    }

    ok = SCNetworkReachabilityGetFlags(ref, &flags);
    error = ok ? 0 : SCError();

    printf("RRNET2: success=%d flags=0x%08x error=%d (%s)\n",
        ok, (unsigned int)flags,
        error, SCErrorString(error));

    CFRelease(ref);
}

int main(void)
{
    setbuf(stdout, NULL);
    check("127.0.0.1");
    check("example.com");
    return 0;
}
