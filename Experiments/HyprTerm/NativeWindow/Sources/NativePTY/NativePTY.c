#include "NativePTY.h"
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <unistd.h>
#include <util.h>

// Dispatch workers can block the very signals used for PTY cleanup and job control.
static int reset_child_signals(void) {
    const int signals[] = {SIGHUP, SIGINT, SIGQUIT, SIGTERM, SIGPIPE, SIGALRM,
                           SIGCHLD, SIGTSTP, SIGTTIN, SIGTTOU, SIGWINCH};
    struct sigaction action = {.sa_handler = SIG_DFL};
    sigemptyset(&action.sa_mask);
    for (size_t i = 0; i < sizeof(signals) / sizeof(*signals); i++) {
        if (sigaction(signals[i], &action, NULL)) return -1;
    }
    return sigprocmask(SIG_SETMASK, &action.sa_mask, NULL);
}

// Only the pre-exec child can write here. A program may legitimately exit 126 or 127.
static _Noreturn void failed(int fd, unsigned char status) {
    while (write(fd, &status, 1) == -1 && errno == EINTR) {}
    _exit(status);
}

// forkpty establishes the controlling terminal. Only use async-signal-safe calls in the child.
int start_pty(const char *executable, char *const args[], char *const env[], const char *directory,
              struct winsize size, int *master, pid_t *child, int failure) {
    if (fcntl(failure, F_SETFD, FD_CLOEXEC) < 0) return errno;
    int limit = getdtablesize();
    *child = forkpty(master, NULL, NULL, &size);
    if (*child == 0) {
        if (reset_child_signals()) failed(failure, 126);
        for (int fd = 3; fd < limit; fd++) {
            if (fd != failure) close(fd);
        }
        if (directory && chdir(directory)) failed(failure, 126);
        execve(executable, args, env);
        failed(failure, 127);
    }
    return *child < 0 ? errno : 0;
}
