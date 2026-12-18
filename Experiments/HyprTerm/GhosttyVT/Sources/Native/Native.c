#include "Native.h"
#include <errno.h>
#include <libproc.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#include <util.h>

// Only exec or exit in the child of the Swift process.
pid_t launch_fixture(const char *binary, int *master) {
    struct winsize size = {.ws_row = 40, .ws_col = 120};
    pid_t pid = forkpty(master, NULL, NULL, &size);
    if (pid == 0) {
        char *const args[] = {(char *)binary, "fixture", NULL};
        char *const env[] = {"HYPRVT_FIXTURE=1", NULL};
        execve(binary, args, env);
        _exit(127);
    }
    return pid;
}

int reap_fixture(pid_t child) {
    int status;
    while (waitpid(child, &status, 0) < 0) {
        if (errno != EINTR) return 1;
    }
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}

int session_socket(const char *path, bool server) {
    struct sockaddr_un address = {.sun_family = AF_UNIX, .sun_len = sizeof(address)};
    if (strlcpy(address.sun_path, path, sizeof(address.sun_path)) >= sizeof(address.sun_path)) {
        errno = ENAMETOOLONG;
        return -1;
    }
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    struct sockaddr *addr = (struct sockaddr *)&address;
    if (server ? (bind(fd, addr, sizeof(address)) == 0 && listen(fd, 1) == 0)
               : connect(fd, addr, sizeof(address)) == 0) return fd;
    int error = errno;
    close(fd);
    errno = error;
    return -1;
}

int64_t resident_kib(pid_t pid) {
    struct proc_taskinfo info;
    int n = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, sizeof(info));
    return n == sizeof(info) ? (int64_t)(info.pti_resident_size / 1024) : -1;
}
