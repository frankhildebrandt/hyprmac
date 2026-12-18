#include "NativePTY.h"
#include <errno.h>
#include <signal.h>
#include <unistd.h>
#include <util.h>

// Dispatch workers can block the very signals used for PTY cleanup and job control.
static void reset_child_signals(void) {
    const int signals[] = {SIGHUP, SIGINT, SIGQUIT, SIGTERM, SIGPIPE, SIGALRM,
                           SIGCHLD, SIGTSTP, SIGTTIN, SIGTTOU, SIGWINCH};
    struct sigaction action = {.sa_handler = SIG_DFL};
    sigemptyset(&action.sa_mask);
    for (size_t i = 0; i < sizeof(signals) / sizeof(*signals); i++) {
        if (sigaction(signals[i], &action, NULL)) _exit(126);
    }
    if (sigprocmask(SIG_SETMASK, &action.sa_mask, NULL)) _exit(126);
}

// forkpty establishes the controlling terminal. Only use async-signal-safe calls in the child.
int start_pty(char *const args[], char *const env[], const char *directory,
              struct winsize size, int *master, pid_t *child) {
    int limit = getdtablesize();
    *child = forkpty(master, NULL, NULL, &size);
    if (*child == 0) {
        reset_child_signals();
        for (int fd = 3; fd < limit; fd++) close(fd);
        if (directory && chdir(directory)) _exit(126);
        execve(args[0], args, env);
        _exit(127);
    }
    return *child < 0 ? errno : 0;
}
