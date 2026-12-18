#include "NativePTY.h"
#include <errno.h>
#include <unistd.h>
#include <util.h>

// forkpty establishes the controlling terminal. Only use async-signal-safe calls in the child.
int start_pty(char *const args[], char *const env[], const char *directory,
              struct winsize size, int *master, pid_t *child) {
    int limit = getdtablesize();
    *child = forkpty(master, NULL, NULL, &size);
    if (*child == 0) {
        for (int fd = 3; fd < limit; fd++) close(fd);
        if (directory && chdir(directory)) _exit(126);
        execve(args[0], args, env);
        _exit(127);
    }
    return *child < 0 ? errno : 0;
}
