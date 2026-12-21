// yosys techmap: generic gates -> EG4 nextpnr cells (LUT4, DFF). Used by synth_eg4.ys / eg4_flow.sh.
//
// DFF parameters = slice register settings (shared by the two flip-flops of a slice, except REGSET):
//   DFFMODE FF/LATCH, CLKMUX CLK/INV, CEMUX CE/INV, SRMUX SR/INV, SRMODE ASYNC/SYNC, REGSET RESET/SET
//   (REGSET = reset value = power-up (GSR) value). Slice semantics (toolchain/sim/eg4_prims.v eg4_slice_regs):
//   FF:    if (sr) q <= REGSET; else if (ce) q <= d   (async or sync sr)
//   LATCH: transparent while the muxed clock is LOW and ce; sr forces REGSET
// Unconnected CE = enabled (CEMUX 1), unconnected SR = no reset (SRMUX 0): set by eg4_bitgen.py.

module \$lut (A, Y);
  parameter WIDTH = 0;
  parameter LUT = 0;
  input [WIDTH-1:0] A;
  output Y;
  // LUT4 INIT index = {I3,I2,I1,I0}; inputs beyond WIDTH stay unconnected (the packer makes INIT independent of them)
  localparam [15:0] INIT = (WIDTH == 1) ? {8{LUT[1:0]}} : (WIDTH == 2) ? {4{LUT[3:0]}} :
                           (WIDTH == 3) ? {2{LUT[7:0]}} : LUT[15:0];
  generate
    if (WIDTH == 1) LUT4 #(.INIT(INIT)) _TECHMAP_REPLACE_ (.I0(A[0]), .F(Y));
    else if (WIDTH == 2) LUT4 #(.INIT(INIT)) _TECHMAP_REPLACE_ (.I0(A[0]), .I1(A[1]), .F(Y));
    else if (WIDTH == 3) LUT4 #(.INIT(INIT)) _TECHMAP_REPLACE_ (.I0(A[0]), .I1(A[1]), .I2(A[2]), .F(Y));
    else if (WIDTH == 4) LUT4 #(.INIT(INIT)) _TECHMAP_REPLACE_ (.I0(A[0]), .I1(A[1]), .I2(A[2]), .I3(A[3]), .F(Y));
    else wire _TECHMAP_FAIL_ = 1;
  endgenerate
endmodule

