// yosys techmap: TD's EG_LOGIC_FIFO (one FIFO8K block: x1 8192, x2 4096, x4 2048, x9 1024, x18 512 deep,
// equal write / read width, no output register) -> EG_PHY_FIFO in decoded form, as TD maps it
// (oracles ../tools/sim/tests/t_fifo.v, t_fifo4.v, t_fifo9.v):
//   thresholds in bit units of the fill counter: field = level * U, U = 1 / 2 / 4 / 8 / 16 for x1 / x2 / x4 / x9 /
//   x18 (x9 and x18 count 8 / 16 per word); AEP1 = (AE+1) U, AFM1 = (AF-1) U, FM1 = (F-1) U, EP1 = (E+1) U
//   write data x1 on dia[1], x2 on dia[2] / dia[5], x4 on dia[3:0], x9 on dia, x18 on {dib, dia};
//   read data on dob[w-1:0] (x18: {dob, doa}); chip select 0 = ~full_flag & csw (write) / ~empty_flag & csr
//   (read), as TD's mapping adds (the block does not block writes when full by itself); rprst = rst.
// TD oracle t_s7fifo (pack.v + decode): mixed widths = ONE block, DATA_WIDTH_A = write, _B = read width;
//   AF / AFM1 / F / FM1 in write units, E / EP1 / AE / AEP1 in read units + (U_r - U_w) when U_r > U_w (W9/R18:
//   E 8, EP1 24, AE 10 -> 168); write data placed by the write width, read data by the read width (x18 read {dob, doa});
//   REGMODE_R OUTREG -> REGMODE_A and _B OUTREG, orea = oreb = ore. Only the TD-seen shapes are mapped (the offset
//   rule rests on one ratio): mixed W18/R9, W9/R18, W4/R1; OUTREG x9 only.
// Other configurations (mixed widths with several blocks, other pairs, REGMODE_W, ENDIAN BIG, ASYNC_RESET_RELEASE
// != SYNC, a read depth other than W * DATA_DEPTH_W / R) are not mapped (_TECHMAP_FAIL_).
module EG_LOGIC_FIFO (rst, di, do, clkw, we, clkr, re, ore, csw, csr, empty_flag, aempty_flag, full_flag, afull_flag);
	parameter DATA_WIDTH_W = 9;
	parameter DATA_WIDTH_R = DATA_WIDTH_W;
	parameter DATA_DEPTH_W = 1024;
	parameter DATA_DEPTH_R = DATA_WIDTH_W * DATA_DEPTH_W / DATA_WIDTH_R;
	parameter MODE = "FIFO8K";
	parameter REGMODE_W = "NOREG";
	parameter REGMODE_R = "NOREG";
	parameter E = 0;
	parameter AE = 6;
	parameter AF = DATA_DEPTH_W - 6;
	parameter F = DATA_DEPTH_W;
	parameter GSR = "DISABLE";
	parameter RESETMODE = "ASYNC";
	parameter ASYNC_RESET_RELEASE = "SYNC";
	parameter ENDIAN = "LITTLE";
	input rst;
	input [DATA_WIDTH_W-1:0] di;
	output [DATA_WIDTH_R-1:0] do;
	input clkw, we, clkr, re, ore;
	input [2:0] csw, csr;
	output empty_flag, aempty_flag, full_flag, afull_flag;
	localparam W = DATA_WIDTH_W;
	localparam U = (W == 18) ? 16 : (W == 9) ? 8 : W;
	localparam DEPTH = (W == 18) ? 512 : (W == 9) ? 1024 : 8192 / W;
	localparam R = DATA_WIDTH_R;
	localparam UR = (R == 18) ? 16 : (R == 9) ? 8 : R;
	localparam OFF = (UR > U) ? UR - U : 0;   // empty-side offset (W9/R18: one x9 word is not a read word yet)
	localparam OUTREG = REGMODE_R == "OUTREG";
	// TD-seen only: LITTLE, SYNC release, the read depth implied by the widths (t_s7fifo / t_fifo*)
	localparam SEEN = ENDIAN == "LITTLE" && ASYNC_RESET_RELEASE == "SYNC" &&
	                  DATA_DEPTH_R == DATA_WIDTH_W * DATA_DEPTH_W / DATA_WIDTH_R;
	localparam OK = SEEN && (R == W && (W == 1 || W == 2 || W == 4 || W == 9 || W == 18) ||
	                 W == 18 && R == 9 || W == 9 && R == 18 || W == 4 && R == 1) &&
	                DATA_DEPTH_W == DEPTH && REGMODE_W == "NOREG" && (!OUTREG || R == W && W == 9) &&
	                (OUTREG || REGMODE_R == "NOREG") && MODE == "FIFO8K" && RESETMODE == "ASYNC";
	// wider than one block at this depth: blocks of the depth's width side by side (as TD: t_fifo.v, 4 x 8K x 1)
	localparam WB = (DATA_DEPTH_W == 8192) ? 1 : (DATA_DEPTH_W == 4096) ? 2 : (DATA_DEPTH_W == 2048) ? 4 :
	                (DATA_DEPTH_W == 1024) ? 9 : (DATA_DEPTH_W == 512) ? 18 : 0;
	localparam SPLIT = SEEN && !OK && WB != 0 && DATA_WIDTH_R == W && W > WB && REGMODE_W == "NOREG" && REGMODE_R == "NOREG";
	localparam NB = SPLIT ? (W + WB - 1) / WB : 1;
	wire [8:0] dia, dib, doa, dob;
	wire [NB*WB-1:0] dw, dr;
	wire [NB-1:0] em, ae, fu, af;
	genvar k;
	generate
		if (SPLIT) begin
			assign dw = di;
			for (k = 0; k < NB; k = k + 1) begin : blk
				EG_LOGIC_FIFO #(.DATA_WIDTH_W(WB), .DATA_DEPTH_W(DATA_DEPTH_W), .E(E), .AE(AE), .AF(AF), .F(F), .GSR(GSR))
				f (.rst(rst), .di(dw[k*WB +: WB]), .do(dr[k*WB +: WB]), .clkw(clkw), .we(we), .clkr(clkr), .re(re),
				   .ore(ore), .csw(csw), .csr(csr), .empty_flag(em[k]), .aempty_flag(ae[k]), .full_flag(fu[k]),
				   .afull_flag(af[k]));
			end
			assign do = dr[W-1:0], empty_flag = em[0], aempty_flag = ae[0], full_flag = fu[0], afull_flag = af[0];
		end else if (!OK) begin
			wire _TECHMAP_FAIL_ = 1;
		end else begin
			if (W == 18) begin
				assign dia = di[8:0], dib = di[17:9];
			end else if (W == 9) begin
				assign dia = di, dib = 9'bzzzzzzzzz;
			end else if (W == 4) begin
				assign dia = {5'bzzzzz, di}, dib = 9'bzzzzzzzzz;
			end else if (W == 2) begin
				assign dia = {3'bzzz, di[1], 2'bzz, di[0], 2'bzz}, dib = 9'bzzzzzzzzz;
			end else begin
				assign dia = {7'bzzzzzzz, di[0], 1'bz}, dib = 9'bzzzzzzzzz;
			end
			if (R == 18) assign do = {dob, doa};
			else if (R == 9) assign do = dob;
			else assign do = dob[R-1:0];
			EG_PHY_FIFO #(.MODE("FIFO8K"), .DATA_WIDTH_A(W == 9 ? "SIG" : $sformatf("%0d", W)),
				.DATA_WIDTH_B(R == 9 ? "SIG" : $sformatf("%0d", R)), .GSR(GSR),
				.REGMODE_A(OUTREG ? "OUTREG" : "NOREG"), .REGMODE_B(OUTREG ? "OUTREG" : "NOREG"),
				.AE(AE * UR + OFF), .AEP1((AE + 1) * UR + OFF), .AF(AF * U), .AFM1((AF - 1) * U), .F(F * U),
				.FM1((F - 1) * U), .E(E * UR + OFF), .EP1((E + 1) * UR + OFF), .READBACK("OFF"))   // TD default, has bits
			_TECHMAP_REPLACE_ (
				.rst(rst), .rprst(rst), .clkw(clkw), .we(we), .csw({2'bzz, ~full_flag & (&csw)}),
				.clkr(clkr), .re(re), .csr({2'bzz, ~empty_flag & (&csr)}), .orea(OUTREG ? ore : 1'b0), .oreb(OUTREG ? ore : 1'b0),
				.dia(dia), .dib(dib), .doa(doa), .dob(dob),
				.empty_flag(empty_flag), .aempty_flag(aempty_flag), .full_flag(full_flag), .afull_flag(afull_flag));
		end
	endgenerate
endmodule
