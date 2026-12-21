// yosys techmap: $__EG4_MUL18X18 (from +/mul2dsp.v, DSP_A/B_MAXWIDTH 18; signedness per operand)
// -> EG_PHY_MULT18 in decoded form, as TD maps multipliers (oracles ../tools/sim/tests/c_mul4.v, t_mult.v):
//   both operands <= 9 bits: MODE MULT9X9C, operands on a[8:0] / b[8:0] (a[17:9], b[17:9] open), p[17:0];
//   otherwise MULT18X18C, p[35:0]. Operands are sign / zero extended explicitly to 9 / 18 bits (TD drives the
//   extension bits as well), SIGNEDAMUX / SIGNEDBMUX "1" / "0" (pins open), no registers (INPUTREGA/B,
//   OUTPUTREG DISABLE; old-tree nextpnr_eg4/eg4_dsp_regs.py (removed 12-15, git history) folds fabric registers in), SRMODE SYNC as TD's decode.
// $mul with both operands of 2..18 bits: one EG_PHY_MULT18 at the real widths (mul2dsp pads to 18 bits, which
// would hide the 9x9 case); this module sorts before mul2dsp's _80_mul, wider ones fall through to mul2dsp.
(* techmap_celltype = "$mul" *)
module _70_eg4_mul (A, B, Y);
	parameter A_SIGNED = 0;
	parameter B_SIGNED = 0;
	parameter A_WIDTH = 0;
	parameter B_WIDTH = 0;
	parameter Y_WIDTH = 0;
	input [A_WIDTH-1:0] A;
	input [B_WIDTH-1:0] B;
	output [Y_WIDTH-1:0] Y;
	generate
		if (A_WIDTH < 2 || B_WIDTH < 2 || A_WIDTH > 18 || B_WIDTH > 18) begin
			wire _TECHMAP_FAIL_ = 1;
		end else begin
			\$__EG4_MUL18X18 #(.A_SIGNED(A_SIGNED), .B_SIGNED(B_SIGNED), .A_WIDTH(A_WIDTH), .B_WIDTH(B_WIDTH),
				.Y_WIDTH(Y_WIDTH)) _TECHMAP_REPLACE_ (.A(A), .B(B), .Y(Y));
		end
	endgenerate
endmodule

module \$__EG4_MUL18X18 (A, B, Y);
	parameter A_SIGNED = 0;
	parameter B_SIGNED = 0;
	parameter A_WIDTH = 0;
	parameter B_WIDTH = 0;
	parameter Y_WIDTH = 0;
	input [A_WIDTH-1:0] A;
	input [B_WIDTH-1:0] B;
	output [Y_WIDTH-1:0] Y;
	localparam SMALL = A_WIDTH <= 9 && B_WIDTH <= 9;
	localparam N = SMALL ? 9 : 18;
	wire [N-1:0] ax, bx;
	generate
		if (A_SIGNED) assign ax = $signed(A); else assign ax = A;      // sign / zero extension to N bits
		if (B_SIGNED) assign bx = $signed(B); else assign bx = B;
	endgenerate
	wire [35:0] p;
	generate
		if (SMALL) begin
			EG_PHY_MULT18 #(.INPUTREGA("DISABLE"), .INPUTREGB("DISABLE"), .OUTPUTREG("DISABLE"), .MODE("MULT9X9C"),
				.SIGNEDAMUX(A_SIGNED ? "1" : "0"), .SIGNEDBMUX(B_SIGNED ? "1" : "0"), .SRMODE("SYNC"))
			_TECHMAP_REPLACE_ (.a({9'bzzzzzzzzz, ax}), .b({9'bzzzzzzzzz, bx}), .p(p));
		end else begin
			EG_PHY_MULT18 #(.INPUTREGA("DISABLE"), .INPUTREGB("DISABLE"), .OUTPUTREG("DISABLE"), .MODE("MULT18X18C"),
				.SIGNEDAMUX(A_SIGNED ? "1" : "0"), .SIGNEDBMUX(B_SIGNED ? "1" : "0"), .SRMODE("SYNC"))
			_TECHMAP_REPLACE_ (.a(ax), .b(bx), .p(p));
		end
	endgenerate
	assign Y = p[Y_WIDTH-1:0];
endmodule
