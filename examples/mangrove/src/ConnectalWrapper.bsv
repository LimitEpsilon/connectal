`include "ConnectalProjectConfig.bsv"

import FIFOF::*;
import GetPut::*;

import DRAMController::*;
import DRAMControllerTypes::*;
import DDR4Controller::*;
import DDR4Common::*;
import Clocks          :: *;
`ifdef SIMULATION
import DDR4Sim::*;
`else
import DefaultValue    :: *;
import XilinxCells     :: *;
`endif
import HostInterface::*;

import Ifc::*;
import MangroveTop::*;

// A call of the host, as the portal gives it.
typedef struct {
  Bit#(1) nextStage;
  Bit#(32) addr;
  Bit#(32) data;
} HostCall deriving (Bits, Eq, FShow);

interface Top_Pins;
`ifndef SIMULATION
  interface DDR4_Pins_Single_VCU108 pins_ddr4;
`endif
endinterface

interface ConnectalWrapper;
  interface ConnectalProcRequest connectProc;
  interface Top_Pins pins;
endinterface

// The processor is the Verilog module `mangrove` (src/verilog), behind `mkMangroveTop`. The host
// stages, the loaders and the instruction memory are inside it. This module connects its methods
// to the portals of the host and to the data memory. Each rule only moves data.
module mkConnectalWrapper#(HostInterface host, ConnectalProcIndication ind) (ConnectalWrapper);
  Clock curr_clk <- exposeCurrentClock();
  Reset curr_rst_n <- exposeCurrentReset();

  // The reset of the processor and of the queues of this module. The reset of the platform comes
  // from one register near the host logic. The processor has thousands of registers with a reset,
  // and the placement can put them far from that register. So the reset goes through 2 registers
  // here, and on the device it then goes through a global buffer. The delay from the buffer to a
  // register does not depend on the place of the register. The processor and the queues leave
  // the reset 2 cycles after the portals. The host sends no call in that time.
  Reset local_rst_n <- mkSyncReset(2, curr_rst_n, curr_clk);
`ifdef SIMULATION
  Reset proc_rst_n = local_rst_n;
`else
  Reset proc_rst_n <- mkResetBUFG(reset_by local_rst_n);
`endif

  MangroveTop proc         <- mkMangroveTop(reset_by proc_rst_n);
  FIFOF#(HostCall) callQ   <- mkFIFOF(reset_by proc_rst_n);

`ifdef SIMULATION
  DDR4_User_VCU108 ddrServer <- mkDDR4Simulator(reset_by proc_rst_n);
`else
  // DDR4 C1
  let sys_clk1 = host.tsys_clk1_300mhz;
  let sys_rst1 <- mkAsyncResetFromCR(20, sys_clk1);

  DDR4_Controller_VCU108 ddr4_ctrl_0 <- mkDDR4Controller_VCU108(defaultValue, clocked_by sys_clk1, reset_by sys_rst1);

  Clock ddr4clk0 = ddr4_ctrl_0.user.clock;
  Reset ddr4rstn0 = ddr4_ctrl_0.user.reset_n;

  let ddrServer <- mkDDR4ServerSync(ddr4_ctrl_0.user, ddr4clk0, ddr4rstn0, curr_clk, proc_rst_n);
`endif // SIMULATION

  // The data memory answers the reads in the order of the requests.
  (* fire_when_enabled *)
  rule response_ddr;
    let line <- ddrServer.read_data;
    proc.ddrResponse(truncate(line));
  endrule

  // The memory takes a request with no enabled byte as a read. The processor sends no write with
  // no enabled byte: the proof of the system in the Lean project shows it, and the model of the
  // memory there does not define such a request. The processor waits for no line after a write.
  (* fire_when_enabled *)
  rule request_ddr;
    let r <- proc.ddrRequest;
    LineRequest req = unpack(r);
    Bool write = req.write == 1;
    ddrServer.request({req.addr, 3'b0}, write ? extend(req.byteen) : 0, extend(req.data));
  endrule

  (* fire_when_enabled *)
  rule host_to_proc(callQ.first.nextStage == 0);
    let c <- toGet(callQ).get;
    proc.hostToProc(pack(HostWrite {addr: c.addr, data: c.data}));
  endrule

  (* fire_when_enabled *)
  rule next_stage(callQ.first.nextStage == 1);
    let c <- toGet(callQ).get;
    let ended <- proc.nextStage(truncate(c.data));
    ind.nextStageResult(ended);
  endrule

  (* fire_when_enabled *)
  rule proc_to_host;
    let w <- proc.procToHost;
    ind.procToHost(w);
  endrule

  interface ConnectalProcRequest connectProc;
    method Action hostCall(Bit#(1) nextStage, Bit#(32) addr, Bit#(32) data);
      callQ.enq(HostCall {nextStage: nextStage, addr: addr, data: data});
    endmethod
  endinterface

  interface Top_Pins pins;
`ifndef SIMULATION
    interface DDR4_Pins_Single_VCU108 pins_ddr4;
      interface pins_c0 = ddr4_ctrl_0.ddr4;
    endinterface
`endif
  endinterface
endmodule
