#include <stdio.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/types.h>
#include <unistd.h>
#include "loadelf.h"
#include "../protocol.h"
#ifdef __APPLE__
#include <sys/syslimits.h>
#else
#include <limits.h>
#endif

// The words of the instruction memory. A kernel must fit in it.
#define IMEM_WORDS (1u << 16)
// The bytes of the data memory.
#define DMEM_BYTES (1ull << 31)
// The most downloads that wait for a word at a time. Their words must fit in the buffers of the
// socket.
#define WINDOW 64

#ifdef __cplusplus
extern "C" {
#endif

void vx_upload_data_init(void);
uint64_t vx_upload_data(void);
uint32_t vx_kernel_arg(void);
uint32_t vx_download_data_req(void);
void vx_download_data_resp(uint32_t addr, uint32_t data);
void vx_validate(void);

#ifdef __cplusplus
}
#endif

static const char *server_path = "./vx_socket.server";
static const char *client_path = "./vx_socket.client";
static int server_sock = -1;
static int client_sock = -1;

static void host_to_proc(uint32_t addr, uint32_t data) {
  HostMsg m = {HOST_TO_PROC, addr, data};
  send_all(client_sock, &m, sizeof(m));
}

// The next message of the processor. It must have this kind.
static uint32_t get(uint32_t kind) {
  ProcMsg m;
  recv_all(client_sock, &m, sizeof(m));
  if (m.kind != kind) {
    fprintf(stderr, "CLIENT: message of kind %u, expected %u\n", m.kind, kind);
    exit(1);
  }
  return m.value;
}

// Ends the stage. The result is 0 while a call before it is not complete in the processor, so the
// call is made again. The result is always 0 for a stage that is not the present stage.
static void next_stage(uint32_t stage) {
  for (int i = 0; i < 1000000; i++) {
    HostMsg m = {NEXT_STAGE, 0, stage};
    send_all(client_sock, &m, sizeof(m));
    if (get(NEXT_STAGE_RESULT) == 1) return;
  }
  fprintf(stderr, "CLIENT: the stage %u does not end\n", stage);
  exit(1);
}

int main(int argc, char *const *argv) {
  char pathbuf[PATH_MAX] = {'\0'};
  if (argc < 2) {
    fprintf(stderr, "Usage: %s <path to kernel binary>\n", argv[0]);
    exit(1);
  }

  if (open(client_path, O_CREAT, 0666) == -1) {
    fprintf(stderr, "CLIENT: Error creating socket file: %s\n", strerror(errno));
    exit(1);
  }

  client_sock = socket(AF_UNIX, SOCK_STREAM, 0);
  if (client_sock == -1) {
    fprintf(stderr, "CLIENT: Socket error: %s\n", strerror(errno));
    exit(1);
  }

  struct sockaddr_un server_addr, client_addr;
  memset(&server_addr, 0, sizeof(server_addr));
  memset(&client_addr, 0, sizeof(client_addr));

  if (realpath(server_path, pathbuf) == NULL) {
    fprintf(stderr, "CLIENT: server_path resolution error: %s\n", strerror(errno));
    close(client_sock);
    exit(1);
  }
  server_addr.sun_family = AF_UNIX;
  strcpy(server_addr.sun_path, pathbuf);

  if (realpath(client_path, pathbuf) == NULL) {
    fprintf(stderr, "CLIENT: client_path resolution error: %s\n", strerror(errno));
    close(client_sock);
    exit(1);
  }
  client_addr.sun_family = AF_UNIX;
  strcpy(client_addr.sun_path, pathbuf);
  int len = sizeof(client_addr);

  unlink(pathbuf);
  if (bind(client_sock, (struct sockaddr *)&client_addr, len) == -1) {
    fprintf(stderr, "CLIENT: Client binding error. %s\n", strerror(errno));
    close(client_sock);
    exit(1);
  }

  if (connect(client_sock, (struct sockaddr*)&server_addr, len) == -1) {
    fprintf(stderr, "CLIENT: Connect error. %s\n", strerror(errno));
    close(client_sock);
    exit(1);
  }

  fprintf(stderr, "CLIENT: Connected to driver code.\n");

  uint64_t data = 0;
  static uint32_t image[IMEM_WORDS];
  uint32_t words = 0;
  uint32_t asked[WINDOW];
  int more = 1;

  // The stage after reset is DOWNLOAD_DATA. The next stage is LOAD_DATA.
  next_stage(DOWNLOAD_DATA);

  // The data memory gets the inputs and the image of the kernel. A kernel reads its constants
  // from the data memory.
  vx_upload_data_init();
  while ((data = vx_upload_data()) >> 32 != 1) {
    if (data >> 32 >= DMEM_BYTES) {
      fprintf(stderr, "Error, %d\n", __LINE__);
      goto cleanup_label;
    }
    host_to_proc((uint32_t)(data >> 32), (uint32_t)data);
  }

  if (vx_upload_kernel_init(argv[1]) != 0) {
    fprintf(stderr, "Error, %d\n", __LINE__);
    goto cleanup_label;
  }
  // A word of the image comes with its offset from the base address.
  while ((data = vx_upload_kernel()) >> 32 != 1) {
    if (data >> 32 != (uint64_t)words * 4 || words == IMEM_WORDS) {
      fprintf(stderr, "Error, %d: the kernel does not fit in the instruction memory\n", __LINE__);
      goto cleanup_label;
    }
    image[words++] = (uint32_t)data;
    host_to_proc((uint32_t)(data >> 32), (uint32_t)data);
  }
  next_stage(LOAD_DATA);

  // The instruction memory gets the image.
  for (uint32_t i = 0; i < words; i++) host_to_proc(i * 4, image[i]);
  next_stage(LOAD_KERNEL);

  // The start: the address of the first instruction, and the argument of the kernel. At the end
  // of the kernel the processor gives the count of cycles, then the count of instructions.
  host_to_proc(0, vx_kernel_arg());
  fprintf(stderr, "Cycles: %u ", get(PROC_TO_HOST));
  fprintf(stderr, "Instructions: %u ", get(PROC_TO_HOST));
  next_stage(EXEC);
  fprintf(stderr, "PASSED\n");

  // The downloads. The words come in the order of the requests.
  while (more) {
    int k = 0;
    while (k < WINDOW && (more = (data = vx_download_data_req()) != 1)) {
      asked[k++] = (uint32_t)data;
      host_to_proc((uint32_t)data, 0);
    }
    for (int i = 0; i < k; i++) vx_download_data_resp(asked[i], get(PROC_TO_HOST));
  }

  {
    HostMsg end = {CLOSE, 0, 0};
    send_all(client_sock, &end, sizeof(end)); // signal the server that I am done
  }
  vx_validate();

cleanup_label:
  close(client_sock);
  remove(pathbuf);
  return 0;
}

