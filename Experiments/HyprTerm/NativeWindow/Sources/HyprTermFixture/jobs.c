#include "jobs.h"
#include <signal.h>
#include <stdio.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>

// The intermediate process exits while its child still belongs to the terminal.
int orphan_probe(void) {
    int hold[2];
    if (pipe(hold)) return 1;
    pid_t intermediate = fork();
    if (intermediate < 0) return 1;
    if (!intermediate) {
        pid_t worker = fork();
        if (worker) _exit(worker < 0);
        alarm(5);
        close(hold[1]);
        char byte;
        read(hold[0], &byte, 1);
        _exit(0);
    }
    close(hold[0]);
    int status;
    if (waitpid(intermediate, &status, 0) != intermediate || status) return 1;
    dprintf(1, "orphan");
    char byte;
    return read(0, &byte, 1) == 1 && byte == CTRL('d') ? 0 : 1;
}

// Model job control without a shell. The test releases the job with a single byte.
int job_probe(void) {
    char kind, key;
    if (read(0, &kind, 1) != 1) return 1;
    pid_t job = fork();
    if (job < 0) return 1;
    if (!job) {
        alarm(5);
        if (setpgid(0, 0) || raise(SIGSTOP)) _exit(1);
        if (kind == 'f') _exit(read(0, &key, 1) == 1 && key == '!' ? 0 : 1);
        for (;;) pause();
    }
    int status;
    if (waitpid(job, &status, WUNTRACED) != job || !WIFSTOPPED(status)) return 1;
    if (kind == 'f' && (signal(SIGTTOU, SIG_IGN) == SIG_ERR || tcsetpgrp(0, job))) return 1;
    if (kind != 's' && kill(job, SIGCONT)) return 1;
    dprintf(1, "job");
    if (kind == 'f') {
        if (waitpid(job, &status, 0) != job || status || tcsetpgrp(0, getpid())) return 1;
    } else {
        int ok = read(0, &key, 1) == 1 && key == '!';
        if (kill(job, SIGKILL) || waitpid(job, &status, 0) != job || !ok) return 1;
    }
    dprintf(1, "done");
    return read(0, &key, 1) == 1 && key == CTRL('d') ? 0 : 1;
}
