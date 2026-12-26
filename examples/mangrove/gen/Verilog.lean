import Grewtgi
import Grewtgi.Examples.Mangrove.Top.Design
import Grewtgi.Examples.Mangrove.Fpu.Lanes.Design
open Grewtgi

/-!
Prints the processor of this example as Verilog: `mangrove.v` and `mangrove_leaves.v` in the
directory `$OUT/verilog`. Run it in the directory of the Lean project, after a build:

  OUT=<this example>/src lake env lean <this file>

The sizes are: 4 lanes, 4 banks, 8 warps, an instruction memory of `2 ^ 16` words, and a delay
pipe of 98 cycles in the router of the data memory.
-/

#eval show IO Unit from do
  let some out ← IO.getEnv "OUT" | throw (IO.userError "OUT is not set")
  let r ← Net.writeVerilog
    (Mangrove.Top.design 2 2 (Mangrove.Fpu.design 2) 24 5 2 1 98 7 16).compile
    (System.FilePath.mk out / "verilog") "mangrove"
  IO.println (repr r.inHardware)
