#include <mach/mach.h>
#include <servers/bootstrap.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static const char *rr_service(const char *s)
{
    if (!s) return s;

    if (!strcmp(s, "com.apple.FontServer"))
        return "com.rrlab.FontServer";

    if (!strcmp(s, "com.apple.FontObjectsServer"))
        return "com.rrlab.FontObjectsServer";

    if (!strcmp(s, "com.apple.FontWorker"))
        return "com.rrlab.FontWorker";

    if (!strcmp(s, "com.apple.FontWorker.ATS"))
        return "com.rrlab.FontWorker.ATS";

    return s;
}

static kern_return_t rr_lookup(
    mach_port_t bp, char *s, mach_port_t *p)
{
    const char *name = rr_service(s);

    kern_return_t kr =
        bootstrap_look_up(bp, (char *)name, p);

    if (name != s)
        fprintf(stderr, "[RR PRIVATE] lookup %s: %d\n",
                name, kr);

    return kr;
}

static kern_return_t rr_checkin(
    mach_port_t bp, char *s, mach_port_t *p)
{
    const char *name = rr_service(s);

    kern_return_t kr =
        bootstrap_check_in(bp, (char *)name, p);

    if (name != s)
        fprintf(stderr, "[RR PRIVATE] checkin %s: %d\n",
                name, kr);

    return kr;
}

static kern_return_t rr_register(
    mach_port_t bp, char *s, mach_port_t p)
{
    return bootstrap_register(
        bp, (char *)rr_service(s), p);
}

static size_t rr_confstr(int name, char *buf, size_t len)
{
    const char *cache = getenv("RR_FONT_CACHE");

    if (cache && name == _CS_DARWIN_USER_CACHE_DIR) {
        size_t n = strlen(cache) + 1;

        if (buf && len) {
            strncpy(buf, cache, len - 1);
            buf[len - 1] = 0;
        }

        return n;
    }

    return confstr(name, buf, len);
}

__attribute__((used))
static const struct {
    const void *replacement;
    const void *original;
} rr_interpose[] __attribute__((section("__DATA,__interpose"))) = {
    { rr_lookup, bootstrap_look_up },
    { rr_checkin, bootstrap_check_in },
    { rr_register, bootstrap_register },
    { rr_confstr, confstr }
};
