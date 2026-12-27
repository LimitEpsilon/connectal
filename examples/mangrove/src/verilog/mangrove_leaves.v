`default_nettype none

// A register of width W with no reset value.
module LeafRegU #(parameter W = 1) (
  input  wire CLK,
  input  wire read_req,
  output wire read_rdy,
  output wire [W-1:0] read_ret,
  input  wire write_req,
  input  wire [W-1:0] write_arg,
  input  wire write_en,
  output wire write_rdy
);
  reg [W-1:0] value;
  assign read_rdy = 1'h1;
  assign read_ret = value;
  assign write_rdy = 1'h1;
  always @(posedge CLK) begin
    if (write_en) begin
      value <= write_arg;
    end
  end
endmodule

// A wire of width W. The result of wget is {data, valid}, and 0 with no wset.
module LeafRWire #(parameter W = 1) (
  input  wire wget_req,
  output wire wget_rdy,
  output wire [W:0] wget_ret,
  input  wire wset_req,
  input  wire [W-1:0] wset_arg,
  input  wire wset_en,
  output wire wset_rdy
);
  wire valid = wset_req & wset_en;
  assign wget_rdy = 1'h1;
  assign wget_ret = {wset_arg & {W{valid}}, valid};
  assign wset_rdy = 1'h1;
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
  assign wget_rdy = 1'h1;
  assign wget_ret = wset_req & wset_en;
  assign wset_rdy = 1'h1;
endmodule

// A register of width 0, which holds no bit.
module LeafReg0 (
  input  wire read_req,
  output wire read_rdy,
  input  wire write_req,
  input  wire write_en,
  output wire write_rdy
);
  assign read_rdy = 1'h1;
  assign write_rdy = 1'h1;
endmodule

// A register of width W with the reset value INIT.
module LeafReg #(parameter W = 1, parameter [W-1:0] INIT = 0) (
  input  wire CLK,
  input  wire RST_N,
  input  wire read_req,
  output wire read_rdy,
  output wire [W-1:0] read_ret,
  input  wire write_req,
  input  wire [W-1:0] write_arg,
  input  wire write_en,
  output wire write_rdy
);
  reg [W-1:0] value;
  assign read_rdy = 1'h1;
  assign read_ret = value;
  assign write_rdy = 1'h1;
  always @(posedge CLK) begin
    if (!RST_N) begin
      value <= INIT;
    end else begin
      if (write_en) begin
        value <= write_arg;
      end
    end
  end
endmodule

// A block RAM of 2^AW words of width W with a write side and a read side. The argument of putW is {data, addr}.
module LeafBramWR #(parameter AW = 1, parameter W = 1) (
  input  wire CLK,
  input  wire read_req,
  output wire read_rdy,
  output wire [W-1:0] read_ret,
  input  wire putW_req,
  input  wire [AW+W-1:0] putW_arg,
  input  wire putW_en,
  output wire putW_rdy,
  input  wire putR_req,
  input  wire [AW-1:0] putR_arg,
  input  wire putR_en,
  output wire putR_rdy
);
  reg [W-1:0] out;
  reg [W-1:0] mem [0:(1<<AW)-1];
  wire [AW-1:0] addrW = putW_arg[AW-1:0];
  wire [W-1:0] dataW = putW_arg[AW+W-1:AW];
  assign read_rdy = 1'h1;
  assign read_ret = out;
  assign putW_rdy = 1'h1;
  assign putR_rdy = 1'h1;
  always @(posedge CLK) begin
    if (putW_en) begin
      mem[addrW] <= dataW;
    end
  end
  always @(posedge CLK) begin
    if (putR_en) begin
      out <= mem[putR_arg];
    end
  end
endmodule

// A block RAM of 2^AW words of width W with the sides A and B. The argument of a put is {data, addr, write}.
(* keep_hierarchy = "yes" *) module LeafBram #(parameter AW = 1, parameter W = 1) (
  input  wire CLK,
  input  wire readA_req,
  output wire readA_rdy,
  output wire [W-1:0] readA_ret,
  input  wire readB_req,
  output wire readB_rdy,
  output wire [W-1:0] readB_ret,
  input  wire putA_req,
  input  wire [AW+W:0] putA_arg,
  input  wire putA_en,
  output wire putA_rdy,
  input  wire putB_req,
  input  wire [AW+W:0] putB_arg,
  input  wire putB_en,
  output wire putB_rdy
);
  reg [W-1:0] outA;
  reg [W-1:0] outB;
  reg [W-1:0] mem [0:(1<<AW)-1];
  wire writeA = putA_arg[0];
  wire [AW-1:0] addrA = putA_arg[AW:1];
  wire [W-1:0] dataA = putA_arg[AW+W:AW+1];
  wire writeB = putB_arg[0];
  wire [AW-1:0] addrB = putB_arg[AW:1];
  wire [W-1:0] dataB = putB_arg[AW+W:AW+1];
  assign readA_rdy = 1'h1;
  assign readA_ret = outA;
  assign readB_rdy = 1'h1;
  assign readB_ret = outB;
  assign putA_rdy = 1'h1;
  assign putB_rdy = 1'h1;
  always @(posedge CLK) begin
    if (putA_en) begin
      if (writeA) begin
        mem[addrA] <= dataA;
        outA <= dataA;
      end else begin
        outA <= mem[addrA];
      end
    end
  end
  always @(posedge CLK) begin
    if (putB_en) begin
      if (writeB) begin
        mem[addrB] <= dataB;
        outB <= dataB;
      end else begin
        outB <= mem[addrB];
      end
    end
  end
endmodule

// A block RAM of 2^AW words of width W with one side. The argument of a put is {data, addr, write}.
module LeafBram1 #(parameter AW = 1, parameter W = 1) (
  input  wire CLK,
  input  wire read_req,
  output wire read_rdy,
  output wire [W-1:0] read_ret,
  input  wire put_req,
  input  wire [AW+W:0] put_arg,
  input  wire put_en,
  output wire put_rdy
);
  reg [W-1:0] out;
  reg [W-1:0] mem [0:(1<<AW)-1];
  wire write = put_arg[0];
  wire [AW-1:0] addr = put_arg[AW:1];
  wire [W-1:0] data = put_arg[AW+W:AW+1];
  assign read_rdy = 1'h1;
  assign read_ret = out;
  assign put_rdy = 1'h1;
  always @(posedge CLK) begin
    if (put_en) begin
      if (write) begin
        mem[addr] <= data;
        out <= data;
      end else begin
        out <= mem[addr];
      end
    end
  end
endmodule

// A memory of 2^AW words of width W that reads in the same cycle. The argument of write is {data, idx}.
module LeafLutRam #(parameter AW = 1, parameter W = 1) (
  input  wire CLK,
  input  wire read_req,
  input  wire [AW-1:0] read_arg,
  output wire read_rdy,
  output wire [W-1:0] read_ret,
  input  wire write_req,
  input  wire [AW+W-1:0] write_arg,
  input  wire write_en,
  output wire write_rdy
);
  (* ram_style = "distributed" *) reg [W-1:0] mem [0:(1<<AW)-1];
  wire [AW-1:0] idx = write_arg[AW-1:0];
  wire [W-1:0] data = write_arg[AW+W-1:AW];
  assign read_rdy = 1'h1;
  assign read_ret = mem[read_arg];
  assign write_rdy = 1'h1;
  always @(posedge CLK) begin
    if (write_en) begin
      mem[idx] <= data;
    end
  end
endmodule
`default_nettype wire
