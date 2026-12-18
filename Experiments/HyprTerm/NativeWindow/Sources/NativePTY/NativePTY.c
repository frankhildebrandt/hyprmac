#include "NativePTY.h"
#include <errno.h>
#include <unistd.h>
#include <util.h>

// forkpty establishes the controlling terminal. Only use async-signal-safe calls in the child.
int start_pty(const char *binary, struct winsize size, int *master, pid_t *child) {
    char *args[] = {(char *)binary, NULL};
    char *env[] = {"TERM=xterm-256color", NULL};
    int limit = getdtablesize();
    *child = forkpty(master, NULL, NULL, &size);
    if (*child == 0) {
        for (int fd = 3; fd < limit; fd++) close(fd);
        execve(binary, args, env);
        _exit(127);
    }
    return *child < 0 ? errno : 0;
}
