OS := $(shell uname -s)
CC = g++
CFLAGS = -l elf
ifeq ($(OS),Darwin)
CFLAGS += -I /opt/homebrew/include/libelf -I /opt/homebrew/include -L /opt/homebrew/lib
endif

DEPS = main.c loadelf.h mem_alloc.h ../protocol.h

vecadd: vecadd.cpp $(DEPS)
	$(CC) -o vecadd vecadd.cpp main.c $(CFLAGS)

sgemm: sgemm.cpp $(DEPS)
	$(CC) -o sgemm sgemm.cpp main.c $(CFLAGS)

# The processor has 8 warps.
MSTRESS_NUM_WARPS ?= 8

mstress: mstress.cpp $(DEPS)
	$(CC) -DMSTRESS_NUM_WARPS=$(MSTRESS_NUM_WARPS) -o mstress mstress.cpp main.c $(CFLAGS)

madmax: madmax.cpp $(DEPS)
	$(CC) -o madmax madmax.cpp main.c $(CFLAGS)

all: vecadd sgemm mstress madmax

clean:
	rm -rf *.o vecadd sgemm mstress madmax

.PHONY: clean all
.DEFAULT_GOAL := all
