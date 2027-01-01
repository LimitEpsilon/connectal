# The GPU of `examples/gpu`, as generated Verilog

The processor of this example is the Verilog module `mangrove` in `src/verilog`. The Lean project
grewtgi printed it from a design that is proved against an ISA specification. The example has the
two configurations of `examples/gpu`, each with 4 lanes and 4 banks: 8 warps and 16 warps. The
delay pipe of the data memory has 120 cycles in the simulation and 98 cycles on the board, as in
`examples/gpu`. A directory `src/verilog/wW-lL` has the processor with `W` warps and a delay pipe
of `L` cycles. The data memory is outside the module, as it is outside the proof.

## Build and run

    make build.verilator          # simulation, needs Verilator 5
    make build.vcu108             # the board
    make -C benchmarks            # the benchmark programs
    ./run.sh verilator vecadd     # or: ./run.sh vcu108 vecadd
    ./benchmark.sh                # repeated runs on the board; -b verilator for the simulation

A build has 8 warps. `WARP_NUM=16` on the command line of `make` gives 16 warps, for example
`make build.vcu108 WARP_NUM=16`. The build directory has the name of the board in both cases.
`benchmark.sh` runs both configurations: it needs the two build directories with the names
`vcu108-w8` and `vcu108-w16` (or `verilator-w8` and `verilator-w16` with `-b verilator`). So build
one configuration, rename its directory, and build the other. `benchmarks/mstress` is for 8 warps
(`MSTRESS_NUM_WARPS`), and `benchmarks/mstress-w8` and `benchmarks/mstress-w16` are for the two
configurations.

The board `verilator` gets the files with a delay pipe of 120 cycles, and each other board gets
the files with 98 cycles. `LATENCY=98` or `LATENCY=120` on the command line of `make` selects the
files. For example, `make build.verilator LATENCY=98` simulates the Verilog that the board gets.

`make build.bluesim` stops with a message. Bluesim does not support an imported Verilog module
(error G0084 of the compiler). The board `verilator` is the simulation of this example.

`CONNECTALDIR` is two directories above this one, unless the environment gives it.

A simulation run that fails at its start can leave the simulator `vlsim` alive, with 2.7 GB of
memory. Stop it before the next run.

In the simulation the four benchmarks give these counts:

| Benchmark | Cycles, 8 warps | Instructions, 8 warps | Cycles, 16 warps | Instructions, 16 warps |
|---|---|---|---|---|
| vecadd | 9,588 | 9,047 | 12,740 | 15,860 |
| sgemm | 237,514 | 275,419 | 143,234 | 282,235 |
| mstress | 174,364 | 100,244 | 344,582 | 200,180 |
| madmax | 315,109 | 1,203,931 | 313,340 | 1,210,747 |

A simulation build of `examples/gpu` has the same delay pipe of 120 cycles. So the counts of the
two examples in the simulation are for the same sizes.

With `LATENCY=98` the simulation gives the same instructions and these cycles:

| Benchmark | Cycles, 8 warps | Cycles, 16 warps |
|---|---|---|
| vecadd | 8,857 | 11,397 |
| sgemm | 208,632 | 122,064 |
| mstress | 143,852 | 283,427 |
| madmax | 313,599 | 311,238 |

## Files

| File | Contents |
|---|---|
| `src/verilog/w8-l98`, `src/verilog/w16-l98` | the processor for the board, with 8 and with 16 warps: `mangrove.v` and `mangrove_leaves.v`, printed, not edited |
| `src/verilog/w8-l120`, `src/verilog/w16-l120` | the same two files for the simulation, printed, not edited |
| `src/includes/MangroveTop.bsv` | the import of the module `mangrove`, printed, not edited |
| `src/includes/Ifc.bsv` | the two portals of the host |
| `src/ConnectalWrapper.bsv` | connects the processor to the portals and to the DDR |
| `floorplan-vcu108.xdc` | the clock regions of the processor on the board |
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
  that was read. The memory must answer the reads in the order of the requests. The memory takes
  a request with no enabled byte as a read. The processor sends no write with no enabled byte,
  by a proof in the Lean project, so the wrapper has no test for it.

The wrapper also makes the reset of the processor. The reset of the platform comes from one
register near the host logic, and the processor has thousands of registers with a reset. So the
reset goes through 2 registers in the wrapper, and on the device it then goes through a global
buffer (`mkResetBUFG`). The processor and the queues of the wrapper thus leave the reset 2 cycles
after the portals, and the host must send no call in these 2 cycles. The compiler gives the
warning G0043 for the 2 rules that call both the processor and an indication, because they use 2
resets.

