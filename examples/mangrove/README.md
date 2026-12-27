# The GPU of `examples/gpu`, as generated Verilog

The processor of this example is the Verilog module `mangrove` in `src/verilog`. The Lean project
grewtgi printed it from a design that is proved against an ISA specification. Its sizes are those
of the 8-warp build of `examples/gpu`: 4 lanes, 8 warps, 4 banks. The data memory is outside the
module, as it is outside the proof.

## Build and run

    make build.verilator          # simulation, needs Verilator 5
    make build.vcu108             # the board
    make -C benchmarks            # the benchmark programs (8 warps)
    ./run.sh verilator vecadd     # or: ./run.sh vcu108 vecadd
    ./benchmark.sh                # repeated runs on the board; -b verilator for the simulation

`make build.bluesim` stops with a message. Bluesim does not support an imported Verilog module
(error G0084 of the compiler). The board `verilator` simulates the Verilog that the board gets.

`CONNECTALDIR` is two directories above this one, unless the environment gives it.

A simulation run that fails at its start can leave the simulator `vlsim` alive, with 2.7 GB of
memory. Stop it before the next run.

In the simulation the four benchmarks give these counts:

| Benchmark | Cycles | Instructions |
|---|---|---|
| vecadd | 8,933 | 9,047 |
| sgemm | 207,897 | 275,419 |
| mstress | 143,570 | 100,244 |
| madmax | 313,439 | 1,203,931 |

The delay pipe of the data memory has 98 cycles here, in the simulation and on the board.
`examples/gpu` has 120 cycles in a simulation build and 98 on the board, so its counts in a
simulation are not for the same design.

## Files

| File | Contents |
|---|---|
| `src/verilog/mangrove.v`, `mangrove_leaves.v` | the processor, printed, not edited |
| `src/includes/MangroveTop.bsv` | the import of the module `mangrove`, printed, not edited |
| `src/includes/Ifc.bsv` | the two portals of the host |
| `src/ConnectalWrapper.bsv` | connects the processor to the portals and to the DDR |
| `main.cpp`, `protocol.h` | the driver: it relays between a benchmark program and the portals |
| `benchmarks/main.c` | the host protocol of a benchmark program |

These files are unchanged copies from `examples/gpu`: the four kernels, `loadelf.h`, `mem_alloc.h`,
the four benchmark sources, `run.sh` and the two scripts for the route reports.

## The processor and the host

The module has five methods. The wrapper only moves data between them and the outside:

* `hostToProc(addr, data)`. The stage selects its effect:
  * `LOAD_DATA`: writes the word into the data memory.
  * `LOAD_KERNEL`: writes the word into the instruction memory.
  * `EXEC`: starts a kernel at `addr` with the argument `data`.
  * `DOWNLOAD_DATA`: reads the word at `addr` of the data memory. The word comes by `procToHost`.
* `procToHost`. Gives the next word: a downloaded word, or at the end of a kernel the count of
  cycles and then the count of instructions.
* `nextStage(stage)`. Ends the stage when `stage` is the present stage and each earlier call is
  complete. The result is 1 then, and 0 otherwise. The order of the stages is `DOWNLOAD_DATA` (0,
  after reset), `LOAD_DATA` (1), `LOAD_KERNEL` (2), `EXEC` (3), and then `DOWNLOAD_DATA` again.
* `ddrRequest`, `ddrResponse`. A request of a line of 64 bytes to the data memory, and a line
  that was read. The memory must answer the reads in the order of the requests.

## Differences from `examples/gpu`

* The stages, the loaders and the instruction memory are inside the processor. The wrapper has no
  state machine.
* The host portal has one request, `hostCall`, for both calls of the host. So the processor gets
  the calls in the order of the host.
* The processor sends no state message and no answer to a loaded word. The host ends each stage.
* The loader of the kernel writes the instruction memory only. The host writes the image of the
  kernel into the data memory in the stage `LOAD_DATA`, because a kernel reads its constants there.
* A kernel has no exit code and prints no character. An instruction that the processor does not
  support, or an access out of a memory, is undefined behaviour.
* A download asks for up to 64 words before it reads their answers.
* `benchmark.sh` and `benchmarks/Makefile` have the one configuration of 8 warps.

## To print the files again

In the directory of the Lean project, after its build:

    lake env lean --run Main.lean mangrove <this directory>/src/verilog <this directory>/src/includes

The command writes the three printed files. In the Lean project, the printers are
`Grewtgi/Net/Verilog.lean` and `Grewtgi/Net/Verilog/Bluespec.lean`. The sizes of the processor and
the names in the files are in `Grewtgi/Examples/Mangrove/Top/HardwareNet.lean`.

The files here are those of the commit `e1c0230` of the Lean project. The Verilog files have
these sums:

    e7424ae8493c7a91ce8684ed92e3af1533e7b0545dd912193f0d482bac0d0702  src/verilog/mangrove.v
    146352a30ea2837b44d33ebec26d9e4c9c59efeeedee5f23c8d0205dae2adb0f  src/verilog/mangrove_leaves.v
