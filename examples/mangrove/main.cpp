#include <cstdio>
#include <cstring>
#include <cerrno>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/types.h>
#include <unistd.h>
#include <pthread.h>
#ifdef __APPLE__
#include <sys/syslimits.h>
#else
#include <limits.h>
#endif

#include "ConnectalProcIndication.h"
#include "ConnectalProcRequest.h"
#include "protocol.h"

using namespace std;

static ConnectalProcRequestProxy *connectalProc = 0;
static PortalPoller *poller = 0;

// Body of the poller thread; PortalPoller::threadFn is public but its own
// start() only creates a thread for an auto-started poller.
static void *poller_worker(void *p) {
  ((PortalPoller *)p)->threadFn(p);
  return 0;
}
static const char *server_path = "./vx_socket.server";
static int server_sock = -1;
static int client_sock = -1;

// The thread of the poller runs both indications, one at a time. So the messages on the socket do
// not mix.
class ConnectalProcIndication : public ConnectalProcIndicationWrapper {
public:
  virtual void procToHost(uint32_t word) {
    ProcMsg m = {PROC_TO_HOST, word};
    send_all(client_sock, &m, sizeof(m));
  }
  virtual void nextStageResult(uint8_t ended) {
    ProcMsg m = {NEXT_STAGE_RESULT, (uint32_t)(ended & 1)};
    send_all(client_sock, &m, sizeof(m));
  }
  ConnectalProcIndication(unsigned int id, PortalPoller *poller)
      : ConnectalProcIndicationWrapper(id, poller) {}
};

static ConnectalProcIndication *ind = 0;
int main(int argc, char *const *argv) {
  char pathbuf[PATH_MAX] = {'\0'};
  if (argc < 3) {
    fprintf(stderr, "Usage: %s <name of host binary> <arguments to host binary>\n", argv[0]);
    exit(1);
  }

  if (open(server_path, O_CREAT, 0666) == -1) {
    fprintf(stderr, "SERVER: Error creating socket file: %s\n", strerror(errno));
    exit(1);
  }

  server_sock = socket(AF_UNIX, SOCK_STREAM, 0);
  if (server_sock == -1) {
    fprintf(stderr, "SERVER: Socket error: %s\n", strerror(errno));
    exit(1);
  }

  struct sockaddr_un server_addr, client_addr;
  memset(&server_addr, 0, sizeof(server_addr));
  memset(&client_addr, 0, sizeof(client_addr));

  if (realpath(server_path, pathbuf) == NULL) {
    fprintf(stderr, "SERVER: server_path resolution error: %s\n", strerror(errno));
    close(server_sock);
    exit(1);
  }
  server_addr.sun_family = AF_UNIX;
  strcpy(server_addr.sun_path, pathbuf);
  int len = sizeof(server_addr);

  unlink(pathbuf);
  if (bind(server_sock, (struct sockaddr *)&server_addr, len) == -1) {
    fprintf(stderr, "SERVER: Server binding error. %s\n", strerror(errno));
    close(server_sock);
    exit(1);
  }

  if (listen(server_sock, 1) == -1) {
    fprintf(stderr, "SERVER: Listen error: %s\n", strerror(errno));
    close(server_sock);
    exit(1);
  }

  pid_t pid;

  pid = fork();

  if (pid < 0) {
    fprintf(stderr, "Failed to fork, %s\n", strerror(errno));
    close(server_sock);
    exit(1);
  }

  if (pid == 0) {
    char *env[] = {NULL};

    if (realpath(argv[1], pathbuf) == NULL) {
      fprintf(stderr, "Failed to execute %s, %s\n", argv[1], strerror(errno));
      exit(1);
    }

    execve(pathbuf, argv + 1, env);

    fprintf(stderr, "Failed to execute %s, %s\n", argv[1], strerror(errno));
    exit(1);
  }

  client_sock = accept(server_sock, (struct sockaddr *)&client_addr, (socklen_t*)&len);
  if (client_sock == -1) {
    fprintf(stderr, "SERVER: Accept error: %s\n", strerror(errno));
    close(server_sock);
    close(client_sock);
    exit(1);
  }

  // Both portals go on a poller whose thread is started only after they are
  // fully constructed. With the default (auto-started) poller an indication
  // could be dispatched to `ind` while its constructor was still running,
  // i.e. before its vtable was installed.
  poller = new PortalPoller(0);
  connectalProc = new ConnectalProcRequestProxy(IfcNames_ConnectalProcRequestS2H, poller);
  ind = new ConnectalProcIndication(IfcNames_ConnectalProcIndicationH2S, poller);
  pthread_t poller_thread;
  int poller_status = pthread_create(&poller_thread, NULL, poller_worker, poller);
  if (poller_status != 0) {
    fprintf(stderr, "SERVER: Failed to start poller thread: %s\n", strerror(poller_status));
    exit(1);
  }
  sem_wait(&poller->sem_startup);

  for (;;) {
    HostMsg m;
    recv_all(client_sock, &m, sizeof(m));
    if (m.kind == HOST_TO_PROC)
      connectalProc->hostCall(0, m.addr, m.data);
    else if (m.kind == NEXT_STAGE)
      connectalProc->hostCall(1, 0, m.data);
    else
      break;
  }

  close(server_sock);
  close(client_sock);
  remove(pathbuf);
  return 0;
}
