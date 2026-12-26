// The portals between the host program and the processor.

// The calls of the host. One method carries both calls of the processor. Each method of a portal
// has a queue of its own, so two methods could pass each other. One method keeps the order of the
// host.
interface ConnectalProcRequest;
  // nextStage == 0: the call `hostToProc(addr, data)`. The stage selects its effect.
  // nextStage == 1: the call `nextStage(data[1:0])`. Its result comes as `nextStageResult`.
  //                 The host makes no other call before this result.
  method Action hostCall(Bit#(1) nextStage, Bit#(32) addr, Bit#(32) data);
endinterface

// The answers to the host.
interface ConnectalProcIndication;
  // The next word of `procToHost`: a downloaded word, or a count at the end of a kernel
  // (the cycles, then the instructions).
  method Action procToHost(Bit#(32) word);
  // The result of a call of `nextStage`: 1 when the stage ended, 0 when it did not.
  method Action nextStageResult(Bit#(1) ended);
endinterface
