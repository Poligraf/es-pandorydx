/* jail USER PROGRAM [ARGS]: starts a program that talks to strangers without the rights of root. It becomes user number USER (64001 or 64002, which own
 * nothing on the box), keeps only the two rights to set up and use the network, can never get more, and may not call the parts of the kernel that are
 * most often used to break out (own namespaces, loading modules, looking into other programs, keyrings, ...). Any step that fails ends it. */
#define _GNU_SOURCE
#include <errno.h>
#include <grp.h>
#include <linux/audit.h>
#include <linux/capability.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/syscall.h>
#include <unistd.h>
#ifndef PR_CAP_AMBIENT
#define PR_CAP_AMBIENT 47
#define PR_CAP_AMBIENT_RAISE 2
#endif
#if defined(__arm__)
#define ARCH AUDIT_ARCH_ARM
#elif defined(__x86_64__)
#define ARCH AUDIT_ARCH_X86_64
#endif
#ifndef __NR_bpf
#define __NR_bpf 386        /* ARM; the toolchain's headers may be older */
#endif
#ifndef __NR_userfaultfd
#define __NR_userfaultfd 388
#endif
static int stop(const char *what) { fprintf(stderr, "jail: %s: %s\n", what, strerror(errno)); return 111; }
int main(int ac, char **av) {
    if (ac < 3) return 2;
    char *end; long id = strtol(av[1], &end, 10); if (*end || id < 64001 || id > 64002) return 2;
    static const int no[] = { __NR_unshare, __NR_setns, __NR_ptrace, __NR_process_vm_readv, __NR_process_vm_writev, __NR_init_module, __NR_finit_module, __NR_delete_module, __NR_kexec_load, __NR_mount, __NR_umount2,
        __NR_pivot_root, __NR_chroot, __NR_add_key, __NR_request_key, __NR_keyctl, __NR_perf_event_open, __NR_bpf, __NR_userfaultfd, __NR_personality, __NR_open_by_handle_at, __NR_quotactl, __NR_swapon, __NR_reboot };
    enum { N = sizeof no / sizeof *no };
    struct sock_filter f[N + 6]; int n = 0;
    f[n++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, arch));
    f[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, ARCH, 1, 0);
    f[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL);
    f[n++] = (struct sock_filter)BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr));
    for (int i = 0; i < N; i++) f[n++] = (struct sock_filter)BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, no[i], N - i, 0);
    f[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW);
    f[n++] = (struct sock_filter)BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM);
    struct sock_fprog prog = { n, f };

    struct rlimit core = { 0, 0 }, files = { 64, 64 }, size = { 65536, 65536 };
    if (setrlimit(RLIMIT_CORE, &core) || setrlimit(RLIMIT_NOFILE, &files) || setrlimit(RLIMIT_FSIZE, &size)) return stop("limits");
    for (int c = 0; c <= 63; c++) if (c != CAP_NET_ADMIN && c != CAP_NET_RAW && prctl(PR_CAPBSET_READ, c, 0, 0, 0) == 1 && prctl(PR_CAPBSET_DROP, c, 0, 0, 0)) return stop("rights");
    if (prctl(PR_SET_KEEPCAPS, 1, 0, 0, 0) || setgroups(0, NULL) || setresgid(id, id, id) || setresuid(id, id, id)) return stop("user");
    struct __user_cap_header_struct h = { _LINUX_CAPABILITY_VERSION_3, 0 }; struct __user_cap_data_struct d[2]; memset(d, 0, sizeof d);
    d[0].effective = d[0].permitted = d[0].inheritable = 1u << CAP_NET_ADMIN | 1u << CAP_NET_RAW;
    if (syscall(SYS_capset, &h, d) || prctl(PR_CAP_AMBIENT, PR_CAP_AMBIENT_RAISE, CAP_NET_ADMIN, 0, 0) || prctl(PR_CAP_AMBIENT, PR_CAP_AMBIENT_RAISE, CAP_NET_RAW, 0, 0)) return stop("rights");
    if (setuid(0) == 0 || geteuid() == 0) return stop("still root");
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) || prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &prog, 0, 0)) return stop("filter");
    const char *path = getenv("PATH"), *root = getenv("WIFI_ROOT"); static char p[512], r[512];
    snprintf(p, sizeof p, "PATH=%s", path ? path : "/usr/sbin:/usr/bin:/sbin:/bin"); snprintf(r, sizeof r, "WIFI_ROOT=%s", root ? root : "");
    char *env[] = { p, r, NULL };
    execvpe(av[2], av + 2, env); return stop(av[2]);
}
