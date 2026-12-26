import Grewtgi
import Grewtgi.Examples.Mangrove.Top.Design
import Grewtgi.Examples.Mangrove.Fpu.Lanes.Design
open Grewtgi Verilog

/-!
Prints the Bluespec interface file of the processor of this example, `import "BVI"`, as
`$OUT/includes/MangroveTop.bsv`. Run it in the directory of the Lean project, after a build:

  OUT=<this example>/src lake env lean <this file>

The file comes from the interface of the netlist and from its table of the outputs that read
inputs in a cycle (`Net.pinReads`). The arguments by hand are: the names of the package and of the
module, the order of the methods in the schedule of the design, and the names of the fields of the
2 layouts.
-/

/-- The ports of one action method. -/
structure Meth where
  name : String
  arg : Nat
  ret : Nat

def meths (I : Interface) : List Meth :=
  (FinEnum.elems : List I.AMeth).map fun f =>
    ⟨methName I (.inr f), (I.asig f).arg, (I.asig f).ret⟩

/-- The enable and the argument of a method. The request is the constant 1, so no path starts there. -/
def Meth.ins (m : Meth) : List String :=
  (if m.arg = 0 then [] else [m.name ++ "_arg"]) ++ [m.name ++ "_en"]
def Meth.outs (m : Meth) : List String :=
  [m.name ++ "_rdy"] ++ if m.ret = 0 then [] else [m.name ++ "_ret"]

/-- The inputs among `ins` that the output `o` reads. -/
def readsOf (t : List PinReads) (o : String) (ins : List String) : List String :=
  ((t.filter (·.output == o)).flatMap (·.inputs)).filter ins.contains

/-- The schedule annotation of a pair, the first method earlier in the order. -/
def pair (t : List PinReads) (a b : Meth) : Except String String := do
  let back := a.outs.flatMap fun o => (readsOf t o b.ins).map (s!"{o} reads {·}")
  unless back.isEmpty do throw s!"the order {a.name}, {b.name} is against the netlist: {back}"
  let fwd := b.outs.flatMap fun o => (readsOf t o a.ins).map (s!"{o} reads {·}")
  if fwd.isEmpty then return s!"  schedule {a.name} SB {b.name};"
  return s!"  schedule {a.name} SBR {b.name};  // {", ".intercalate fwd}"

def pairs (t : List PinReads) : List Meth → Except String (List String)
  | [] => return []
  | a :: rest => return (← rest.mapM (pair t a)) ++ (← pairs t rest)

def bvi (package iface vmod : String) (structs : List String) {I : Interface} (n : Net Leaf I)
    (order : List I.AMeth) : Except String (List String) := do
  unless (FinEnum.elems : List I.VMeth).isEmpty do throw "a value method: not supported"
  let t ← n.pinReads vmod
  let ms := meths I
  let ord := order.map fun f => (⟨methName I (.inr f), (I.asig f).arg, (I.asig f).ret⟩ : Meth)
  unless ord.length = ms.length ∧ ms.all (fun m => ord.any (·.name == m.name)) do
    throw "the order does not have each method once"
  let decl (m : Meth) := s!"  method {if m.ret = 0 then "Action" else s!"ActionValue#(Bit#({m.ret}))"} \
    {m.name}({if m.arg = 0 then "" else s!"Bit#({m.arg}) x"});"
  let imp (m : Meth) := s!"  method {if m.ret = 0 then "" else m.name ++ "_ret "}{m.name}\
    ({if m.arg = 0 then "" else m.name ++ "_arg"}) enable({m.name}_en) ready({m.name}_rdy);"
  -- Bluespec refuses a ready that reads the argument of its own method (G0033), because it assumes a mux
  -- on the argument that the enable selects. These paths go into comments. The caller must then drive the
  -- argument from state. An own enable that a ready or a result reads is an error: no caller can allow it.
  for m in ms do for o in m.outs do
    if (readsOf t o [m.name ++ "_en"]).length > 0 then throw s!"{o} reads the enable of its own method"
  let own (r : PinReads) (i : String) := ms.any fun m => i == m.name ++ "_arg" && r.output == m.name ++ "_rdy"
  let all := t.flatMap fun r => (r.inputs.filter fun i => ms.any (·.ins.contains i)).map (r, ·)
  let paths := (all.filter fun x => !own x.1 x.2).map fun x => s!"  path ({x.2}, {x.1.output});"
  let undeclared := (all.filter fun x => own x.1 x.2).map fun x => s!"  //   {x.2} to {x.1.output}"
  return ["// Printed by gen/Interface.lean from the netlist. Do not edit.", s!"package {package};", ""] ++
    structs ++
    [s!"interface {iface};"] ++ ms.map decl ++ ["endinterface", "",
     s!"import \"BVI\" {vmod} =", s!"module mk{iface}({iface});",
     "  default_clock clk(CLK);", "  default_reset rst(RST_N);", "",
     "  // The request of each method is 1. The contract of the host allows this."] ++
    ms.map (fun m => s!"  port {m.name}_req = 1'b1;") ++ [""] ++ ms.map imp ++
    ["", "  // Each path of the netlist from an argument or an enable to an output."] ++ paths ++
    (if undeclared.isEmpty then [] else
      ["  // The compiler refuses these paths from an argument to the ready of its own method, so they are not",
       "  // declared. Call each of these methods from one rule, with an argument that comes from state:"] ++
      undeclared) ++
    ["", s!"  // The order of the methods in the schedule of the design: \
      {", ".intercalate (ord.map (·.name))}."] ++
    (← pairs t ord) ++ ms.map (fun m => s!"  schedule {m.name} C {m.name};") ++
    ["endmodule", "", "endpackage"]

