/* Local descriptor table and %fs as Wine uses them: an LDT entry whose base is a thread block, loaded into %fs,
   accessed fs-relative, kept across a signal handler, read back with mov/push. Output compared against
   tests/ldt.expected (Intel Leopard behaviour). */
#include <architecture/i386/table.h>
#include <i386/user_ldt.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>

static unsigned int block[64] = { 0x11111111, 0x22222222, 0x33333333 };
static volatile unsigned short in_handler;

static unsigned short get_fs(void) { unsigned short s; __asm__ volatile("movw %%fs,%0" : "=r"(s)); return s; }
static void set_fs(unsigned short s) { __asm__ volatile("movw %0,%%fs" : : "r"(s)); }
static unsigned int fs_read(unsigned int off) { unsigned int v; __asm__ volatile("movl %%fs:(%1),%0" : "=r"(v) : "r"(off)); return v; }
static void fs_write(unsigned int off, unsigned int v) { __asm__ volatile("movl %0,%%fs:(%1)" : : "r"(v), "r"(off) : "memory"); }

static char alt[65536] __attribute__((aligned(4096)));
static volatile int on_alt;

static void handler(int sig)
{
    char here;
    (void)sig;
    in_handler = get_fs();
    on_alt = &here >= alt && &here < alt + sizeof alt;   /* Wine finds its thread block from this stack */
}

int main(void)
{
    union ldt_entry e, back;
    unsigned int base = (unsigned int)block, pushed;
    int idx, n;
    memset(&e, 0, sizeof e);
    e.data.limit00 = 0xfff;
    e.data.base00 = base & 0xffff;
    e.data.base16 = (base >> 16) & 0xff;
    e.data.base24 = base >> 24;
    e.data.type = DESC_DATA_WRITE;
    e.data.dpl = USER_PRIV;
    e.data.present = 1;
    e.data.stksz = DESC_DATA_32B;
    idx = i386_set_ldt(LDT_AUTO_ALLOC, &e, 1);
    printf("set_ldt: %s\n", idx > 0 ? "ok" : "failed");
    if (idx <= 0) return 1;
    n = i386_get_ldt(idx, &back, 1);
    printf("get_ldt: %d, same %d\n", n, !memcmp(&e, &back, sizeof e));
    set_fs((unsigned short)(idx << 3 | 7));
    printf("fs is the selector: %d\n", get_fs() == (idx << 3 | 7));
    printf("fs:[0] %08x fs:[8] %08x\n", fs_read(0), fs_read(8));
    fs_write(4, 0xcafef00d);
    printf("written through fs: %08x\n", block[1]);
    __asm__ volatile("pushl %%fs\n\tpopl %0" : "=r"(pushed));
    printf("push fs: %d\n", (pushed & 0xffff) == (unsigned)(idx << 3 | 7));
    {
        stack_t ss, old;
        struct sigaction sa;
        ss.ss_sp = alt; ss.ss_size = sizeof alt; ss.ss_flags = 0;
        printf("sigaltstack: %d\n", sigaltstack(&ss, NULL));
        memset(&sa, 0, sizeof sa);
        sa.sa_handler = handler;
        sa.sa_flags = SA_ONSTACK;
        sigaction(SIGUSR1, &sa, NULL);
        raise(SIGUSR1);
        sigaltstack(NULL, &old);
        printf("handler on the alternate stack: %d, size back %d, flags %d\n", on_alt, (int)old.ss_size == (int)sizeof alt,
               old.ss_flags);
    }
    printf("fs in the handler %d, after it %d, fs:[0] %08x\n", in_handler == (idx << 3 | 7), get_fs() == (idx << 3 | 7), fs_read(0));
    set_fs(0x1f);
    printf("back to 0x1f: %d\n", get_fs() == 0x1f);
    return 0;
}
