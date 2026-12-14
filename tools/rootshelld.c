/*
 * rootshelld - persistent root shell daemon for Android 4.4 / Allwinner A31s.
 *
 * Listens on 0.0.0.0:12345, forks a child per connection, execs /system/bin/sh -i.
 *
 * Why these details matter (each one cost a debugging session):
 *   signal(SIGCHLD, reap)     reaps children; without it the process table fills
 *   signal(SIGHUP, SIG_IGN)   survives session teardown
 *   SO_REUSEADDR              lets it bind again immediately after a restart
 *   accept failure -> usleep   a transient error must not kill the listener
 *   setsid() + dup2 in child   the shell must be detached from the listener
 *
 * Build:
 *   zig cc -target arm-linux-musleabi -static -Os rootshelld.c -o rootshelld
 * (or aarm-linux-gnueabi-gcc -static)
 *
 * Install:
 *   copy to /system/bin/rootshelld, chmod 755
 *   register in /system/etc/init.yunos.rc:
 *     service k62shell /system/bin/rootshelld
 *         class main
 *         user root
 *         group root
 *         oneshot
 *
 * Do NOT start it with `&` from a script: it dies with the parent shell.
 * Init forks it, so its parent is init and it survives.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <signal.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <sys/wait.h>

static void reap(int s) { (void)s; while (waitpid(-1, NULL, WNOHANG) > 0) { } }

int main(void) {
    signal(SIGCHLD, reap);
    signal(SIGHUP, SIG_IGN);

    int s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return 1;
    int one = 1;
    setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));

    struct sockaddr_in a;
    memset(&a, 0, sizeof(a));
    a.sin_family = AF_INET;
    a.sin_addr.s_addr = htonl(INADDR_ANY);
    a.sin_port = htons(12345);

    if (bind(s, (struct sockaddr *)&a, sizeof(a)) < 0) return 2;
    if (listen(s, 8) < 0) return 3;

    for (;;) {
        int c = accept(s, NULL, NULL);
        if (c < 0) { usleep(100000); continue; }

        pid_t p = fork();
        if (p == 0) {
            close(0); close(1); close(2);
            dup2(c, 0); dup2(c, 1); dup2(c, 2);
            if (c > 2) close(c);
            setsid();
            execl("/system/bin/sh", "sh", "-i", (char *)0);
            _exit(1);
        }
        close(c);
    }
}
