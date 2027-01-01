# The floorplan of the processor on the VCU108 (xcvu095).
#
# The processor is the cell of the module `mangrove`. It stays in the clock regions X0Y0 to X3Y4.
# The controller of the memory is above these regions: its pins are in the column X2, in the rows
# Y4 to Y7. The PCIe block is in X4Y0 and X4Y1, and the buffer of the clock of the processor is in
# X3Y1. The other cells have no floorplan, and they can be in these regions too.
#
# These are 20 of the 40 clock regions of the device. The device has 537,600 LUTs, and the
# processor has 67,000 LUTs at 16 warps.
create_pblock pblock_proc
resize_pblock pblock_proc -add {CLOCKREGION_X0Y0:CLOCKREGION_X3Y4}
add_cells_to_pblock pblock_proc \
    [get_cells -hierarchical -filter {REF_NAME == mangrove || ORIG_REF_NAME == mangrove}]
