#include <sys/ioctl.h>
#include <sys/types.h>

int start_pty(char *const args[], char *const env[], const char *directory,
              struct winsize size, int *master, pid_t *child, int failure);