// plain / enable flip-flops (no reset): power-up value from the init attribute
(* techmap_celltype = "$_DFF_N_ $_DFF_P_" *)
module eg4_map_dff (C, D, Q);
  input C, D; output Q;
  parameter _TECHMAP_CELLTYPE_ = "";
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  DFF #(.CLKMUX(_TECHMAP_CELLTYPE_[15:8] == "N" ? "INV" : "CLK"),
        .REGSET(_TECHMAP_WIREINIT_Q_ === 1'b1 ? "SET" : "RESET")) _TECHMAP_REPLACE_ (.D(D), .CLK(C), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;
endmodule

(* techmap_celltype = "$_DFFE_NN_ $_DFFE_NP_ $_DFFE_PN_ $_DFFE_PP_" *)
module eg4_map_dffe (C, D, E, Q);
  input C, D, E; output Q;
  parameter _TECHMAP_CELLTYPE_ = "";
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  DFF #(.CLKMUX(_TECHMAP_CELLTYPE_[23:16] == "N" ? "INV" : "CLK"), .CEMUX(_TECHMAP_CELLTYPE_[15:8] == "N" ? "INV" : "CE"),
        .REGSET(_TECHMAP_WIREINIT_Q_ === 1'b1 ? "SET" : "RESET")) _TECHMAP_REPLACE_ (.D(D), .CLK(C), .CE(E), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;
endmodule

// async (DFF) / sync (SDFF) reset or set; reset has priority over the enable
(* techmap_celltype = "$_DFF_NN0_ $_DFF_NN1_ $_DFF_NP0_ $_DFF_NP1_ $_DFF_PN0_ $_DFF_PN1_ $_DFF_PP0_ $_DFF_PP1_ $_SDFF_NN0_ $_SDFF_NN1_ $_SDFF_NP0_ $_SDFF_NP1_ $_SDFF_PN0_ $_SDFF_PN1_ $_SDFF_PP0_ $_SDFF_PP1_" *)
module eg4_map_dffr (C, R, D, Q);
  input C, R, D; output Q;
  parameter _TECHMAP_CELLTYPE_ = "";
  localparam SYNC = _TECHMAP_CELLTYPE_[71:64] == "S";   // "$_SDFF_PP0_": char 8 from the end
  DFF #(.CLKMUX(_TECHMAP_CELLTYPE_[31:24] == "N" ? "INV" : "CLK"), .SRMUX(_TECHMAP_CELLTYPE_[23:16] == "N" ? "INV" : "SR"),
        .REGSET(_TECHMAP_CELLTYPE_[15:8] == "1" ? "SET" : "RESET"), .SRMODE(SYNC ? "SYNC" : "ASYNC"))
    _TECHMAP_REPLACE_ (.D(D), .CLK(C), .SR(R), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;   // power-up value = reset value (REGSET); synth_eg4.ys dfflegalize admits only init = reset value or none
endmodule

(* techmap_celltype = "$_DFFE_NN0N_ $_DFFE_NN0P_ $_DFFE_NN1N_ $_DFFE_NN1P_ $_DFFE_NP0N_ $_DFFE_NP0P_ $_DFFE_NP1N_ $_DFFE_NP1P_ $_DFFE_PN0N_ $_DFFE_PN0P_ $_DFFE_PN1N_ $_DFFE_PN1P_ $_DFFE_PP0N_ $_DFFE_PP0P_ $_DFFE_PP1N_ $_DFFE_PP1P_ $_SDFFE_NN0N_ $_SDFFE_NN0P_ $_SDFFE_NN1N_ $_SDFFE_NN1P_ $_SDFFE_NP0N_ $_SDFFE_NP0P_ $_SDFFE_NP1N_ $_SDFFE_NP1P_ $_SDFFE_PN0N_ $_SDFFE_PN0P_ $_SDFFE_PN1N_ $_SDFFE_PN1P_ $_SDFFE_PP0N_ $_SDFFE_PP0P_ $_SDFFE_PP1N_ $_SDFFE_PP1P_" *)
module eg4_map_dffre (C, R, E, D, Q);
  input C, R, E, D; output Q;
  parameter _TECHMAP_CELLTYPE_ = "";
  localparam SYNC = _TECHMAP_CELLTYPE_[87:80] == "S";   // "$_SDFFE_PP0P_": char 10 from the end
  DFF #(.CLKMUX(_TECHMAP_CELLTYPE_[39:32] == "N" ? "INV" : "CLK"), .SRMUX(_TECHMAP_CELLTYPE_[31:24] == "N" ? "INV" : "SR"),
        .REGSET(_TECHMAP_CELLTYPE_[23:16] == "1" ? "SET" : "RESET"), .CEMUX(_TECHMAP_CELLTYPE_[15:8] == "N" ? "INV" : "CE"),
        .SRMODE(SYNC ? "SYNC" : "ASYNC"))
    _TECHMAP_REPLACE_ (.D(D), .CLK(C), .SR(R), .CE(E), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;   // power-up value = reset value (REGSET); synth_eg4.ys dfflegalize admits only init = reset value or none
endmodule

// latches: the slice latch is transparent while its (muxed) clock is low -> enable-high latch uses CLKMUX INV
(* techmap_celltype = "$_DLATCH_N_ $_DLATCH_P_" *)
module eg4_map_latch (E, D, Q);
  input E, D; output Q;
  parameter _TECHMAP_CELLTYPE_ = "";
  parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
  DFF #(.DFFMODE("LATCH"), .CLKMUX(_TECHMAP_CELLTYPE_[15:8] == "P" ? "INV" : "CLK"),
        .REGSET(_TECHMAP_WIREINIT_Q_ === 1'b1 ? "SET" : "RESET")) _TECHMAP_REPLACE_ (.D(D), .CLK(E), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;
endmodule

(* techmap_celltype = "$_DLATCH_NN0_ $_DLATCH_NN1_ $_DLATCH_NP0_ $_DLATCH_NP1_ $_DLATCH_PN0_ $_DLATCH_PN1_ $_DLATCH_PP0_ $_DLATCH_PP1_" *)
module eg4_map_latchr (E, R, D, Q);
  input E, R, D; output Q;
  parameter _TECHMAP_CELLTYPE_ = "";
  DFF #(.DFFMODE("LATCH"), .CLKMUX(_TECHMAP_CELLTYPE_[31:24] == "P" ? "INV" : "CLK"),
        .SRMUX(_TECHMAP_CELLTYPE_[23:16] == "N" ? "INV" : "SR"), .REGSET(_TECHMAP_CELLTYPE_[15:8] == "1" ? "SET" : "RESET"))
    _TECHMAP_REPLACE_ (.D(D), .CLK(E), .SR(R), .Q(Q));
  wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;   // power-up value = reset value (REGSET); synth_eg4.ys dfflegalize admits only init = reset value or none
endmodule
