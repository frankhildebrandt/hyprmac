#include "jobs.h"
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <sys/ioctl.h>
#include <termios.h>
#include <unistd.h>

static volatile sig_atomic_t resized;

static void on_resize(int signal) {
    (void)signal;
    resized = 1;
}

// Darwin's sigwait can defer SIGHUP and SIGALRM until the next resize.
static int wait_for_resize(const sigset_t *prior) {
    while (!resized) {
        if (sigsuspend(prior) != -1 || errno != EINTR) return 1;
    }
    return 0;
}

// Leave the PTY full until the parent explicitly changes the grid.
static int slow_reader(const sigset_t *prior) {
    if (wait_for_resize(prior)) return 1;
    const char pattern[] = "0123456789abcdef";
    char buffer[512];
    size_t count = 0;
    while (count < 32768) {
        size_t remaining = 32768 - count;
        ssize_t n = read(0, buffer, remaining < sizeof(buffer) ? remaining : sizeof(buffer));
        if (n <= 0) return 1;
        for (ssize_t i = 0; i < n; i++) {
            if (buffer[i] != pattern[count++ % 16]) return 1;
        }
    }
    char end;
    if (read(0, &end, 1) != 1 || end != '!') return 1;
    dprintf(1, "\r\n\033[38;2;117;209;180mcomplete\033[0m");
    return read(0, &end, 1) == 1 && end == CTRL('d') ? 0 : 1;
}

static int cursor_probe(int exit_on_reply) {
    dprintf(1, "\033[3;5H\033[6n");
    const char *reply = "\033[3;5R";
    char key;
    while (*reply) {
        if (read(0, &key, 1) != 1 || key != *reply++) return 1;
    }
    if (exit_on_reply) return 0;
    dprintf(1, "OK");
    return read(0, &key, 1) == 1 && key == CTRL('d') ? 0 : 1;
}

// Request the same mouse modes as crossterm. Compare every input byte up to the test marker.
static int mouse_probe(void) {
    char expected[256];
    size_t count = 0;
    do {
        if (count == sizeof(expected) || read(0, &expected[count], 1) != 1) return 1;
    } while (expected[count++] != '!');
    dprintf(1, "\r\033[2Kprior\033[999;1H\r\n\033[H"
               "\033[?1000h\033[?1002h\033[?1003h\033[?1015h\033[?1006h"
               "https://example.net/docs");
    for (size_t i = 0; i < count; i++) {
        char byte;
        if (read(0, &byte, 1) != 1 || byte != expected[i]) return 1;
    }
    return 0;
}

int main(void) {
    alarm(12);
    sigset_t resize, prior;
    sigemptyset(&resize);
    sigaddset(&resize, SIGWINCH);
    if (signal(SIGWINCH, on_resize) == SIG_ERR) return 1;
    if (sigprocmask(SIG_BLOCK, &resize, &prior)) return 1;
    struct termios mode;
    struct winsize size;
    if (tcgetpgrp(0) != getpid() || tcgetattr(0, &mode) || ioctl(0, TIOCGWINSZ, &size)) return 1;
    cfmakeraw(&mode);
    if (tcsetattr(0, TCSANOW, &mode)) return 1;
    dprintf(1, "pid=%d %ux%u", getpid(), size.ws_col, size.ws_row);
    char text[128];
    for (size_t i = 0; i < sizeof(text); i++) {
        if (read(0, &text[i], 1) != 1) return 1;
        if (text[i] == CTRL('a')) return mouse_probe();
        if (text[i] == CTRL('d')) return 0;
        if (text[i] == CTRL('j')) return job_probe();
        if (text[i] == CTRL('o')) return orphan_probe();
        // A switch to cat acknowledges that the PTY processed the clear and its cursor query.
        if (text[i] == CTRL('b')) {
            dprintf(1, "\033[?2026h\033[2J");
            if (cursor_probe(1)) return 1;
        }
        if (text[i] == CTRL('b') || text[i] == CTRL('y')) {
            execl("/bin/cat", "cat", (char *)NULL);
            return 1;
        }
        if (text[i] == CTRL('x')) {
            unsigned char code;
            return read(0, &code, 1) == 1 ? code : 1;
        }
        if (text[i] == CTRL('e') || text[i] == CTRL('g')) return cursor_probe(text[i] == CTRL('g'));
        if (text[i] == CTRL('f')) return slow_reader(&prior);
        if (text[i] == CTRL('s')) {
            sigset_t mask;
            if (sigprocmask(SIG_SETMASK, NULL, &mask)) return 1;
            int blocked = sigismember(&mask, SIGALRM) || sigismember(&mask, SIGHUP)
                || sigismember(&mask, SIGINT);
            dprintf(1, "%s", blocked ? "blocked" : "ready");
            return 0;
        }
        if (text[i] == CTRL('n') || text[i] == CTRL('p')) {
            if (ioctl(0, TIOCGWINSZ, &size)) return 1;
            if (text[i] == CTRL('n')) dprintf(1, "\033[?2026h");
            dprintf(1, "%ux%u", size.ws_xpixel, size.ws_ypixel);
            return 0;
        }
        if (text[i] != '\r') continue;
        text[i] = '\0';
        if ((unsigned char)text[0] == 0xC3) {
            dprintf(1, "\r\n\033[38;2;117;209;180m%c", text[0]);
            usleep(65000);
            dprintf(1, "%s\033[0m", text + 1);
        } else {
            dprintf(1, "\r\n\033[38;2;117;209;180m%s\033[0m", text);
        }
        if (wait_for_resize(&prior) || ioctl(0, TIOCGWINSZ, &size)) return 1;
        dprintf(1, "\r\npid=%d %ux%u", getpid(), size.ws_col, size.ws_row);
        char key;
        return read(0, &key, 1) == 1 && key == CTRL('d') ? 0 : 1;
    }
    return 1;
}
