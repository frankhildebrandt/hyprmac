#include <sys/ioctl.h>
#include <sys/types.h>

int start_pty(const char *binary, struct winsize size, int *master, pid_t *child);