/-- The Bluespec structure of a layout. Each field comes with the packed value that has ones in this field
only. A Bluespec structure has its first field at the top, so the fields come from the top down. It
fails when the fields do not fill the width without a gap. -/
def struct (name : String) (width : Nat) (fields : List (String × Nat × Nat)) :
    Except String (List String) := do
  let sorted := fields.mergeSort fun x y => y.2.2 ≤ x.2.2
  let mut top := width
  for (f, w, ones) in sorted do
    unless w ≤ top ∧ ones = (2 ^ w - 1) * 2 ^ (top - w) do throw s!"{name}: the field {f} is not at {top}"
    top := top - w
  unless top = 0 do throw s!"{name}: {top} bits have no field"
  return ["typedef struct {"] ++ sorted.map (fun (f, w, _) => s!"  Bit#({w}) {f};") ++
    [s!"} {name} deriving (Bits, Eq, FShow);", ""]

open Mangrove
def host (a d : Nat) : Nat := (Layout.pack
  ({ addr := BitVec.ofNat _ a, data := BitVec.ofNat _ d } : Top.HostWrite BitVec)).toNat
def raw (w a d b : Nat) : Nat := (Layout.pack
  ({ write := BitVec.ofNat _ w, addr := BitVec.ofNat _ a, data := BitVec.ofNat _ d,
     be := BitVec.ofNat _ b } : VecMem.RawReq 25 6 BitVec)).toNat

#eval show IO Unit from do
  let some out ← IO.getEnv "OUT" | throw (IO.userError "OUT is not set")
  let get {α} : Except String α → IO α := IO.ofExcept
  let s1 ← get <| struct "HostWrite" (Layout.width Top.HostWrite)
    [("addr", 32, host (2^32-1) 0), ("data", 32, host 0 (2^32-1))]
  let s2 ← get <| struct "LineRequest" (VecMem.rawW 25 6)
    [("write", 1, raw 1 0 0 0), ("addr", 25, raw 0 (2^25-1) 0 0), ("data", 512, raw 0 0 (2^512-1) 0),
     ("byteen", 64, raw 0 0 0 (2^64-1))]
  let ls ← get <| bvi "MangroveTop" "MangroveTop" "mangrove" (s1 ++ s2)
    (Top.design 2 2 (Mangrove.Fpu.design 2) 24 5 2 1 98 7 16).compile
    [.hostToProc, .procToHost, .nextStage, .ddrResponse, .ddrRequest]
  IO.FS.writeFile (System.FilePath.mk out / "includes" / "MangroveTop.bsv")
    ("\n".intercalate ls ++ "\n")
