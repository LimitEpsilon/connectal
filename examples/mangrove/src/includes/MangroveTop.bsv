// Printed by gen/Interface.lean from the netlist. Do not edit.
package MangroveTop;

typedef struct {
  Bit#(32) data;
  Bit#(32) addr;
} HostWrite deriving (Bits, Eq, FShow);

typedef struct {
  Bit#(64) byteen;
  Bit#(512) data;
  Bit#(25) addr;
  Bit#(1) write;
} LineRequest deriving (Bits, Eq, FShow);

interface MangroveTop;
  method Action hostToProc(Bit#(64) x);
  method ActionValue#(Bit#(32)) procToHost();
  method ActionValue#(Bit#(1)) nextStage(Bit#(2) x);
  method ActionValue#(Bit#(602)) ddrRequest();
  method Action ddrResponse(Bit#(512) x);
endinterface

import "BVI" mangrove =
module mkMangroveTop(MangroveTop);
  default_clock clk(CLK);
  default_reset rst(RST_N);

  // The request of each method is 1. The contract of the host allows this.
  port hostToProc_req = 1'b1;
  port procToHost_req = 1'b1;
  port nextStage_req = 1'b1;
  port ddrRequest_req = 1'b1;
  port ddrResponse_req = 1'b1;

  method hostToProc(hostToProc_arg) enable(hostToProc_en) ready(hostToProc_rdy);
  method procToHost_ret procToHost() enable(procToHost_en) ready(procToHost_rdy);
  method nextStage_ret nextStage(nextStage_arg) enable(nextStage_en) ready(nextStage_rdy);
  method ddrRequest_ret ddrRequest() enable(ddrRequest_en) ready(ddrRequest_rdy);
  method ddrResponse(ddrResponse_arg) enable(ddrResponse_en) ready(ddrResponse_rdy);

  // Each path of the netlist from an argument or an enable to an output.
  path (nextStage_arg, nextStage_ret);
  path (ddrResponse_en, ddrRequest_rdy);
  // The compiler refuses these paths from an argument to the ready of its own method, so they are not
  // declared. Call each of these methods from one rule, with an argument that comes from state:
  //   hostToProc_arg to hostToProc_rdy
  //   nextStage_arg to nextStage_rdy

  // The order of the methods in the schedule of the design: hostToProc, procToHost, nextStage, ddrResponse, ddrRequest.
  schedule hostToProc SB procToHost;
  schedule hostToProc SB nextStage;
  schedule hostToProc SB ddrResponse;
  schedule hostToProc SB ddrRequest;
  schedule procToHost SB nextStage;
  schedule procToHost SB ddrResponse;
  schedule procToHost SB ddrRequest;
  schedule nextStage SB ddrResponse;
  schedule nextStage SB ddrRequest;
  schedule ddrResponse SBR ddrRequest;  // ddrRequest_rdy reads ddrResponse_en
  schedule hostToProc C hostToProc;
  schedule procToHost C procToHost;
  schedule nextStage C nextStage;
  schedule ddrRequest C ddrRequest;
  schedule ddrResponse C ddrResponse;
endmodule

endpackage