On the board, the processor stays in the clock regions X0Y0 to X3Y4 (`floorplan-vcu108.xdc`).
These regions are below the controller of the memory and beside the PCIe block. The builds of
`examples/gpu` have their processor there, around the root of its clock. With no floorplan, two
builds of this example at 16 warps had the processor in the rows of the controller of the memory,
far from the root of the clock, and the processor missed 5 ns.

In the processor, the registers that hold only data have no reset. 2,613 register bits at 8 warps
and 3,871 bits at 16 warps have one. Each other register starts with any bits, and the proof in
the Lean project holds for all of them.

## Differences from `examples/gpu`

* The stages, the loaders and the instruction memory are inside the processor. The wrapper has no
  state machine.
* The processor has a reset of its own, through a global buffer.
* The processor has a floorplan on the board.
* The host portal has one request, `hostCall`, for both calls of the host. So the processor gets
  the calls in the order of the host.
* The processor sends no state message and no answer to a loaded word. The host ends each stage.
* The loader of the kernel writes the instruction memory only. The host writes the image of the
  kernel into the data memory in the stage `LOAD_DATA`, because a kernel reads its constants there.
* A kernel has no exit code and prints no character. An instruction that the processor does not
  support, or an access out of a memory, is undefined behaviour.
* A download asks for up to 64 words before it reads their answers.
* `benchmark.sh` has the option `-b` for the prefix of the two build directories.

## To print the files again

In the directory of the Lean project, after its build:

    lake env lean --run Main.lean mangrove <this directory>/src/verilog/w8-l98 <this directory>/src/includes
    lake env lean --run Main.lean mangrove <this directory>/src/verilog/w16-l98 <this directory>/src/includes warps=16
    lake env lean --run Main.lean mangrove <this directory>/src/verilog/w8-l120 <this directory>/src/includes latency=120
    lake env lean --run Main.lean mangrove <this directory>/src/verilog/w16-l120 <this directory>/src/includes warps=16 latency=120

A command writes the three printed files: the two Verilog files into the first directory, and
`MangroveTop.bsv` into the second. The package `MangroveTop` is the same text for the four
commands, and so is `mangrove_leaves.v`. The two files `mangrove.v` of one number of warps are
different only in the 18 lines of the register of the delay pipe. An argument `key=number` after
the directories sets a size. The command prints the sizes that it used. The keys and their values
with no argument are these:

| Key | With no argument | Meaning |
|---|---|---|
| `lanes` | 4 | the number of lanes (threads of a warp), a power of 2 |
| `warps` | 8 | the number of warps, a power of 2 |
| `banks` | 4 | the number of banks, a power of 2 and at most half of the warps |
| `imem` | 16 | the instruction memory has `2 ^ imem` words |
| `latency` | 98 | the number of cycles of the delay pipe of the data memory, not 0 |
| `divstages` | 4 | the number of stages of a divider, not 0 |

`examples/gpu` has these sizes as `THREAD_NUM`, `WARP_NUM`, `LOG_BANK_NUM` (the logarithm of
`banks`), `IMemAddrSz`, `Latency` and `DivStage`. The proof in the Lean project is for each choice
of these sizes. For the comparison with the ISA specification it needs at most 32 lanes. A bank
has at least 2 warps. In the Lean project, the printers are `Grewtgi/Net/Verilog.lean` and
`Grewtgi/Net/Verilog/Bluespec.lean`. The sizes and the names in the files are in
`Grewtgi/Examples/Mangrove/Top/HardwareNet.lean`.

The four files `mangrove.v` are those of the commit `f30d964` of the Lean project. The other
files are the same bytes as at the commit `b53cc38`. The Verilog files have these sums:

    6708da9c076ba41edeef9ab0b0dc7406caf0d2ef4f5ea524046ffb636b48ca8b  src/verilog/w8-l98/mangrove.v
    f082e393f48ded1d514bb24655a7eef0a9deb47f5e486abb8faa911da41e1a92  src/verilog/w16-l98/mangrove.v
    10a64ce244d9633d127aba033545664f774e5f54393b419c8fe90e6174221a4a  src/verilog/w8-l120/mangrove.v
    0bcb3be94a97280ce33d708472ceda08c7b7a6ad3a0b579dc70f7eff79c9a8e6  src/verilog/w16-l120/mangrove.v
    146352a30ea2837b44d33ebec26d9e4c9c59efeeedee5f23c8d0205dae2adb0f  mangrove_leaves.v, in each directory
