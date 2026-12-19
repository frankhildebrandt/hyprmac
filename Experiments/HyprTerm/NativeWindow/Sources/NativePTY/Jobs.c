#include "NativePTY.h"
#include <errno.h>
#include <libproc.h>
#include <string.h>
#include <unistd.h>

// Require the original foreground program and account for jobs reparented off its process tree.
bool pty_program_is_alone(int master, pid_t pid, const char *executable) {
    if (tcgetpgrp(master) != pid) return false;
    char path[PROC_PIDPATHINFO_MAXSIZE];
    if (proc_pidpath(pid, path, sizeof(path)) <= 0 || strcmp(path, executable)) return false;

    struct proc_bsdinfo info;
    if (proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, sizeof(info)) != sizeof(info)
        || info.pbi_ppid != (uint32_t)getpid()) return false;
    pid_t jobs[8];
    errno = 0;
    if (proc_listchildpids(pid, jobs, sizeof(jobs)) != 0 || errno) return false;
    return proc_listpids(PROC_TTY_ONLY, info.e_tdev, jobs, sizeof(jobs)) == sizeof(pid_t)
        && jobs[0] == pid;
}
