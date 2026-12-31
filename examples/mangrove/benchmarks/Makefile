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

# The number of warps of the processor: 8 or 16.
MSTRESS_NUM_WARPS ?= 8

mstress: mstress.cpp $(DEPS)
	$(CC) -DMSTRESS_NUM_WARPS=$(MSTRESS_NUM_WARPS) -o mstress mstress.cpp main.c $(CFLAGS)

mstress-w8: mstress.cpp $(DEPS)
	$(CC) -DMSTRESS_NUM_WARPS=8 -o $@ mstress.cpp main.c $(CFLAGS)

mstress-w16: mstress.cpp $(DEPS)
	$(CC) -DMSTRESS_NUM_WARPS=16 -o $@ mstress.cpp main.c $(CFLAGS)

madmax: madmax.cpp $(DEPS)
	$(CC) -o madmax madmax.cpp main.c $(CFLAGS)

all: vecadd sgemm mstress mstress-w8 mstress-w16 madmax

clean:
	rm -rf *.o vecadd sgemm mstress mstress-w8 mstress-w16 madmax

.PHONY: clean all
.DEFAULT_GOAL := all
