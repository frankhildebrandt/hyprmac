#include <ghostty/vt.h>
#include <sys/types.h>

pid_t launch_fixture(const char *binary, int *master);
int reap_fixture(pid_t child);
int session_socket(const char *path, bool server);
int64_t resident_kib(pid_t pid);
static const GhosttyStyleFlags bold_flag = GHOSTTY_STYLE_FLAG_BOLD;
