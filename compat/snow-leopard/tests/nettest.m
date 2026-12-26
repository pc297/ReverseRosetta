#import <Foundation/Foundation.h>
#import <SystemConfiguration/SystemConfiguration.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <unistd.h>
#include <string.h>
#include <errno.h>

static void httpTest(NSString *url)
{
    NSLog(@"RRNET: Requesting %@", url);

    NSURLRequest *req = [NSURLRequest
        requestWithURL:[NSURL URLWithString:url]
        cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
        timeoutInterval:10.0];

    NSURLResponse *response = nil;
    NSError *error = nil;

    NSData *data = [NSURLConnection
        sendSynchronousRequest:req
        returningResponse:&response
        error:&error];

    if (data) {
        NSLog(@"RRNET: HTTP status=%ld bytes=%lu",
            (long)[(NSHTTPURLResponse *)response statusCode],
            (unsigned long)[data length]);
    } else {
        NSLog(@"RRNET: HTTP failed: %@", error);
    }
}

int main(int argc, char **argv)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int port = atoi(argv[1]);
    int fd;
    struct sockaddr_in addr;
    struct addrinfo hints, *result = NULL;
    int rc;

    NSLog(@"RRNET: Starting local TCP test");

    memset(&addr, 0, sizeof(addr));
    addr.sin_len = sizeof(addr);
    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);
    addr.sin_addr.s_addr = inet_addr("127.0.0.1");

    fd = socket(AF_INET, SOCK_STREAM, 0);

    if (fd >= 0) {
        rc = connect(fd, (struct sockaddr *)&addr, sizeof(addr));
        NSLog(@"RRNET: TCP connect=%d errno=%d",
            rc, rc < 0 ? errno : 0);
        close(fd);
    } else {
        NSLog(@"RRNET: socket failed errno=%d", errno);
    }

    httpTest([NSString stringWithFormat:
        @"http://127.0.0.1:%d/", port]);

    NSLog(@"RRNET: Starting DNS test");

    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;

    rc = getaddrinfo("example.com", "80", &hints, &result);
    NSLog(@"RRNET: DNS status=%d", rc);
    if (result) freeaddrinfo(result);

    NSLog(@"RRNET: Starting reachability test");

    SCNetworkReachabilityRef ref =
        SCNetworkReachabilityCreateWithName(NULL, "example.com");

    SCNetworkConnectionFlags flags = 0;

    if (ref) {
        Boolean ok = SCNetworkReachabilityGetFlags(ref, &flags);
        NSLog(@"RRNET: Reachability success=%d flags=0x%08x",
            ok, (unsigned int)flags);
        CFRelease(ref);
    }

    httpTest(@"http://example.com/");
    httpTest(@"https://example.com/");

    NSLog(@"RRNET: Finished");

    [pool drain];
    return 0;
}
