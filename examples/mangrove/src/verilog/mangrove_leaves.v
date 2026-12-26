`default_nettype none

// A register of width W with no reset value.
module LeafRegU #(parameter W = 1) (
  input  wire         CLK,
  input  wire         read_req,
  output wire         read_rdy,
  output wire [W-1:0] read_ret,
  input  wire         write_req,
  input  wire [W-1:0] write_arg,
  input  wire         write_en,
  output wire         write_rdy
);
  reg [W-1:0] value;               // State
  assign read_rdy = 1'b1;          // out: rdy of read
  assign read_ret = value;         // out: ret of read
  assign write_rdy = 1'b1;         // out: rdy of write
  always @(posedge CLK)
    if (write_en) value <= write_arg;       // next: en of write is 1
endmodule

// A wire of width W. The result of wget is {data, valid}, and 0 with no wset.
module LeafRWire #(parameter W = 1) (
  input  wire         wget_req,
  output wire         wget_rdy,
  output wire [W:0]   wget_ret,
  input  wire         wset_req,
  input  wire [W-1:0] wset_arg,
  input  wire         wset_en,
  output wire         wset_rdy
);
  wire valid = wset_req & wset_en;
  assign wget_rdy = 1'b1;                            // circOut: rdy of wget
  assign wget_ret = {wset_arg & {W{valid}}, valid};  // circOut: ret of wget (getOf)
  assign wset_rdy = 1'b1;                            // circOut: rdy of wset
endmodule

// A wire of width 0. The result of wget is the valid bit.
module LeafRWire0 (
  input  wire wget_req,
  output wire wget_rdy,
  output wire wget_ret,
  input  wire wset_req,
  input  wire wset_en,
  output wire wset_rdy
);
  assign wget_rdy = 1'b1;                // circOut: rdy of wget
  assign wget_ret = wset_req & wset_en;  // circOut: ret of wget (getOf)
  assign wset_rdy = 1'b1;                // circOut: rdy of wset
endmodule

// A register of width 0, which holds no bit.
module LeafReg0 (
  input  wire read_req,
  output wire read_rdy,
  input  wire write_req,
  input  wire write_en,
  output wire write_rdy
);
  assign read_rdy = 1'b1;   // out: rdy of read
  assign write_rdy = 1'b1;  // out: rdy of write
endmodule

// A register of width W with the reset value INIT.
module LeafReg #(parameter W = 1, parameter [W-1:0] INIT = 0) (
  input  wire         CLK,
  input  wire         RST_N,
  input  wire         read_req,
  output wire         read_rdy,
  output wire [W-1:0] read_ret,
  input  wire         write_req,
  input  wire [W-1:0] write_arg,
  input  wire         write_en,
  output wire         write_rdy
);
  reg [W-1:0] value;               // State
  assign read_rdy = 1'b1;          // out: rdy of read
  assign read_ret = value;         // out: ret of read
  assign write_rdy = 1'b1;         // out: rdy of write
  always @(posedge CLK)
    if (!RST_N) value <= INIT;     // init
    else if (write_en) value <= write_arg;  // next: en of write is 1
endmodule

// A block RAM of 2^AW words of width W with a write side and a read side, and no reset
// value. The argument of putW is {data, addr}. The argument of putR is the address.
module LeafBramWR #(parameter AW = 1, parameter W = 1) (
  input  wire            CLK,
  input  wire            read_req,
  output wire            read_rdy,
  output wire [W-1:0]    read_ret,
  input  wire            putW_req,
  input  wire [AW+W-1:0] putW_arg,
  input  wire            putW_en,
  output wire            putW_rdy,
  input  wire            putR_req,
  input  wire [AW-1:0]   putR_arg,
  input  wire            putR_en,
  output wire            putR_rdy
);
  reg [W-1:0] mem [0:(1<<AW)-1];             // State.mem
  reg [W-1:0] out;                           // State.out
  assign read_rdy = 1'b1;                    // out: rdy of read
  assign read_ret = out;                     // out: ret of read
  assign putW_rdy = 1'b1;                    // out: rdy of putW
  assign putR_rdy = 1'b1;                    // out: rdy of putR
  wire [AW-1:0] addrW = putW_arg[AW-1:0];    // WReq.addr
  wire [W-1:0]  dataW = putW_arg[AW+W-1:AW]; // WReq.data
  always @(posedge CLK)
    if (putW_en) mem[addrW] <= dataW;        // next: Step.mem, a write
  always @(posedge CLK)
    if (putR_en) out <= mem[putR_arg];       // next: Step.out, a read, else out stays
endmodule

// A block RAM of 2^AW words of width W with the sides A and B, and no reset value.
// The argument of a put is {data, addr, write}.
// A synthesis tool keeps the module as one unit.
(* keep_hierarchy = "yes" *) module LeafBram #(parameter AW = 1, parameter W = 1) (
  input  wire          CLK,
  input  wire          readA_req,
  output wire          readA_rdy,
  output wire [W-1:0]  readA_ret,
  input  wire          readB_req,
  output wire          readB_rdy,
  output wire [W-1:0]  readB_ret,
  input  wire          putA_req,
  input  wire [AW+W:0] putA_arg,
  input  wire          putA_en,
  output wire          putA_rdy,
  input  wire          putB_req,
  input  wire [AW+W:0] putB_arg,
  input  wire          putB_en,
  output wire          putB_rdy
);
  reg [W-1:0] mem [0:(1<<AW)-1];              // State.mem
  reg [W-1:0] outA;                           // State.out of side A
  reg [W-1:0] outB;                           // State.out of side B
  assign readA_rdy = 1'b1;                    // out: rdy of readA
  assign readA_ret = outA;                    // out: ret of readA
  assign putA_rdy = 1'b1;                     // out: rdy of putA
  assign readB_rdy = 1'b1;                    // out: rdy of readB
  assign readB_ret = outB;                    // out: ret of readB
  assign putB_rdy = 1'b1;                     // out: rdy of putB
  wire          writeA = putA_arg[0];         // Req.write
  wire [AW-1:0] addrA = putA_arg[AW:1];       // Req.addr
  wire [W-1:0]  dataA = putA_arg[AW+W:AW+1];  // Req.data
  always @(posedge CLK)
    if (putA_en) begin                        // next: a side with no enable keeps outA
      if (writeA) begin
        mem[addrA] <= dataA;                  // next: Step.mem, a write
        outA <= dataA;                        // next: Step.out, a write
      end else
        outA <= mem[addrA];                   // next: Step.out, a read
    end
  wire          writeB = putB_arg[0];         // Req.write
  wire [AW-1:0] addrB = putB_arg[AW:1];       // Req.addr
  wire [W-1:0]  dataB = putB_arg[AW+W:AW+1];  // Req.data
  always @(posedge CLK)
    if (putB_en) begin                        // next: a side with no enable keeps outB
      if (writeB) begin
        mem[addrB] <= dataB;                  // next: Step.mem, a write
        outB <= dataB;                        // next: Step.out, a write
      end else
        outB <= mem[addrB];                   // next: Step.out, a read
    end
endmodule

// A block RAM of 2^AW words of width W with one side, and no reset value.
// The argument of a put is {data, addr, write}.
module LeafBram1 #(parameter AW = 1, parameter W = 1) (
  input  wire          CLK,
  input  wire          read_req,
  output wire          read_rdy,
  output wire [W-1:0]  read_ret,
  input  wire          put_req,
  input  wire [AW+W:0] put_arg,
  input  wire          put_en,
  output wire          put_rdy
);
  reg [W-1:0] mem [0:(1<<AW)-1];            // State.mem
  reg [W-1:0] out;                          // State.out
  assign read_rdy = 1'b1;                   // out: rdy of read
  assign read_ret = out;                    // out: ret of read
  assign put_rdy = 1'b1;                    // out: rdy of put
  wire          write = put_arg[0];         // Req.write
  wire [AW-1:0] addr = put_arg[AW:1];       // Req.addr
  wire [W-1:0]  data = put_arg[AW+W:AW+1];  // Req.data
  always @(posedge CLK)
    if (put_en) begin                       // next: a side with no enable keeps out
      if (write) begin
        mem[addr] <= data;                  // next: State.mem, a write
        out <= data;                        // next: State.out, a write
      end else
        out <= mem[addr];                   // next: State.out, a read
    end
endmodule

// A memory of 2^AW words of width W with no reset value. A read gives the word at its
// address in the same cycle. The argument of write is {data, idx}.
module LeafLutRam #(parameter AW = 1, parameter W = 1) (
  input  wire            CLK,
  input  wire            read_req,
  input  wire [AW-1:0]   read_arg,
  output wire            read_rdy,
  output wire [W-1:0]    read_ret,
  input  wire            write_req,
  input  wire [AW+W-1:0] write_arg,
  input  wire            write_en,
  output wire            write_rdy
);
  (* ram_style = "distributed" *) reg [W-1:0] mem [0:(1<<AW)-1];  // State
  assign read_rdy = 1'b1;                     // out: rdy of read
  assign read_ret = mem[read_arg];            // out: ret of read
  assign write_rdy = 1'b1;                    // out: rdy of write
  wire [AW-1:0] idx  = write_arg[AW-1:0];     // WReq.idx
  wire [W-1:0]  data = write_arg[AW+W-1:AW];  // WReq.data
  always @(posedge CLK)
    if (write_en) mem[idx] <= data;           // next: en of write is 1
endmodule
`default_nettype wire
