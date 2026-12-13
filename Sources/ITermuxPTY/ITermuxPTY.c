#include "ITermuxPTY.h"
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <util.h>

int itermux_pty_spawn(const char *shell_path, const char *working_directory, int *master_fd, pid_t *child_pid) {
    if (!shell_path || !master_fd || !child_pid) { errno = EINVAL; return -1; }
    int master = -1;
    pid_t pid = forkpty(&master, NULL, NULL, NULL);
    if (pid < 0) return -1;
    if (pid == 0) {
        if (working_directory && chdir(working_directory) != 0)
            dprintf(STDERR_FILENO, "ITermux: cannot change directory: %s\r\n", strerror(errno));
        setenv("TERM", "xterm-256color", 1);
        setenv("COLORTERM", "truecolor", 1);
        setenv("TERM_PROGRAM", "ITermux", 1);
        execl(shell_path, shell_path, "-l", (char *)NULL);
        dprintf(STDERR_FILENO, "ITermux: cannot start shell %s: %s\r\n", shell_path, strerror(errno));
        _exit(127);
    }
    *master_fd = master;
    *child_pid = pid;
    return 0;
}
ssize_t itermux_pty_read(int fd, void *buffer, size_t capacity) {
    ssize_t result;
    do { result = read(fd, buffer, capacity); } while (result < 0 && errno == EINTR);
    return result;
}
ssize_t itermux_pty_write(int fd, const void *buffer, size_t length) {
    const char *bytes = (const char *)buffer;
    size_t written = 0;
    while (written < length) {
        ssize_t result = write(fd, bytes + written, length - written);
        if (result < 0 && errno == EINTR) continue;
        if (result <= 0) return result;
        written += (size_t)result;
    }
    return (ssize_t)written;
}
int itermux_pty_resize(int fd, unsigned short columns, unsigned short rows) {
    struct winsize size;
    memset(&size, 0, sizeof(size));
    size.ws_col = columns; size.ws_row = rows;
    return ioctl(fd, TIOCSWINSZ, &size);
}
void itermux_pty_interrupt(int fd) {
    const char interrupt_character = 3;
    (void)write(fd, &interrupt_character, 1);
}
void itermux_pty_close(int fd, pid_t child_pid) {
    if (fd >= 0) close(fd);
    if (child_pid > 0) {
        (void)kill(-child_pid, SIGHUP);
        (void)kill(child_pid, SIGHUP);
        (void)waitpid(child_pid, NULL, WNOHANG);
    }
}
