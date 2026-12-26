// The messages on the socket between the driver (main.cpp) and a benchmark program
// (benchmarks/main.c).
#pragma once
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/socket.h>

// The stages of the processor. The stage after reset is DOWNLOAD_DATA.
enum { DOWNLOAD_DATA = 0, LOAD_DATA = 1, LOAD_KERNEL = 2, EXEC = 3 };

// From the benchmark program: a call of `hostToProc(addr, data)`, a call of `nextStage(data)`, or
// the end.
enum { HOST_TO_PROC = 0, NEXT_STAGE = 1, CLOSE = 2 };
typedef struct { uint32_t kind, addr, data; } HostMsg;

// To the benchmark program: a word of `procToHost`, or the result of a call of `nextStage`.
enum { PROC_TO_HOST = 0, NEXT_STAGE_RESULT = 1 };
typedef struct { uint32_t kind, value; } ProcMsg;

// Both functions end the program when the socket fails or closes.
static inline void send_all(int sock, const void *p, size_t n) {
  const char *b = (const char *)p;
  while (n > 0) {
    ssize_t k = send(sock, b, n, 0);
    if (k < 0 && errno == EINTR) continue;
    if (k <= 0) { perror("send"); exit(1); }
    b += k; n -= (size_t)k;
  }
}
static inline void recv_all(int sock, void *p, size_t n) {
  char *b = (char *)p;
  while (n > 0) {
    ssize_t k = recv(sock, b, n, 0);
    if (k < 0 && errno == EINTR) continue;
    if (k <= 0) { fprintf(stderr, "recv: %s\n", k == 0 ? "closed" : "error"); exit(1); }
    b += k; n -= (size_t)k;
  }
}
