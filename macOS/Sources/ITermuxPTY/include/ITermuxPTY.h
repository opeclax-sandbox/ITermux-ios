#ifndef ITERMUX_PTY_H
#define ITERMUX_PTY_H
#include <stddef.h>
#include <sys/types.h>
#ifdef __cplusplus
extern "C" {
#endif
int itermux_pty_spawn(const char *shell_path, const char *working_directory, int *master_fd, pid_t *child_pid);
ssize_t itermux_pty_read(int fd, void *buffer, size_t capacity);
ssize_t itermux_pty_write(int fd, const void *buffer, size_t length);
int itermux_pty_resize(int fd, unsigned short columns, unsigned short rows);
void itermux_pty_interrupt(int fd);
void itermux_pty_close(int fd, pid_t child_pid);
#ifdef __cplusplus
}
#endif
#endif
