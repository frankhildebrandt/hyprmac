#include <stdbool.h>
#include <sys/ioctl.h>
#include <sys/types.h>

int start_pty(const char *executable, char *const args[], char *const env[], const char *directory,
              struct winsize size, int *master, pid_t *child, int failure);

bool pty_program_is_alone(int master, pid_t pid, const char *executable);
bool pty_working_directory(pid_t pid, char *path, size_t capacity);
