// blackbox declarations of the EG4 nextpnr cells (for yosys)
(* blackbox *) module LUT4 (input I0, I1, I2, I3, output F); parameter [15:0] INIT = 16'h0000; endmodule
(* blackbox *) module DFF (input D, CLK, CE, SR, output Q);
  parameter DFFMODE = "FF";    // FF / LATCH
  parameter CLKMUX = "CLK";    // CLK / INV
  parameter CEMUX = "CE";      // CE / INV  (unconnected CE: always enabled)
  parameter SRMUX = "SR";      // SR / INV  (unconnected SR: no reset)
  parameter SRMODE = "ASYNC";  // ASYNC / SYNC
  parameter REGSET = "RESET";  // reset and power-up value: RESET = 0, SET = 1
endmodule
(* blackbox *) module AL_MAP_ADDER (input a, b, c, output [1:0] o); parameter ALUTYPE = "ADD"; endmodule
