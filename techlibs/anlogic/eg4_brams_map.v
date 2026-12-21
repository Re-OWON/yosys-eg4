// yosys techmap for brams_eg4.txt -> EG_PHY_BRAM / EG_PHY_BRAM32K in decoded form: parameters = the
// decoded settings of TD's own mappings (deep image emb_x32y45_2 for PDPW8K; ../tools/sim/tests/t_binit.v /
// t_bram2.v for DP8K x1/x2/x4/x9 and DP16K x8/x16): forced controls are mux settings ("1"/"0") with the pin
// left open, constant clock / write enables likewise; pin use as TD's: data x1 on di[1], x2 on di[2]/di[5],
// x4 on di[3:0], x9 on di[8:0]; read data on do[w-1:0]; word address on addr[12:3] (x9), [12:2] (x4),
// [12:1] (x2), [12:0] (x1); 32K: addr[10:0] = 16-bit word, byte = byte select of an 8-bit port.
// Initial contents (INIT_xx / INITP_xx): see brams_eg4.txt.

// INIT (1024 words of 9 bits) -> INIT_xx (bytes) / INITP_xx (9th bits); same as yosys' anlogic brams_map.v
`define EG4_INIT9 \
	function [255:0] init_slice; \
		input integer idx; \
		integer i; \
		for (i = 0; i < 32; i = i + 1) init_slice[i*8+:8] = INIT[(idx * 32 + i) * 9 +: 8]; \
	endfunction \
	function [255:0] initp_slice; \
		input integer idx; \
		integer i; \
		for (i = 0; i < 256; i = i + 1) initp_slice[i] = INIT[(idx * 256 + i) * 9 + 8]; \
	endfunction

`define EG4_INIT9_PARAMS \
	.INIT_00(init_slice('h00)), .INIT_01(init_slice('h01)), .INIT_02(init_slice('h02)), .INIT_03(init_slice('h03)), \
	.INIT_04(init_slice('h04)), .INIT_05(init_slice('h05)), .INIT_06(init_slice('h06)), .INIT_07(init_slice('h07)), \
	.INIT_08(init_slice('h08)), .INIT_09(init_slice('h09)), .INIT_0A(init_slice('h0a)), .INIT_0B(init_slice('h0b)), \
	.INIT_0C(init_slice('h0c)), .INIT_0D(init_slice('h0d)), .INIT_0E(init_slice('h0e)), .INIT_0F(init_slice('h0f)), \
	.INIT_10(init_slice('h10)), .INIT_11(init_slice('h11)), .INIT_12(init_slice('h12)), .INIT_13(init_slice('h13)), \
	.INIT_14(init_slice('h14)), .INIT_15(init_slice('h15)), .INIT_16(init_slice('h16)), .INIT_17(init_slice('h17)), \
	.INIT_18(init_slice('h18)), .INIT_19(init_slice('h19)), .INIT_1A(init_slice('h1a)), .INIT_1B(init_slice('h1b)), \
	.INIT_1C(init_slice('h1c)), .INIT_1D(init_slice('h1d)), .INIT_1E(init_slice('h1e)), .INIT_1F(init_slice('h1f)), \
	.INITP_00(initp_slice('h00)), .INITP_01(initp_slice('h01)), .INITP_02(initp_slice('h02)), .INITP_03(initp_slice('h03))

// $__EG4_PDP18_ -> PDPW8K: write data {dib[8:0], dia[8:0]}, read data {dob, doa}, addresses on [12:4],
// write enable on cea (WEAMUX 1), chip selects / ocea / oceb / ceb forced by their muxes.
// ROM (constant write clock = dead write port; a GND clka takes the global clock network, DRC R11): as TD's
// tied-off PDPW (../tools/sim/tests/t_rom.v p18) clka stays open (tile clk node undriven) and CEAMUX "0" forces cea.
// Hybrid of TD forms: tied-off p18 also sets CSA2/OCEA/OCEB 0, inferred r18 keeps CSA2 1; with CEAMUX 0 and no
// clka edge the port A chip selects are irrelevant, so CSA* stay "1".
// Dead-port test sees only clocks constant at techmap time (synth_eg4.ys: no opt_expr between memory_libmap and
// techmap); a clock folded later still reaches clk* as GND -> DRC R11 is the backstop.
module \$__EG4_PDP18_ (...);
	parameter INIT = 0;
	parameter OPTION_INIT = "NONE";
	parameter PORT_W_WIDTH = 18;
	parameter PORT_R_WIDTH = 18;
	input PORT_W_CLK, PORT_W_CLK_EN, PORT_W_WR_EN;
	input [8:0] PORT_W_ADDR;
	input [17:0] PORT_W_WR_DATA;
	input PORT_R_CLK;
	input [8:0] PORT_R_ADDR;
	output [17:0] PORT_R_RD_DATA;
	parameter _TECHMAP_CONSTMSK_PORT_W_CLK_ = 0;
	localparam ROM = _TECHMAP_CONSTMSK_PORT_W_CLK_ != 0;
	`EG4_INIT9
	EG_PHY_BRAM #(.CEAMUX(ROM ? "0" : "SIG"), .CEBMUX("1"), .CSA0("1"), .CSA1("1"), .CSA2("1"), .CSB0("1"), .CSB1("1"), .CSB2("1"),
		.DATA_WIDTH_A("18"), .DATA_WIDTH_B("18"), .MODE("PDPW8K"), .OCEAMUX("1"), .OCEBMUX("1"), .READBACK("OFF"), .RESETMODE("SYNC"),
		.RSTAMUX("0"), .RSTBMUX("0"), .WEAMUX("1"), .WEBMUX("0"), `EG4_INIT9_PARAMS)
	_TECHMAP_REPLACE_ (
		.clka(ROM ? 1'bz : PORT_W_CLK), .cea(ROM ? 1'bz : PORT_W_CLK_EN & PORT_W_WR_EN), .addra({PORT_W_ADDR, 4'bzzzz}),
		.dia(PORT_W_WR_DATA[8:0]), .dib(PORT_W_WR_DATA[17:9]),
		.clkb(PORT_R_CLK), .addrb({PORT_R_ADDR, 4'bzzzz}),
		.doa(PORT_R_RD_DATA[8:0]), .dob(PORT_R_RD_DATA[17:9]));
endmodule

// one port of the 9K RAM in DP8K mode: width-dependent address / data pins
module \$__EG4_DP8K_PORT (ADDR, WD, RD, addr, di, do);
	parameter W = 9;
	input [12:0] ADDR;
	input [W-1:0] WD;
	output [W-1:0] RD;
	output [12:0] addr;
	output [8:0] di;
	input [8:0] do;
	generate
		if (W == 9) begin
			assign addr = {ADDR[12:3], 3'bzzz}, di = WD, RD = do;
		end else if (W == 4) begin
			assign addr = {ADDR[12:2], 2'bzz}, di = {5'bzzzzz, WD}, RD = do[3:0];
		end else if (W == 2) begin
			assign addr = {ADDR[12:1], 1'bz}, di = {3'bzzz, WD[1], 2'bzz, WD[0], 2'bzz}, RD = do[1:0];
		end else begin
			assign addr = ADDR, di = {7'bzzzzzzz, WD[0], 1'bz}, RD = do[0];
		end
	endgenerate
endmodule

// $__EG4_TDP9K_ -> DP8K: port enable on ce (CExMUX 1 when constant 1), write enable on we (WExMUX 1 / 0 when
// constant), chip selects forced to 1, output registers off (OCExMUX 0, RSTxMUX 0), as TD's decode
module \$__EG4_TDP9K_ (...);
	parameter INIT = 0;
	parameter PORT_A_WIDTH = 9;
	parameter PORT_B_WIDTH = 9;
	input PORT_A_CLK, PORT_A_CLK_EN, PORT_A_WR_EN;
	input [12:0] PORT_A_ADDR;
	input [PORT_A_WIDTH-1:0] PORT_A_WR_DATA;
	output [PORT_A_WIDTH-1:0] PORT_A_RD_DATA;
	input PORT_B_CLK, PORT_B_CLK_EN, PORT_B_WR_EN;
	input [12:0] PORT_B_ADDR;
	input [PORT_B_WIDTH-1:0] PORT_B_WR_DATA;
	output [PORT_B_WIDTH-1:0] PORT_B_RD_DATA;
	parameter _TECHMAP_CONSTMSK_PORT_A_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_A_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_B_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_B_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_A_WR_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_A_WR_EN_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_B_WR_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_B_WR_EN_ = 0;
	// a constant clock = dead port (TD ../tools/sim/tests/t_rom.v r9, SP8K): clock open, CE and WE forced "0" (TD SP8K dead port WEBMUX 0)
	parameter _TECHMAP_CONSTMSK_PORT_A_CLK_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_B_CLK_ = 0;
	localparam DEADA = _TECHMAP_CONSTMSK_PORT_A_CLK_ != 0;
	localparam DEADB = _TECHMAP_CONSTMSK_PORT_B_CLK_ != 0;
	localparam CEA = DEADA ? "0" : _TECHMAP_CONSTMSK_PORT_A_CLK_EN_ ? (_TECHMAP_CONSTVAL_PORT_A_CLK_EN_ ? "1" : "0") : "SIG";
	localparam CEB = DEADB ? "0" : _TECHMAP_CONSTMSK_PORT_B_CLK_EN_ ? (_TECHMAP_CONSTVAL_PORT_B_CLK_EN_ ? "1" : "0") : "SIG";
	localparam WEA = DEADA ? "0" : _TECHMAP_CONSTMSK_PORT_A_WR_EN_ ? (_TECHMAP_CONSTVAL_PORT_A_WR_EN_ ? "1" : "0") : "SIG";
	localparam WEB = DEADB ? "0" : _TECHMAP_CONSTMSK_PORT_B_WR_EN_ ? (_TECHMAP_CONSTVAL_PORT_B_WR_EN_ ? "1" : "0") : "SIG";
	`EG4_INIT9
	wire [12:0] aa, ab;
	wire [8:0] da, db, qa, qb;
	\$__EG4_DP8K_PORT #(.W(PORT_A_WIDTH)) pa (.ADDR(PORT_A_ADDR), .WD(PORT_A_WR_DATA), .RD(PORT_A_RD_DATA),
		.addr(aa), .di(da), .do(qa));
	\$__EG4_DP8K_PORT #(.W(PORT_B_WIDTH)) pb (.ADDR(PORT_B_ADDR), .WD(PORT_B_WR_DATA), .RD(PORT_B_RD_DATA),
		.addr(ab), .di(db), .do(qb));
	generate
		if (PORT_A_WIDTH == 9 && PORT_B_WIDTH == 9) begin
			EG_PHY_BRAM #(.CEAMUX(CEA), .CEBMUX(CEB), .WEAMUX(WEA), .WEBMUX(WEB),
				.CSA0("1"), .CSA1("1"), .CSA2("1"), .CSB0("1"), .CSB1("1"), .CSB2("1"),
				.MODE("DP8K"), .OCEAMUX("0"), .OCEBMUX("0"), .READBACK("OFF"), .RESETMODE("SYNC"), .RSTAMUX("0"),
				.RSTBMUX("0"), `EG4_INIT9_PARAMS)
			_TECHMAP_REPLACE_ (
				.clka(DEADA ? 1'bz : PORT_A_CLK), .cea(CEA == "SIG" ? PORT_A_CLK_EN : 1'bz), .wea(WEA == "SIG" ? PORT_A_WR_EN : 1'bz),
				.addra(aa), .dia(da), .doa(qa),
				.clkb(DEADB ? 1'bz : PORT_B_CLK), .ceb(CEB == "SIG" ? PORT_B_CLK_EN : 1'bz), .web(WEB == "SIG" ? PORT_B_WR_EN : 1'bz),
				.addrb(ab), .dib(db), .dob(qb));
		end else begin
			EG_PHY_BRAM #(.CEAMUX(CEA), .CEBMUX(CEB), .WEAMUX(WEA), .WEBMUX(WEB),
				.DATA_WIDTH_A($sformatf("%0d", PORT_A_WIDTH)), .DATA_WIDTH_B($sformatf("%0d", PORT_B_WIDTH)),
				.CSA0("1"), .CSA1("1"), .CSA2("1"), .CSB0("1"), .CSB1("1"), .CSB2("1"),
				.MODE("DP8K"), .OCEAMUX("0"), .OCEBMUX("0"), .READBACK("OFF"), .RESETMODE("SYNC"), .RSTAMUX("0"),
				.RSTBMUX("0"), `EG4_INIT9_PARAMS)
			_TECHMAP_REPLACE_ (
				.clka(DEADA ? 1'bz : PORT_A_CLK), .cea(CEA == "SIG" ? PORT_A_CLK_EN : 1'bz), .wea(WEA == "SIG" ? PORT_A_WR_EN : 1'bz),
				.addra(aa), .dia(da), .doa(qa),
				.clkb(DEADB ? 1'bz : PORT_B_CLK), .ceb(CEB == "SIG" ? PORT_B_CLK_EN : 1'bz), .web(WEB == "SIG" ? PORT_B_WR_EN : 1'bz),
				.addrb(ab), .dib(db), .dob(qb));
		end
	endgenerate
endmodule

// $__EG4_BRAM32K_ -> DP16K: port enable on cs (CSxMUX 1 when constant 1), write enable on we, 8-bit port:
// byte select = ADDR[0]; byte write enables unused; output registers off
module \$__EG4_BRAM32K_ (...);
	parameter INIT = 0;
	parameter PORT_A_WIDTH = 16;
	parameter PORT_B_WIDTH = 16;
	input PORT_A_CLK, PORT_A_CLK_EN, PORT_A_WR_EN;
	input [11:0] PORT_A_ADDR;
	input [PORT_A_WIDTH-1:0] PORT_A_WR_DATA;
	output [PORT_A_WIDTH-1:0] PORT_A_RD_DATA;
	input PORT_B_CLK, PORT_B_CLK_EN, PORT_B_WR_EN;
	input [11:0] PORT_B_ADDR;
	input [PORT_B_WIDTH-1:0] PORT_B_WR_DATA;
	output [PORT_B_WIDTH-1:0] PORT_B_RD_DATA;
	parameter _TECHMAP_CONSTMSK_PORT_A_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_A_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_B_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_B_CLK_EN_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_A_WR_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_A_WR_EN_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_B_WR_EN_ = 0;
	parameter _TECHMAP_CONSTVAL_PORT_B_WR_EN_ = 0;
	// a constant clock = dead port (TD ../tools/sim/tests/t_rom.v q16, DP16K): clock open, CS and WE forced "0"
	parameter _TECHMAP_CONSTMSK_PORT_A_CLK_ = 0;
	parameter _TECHMAP_CONSTMSK_PORT_B_CLK_ = 0;
	localparam DEADA = _TECHMAP_CONSTMSK_PORT_A_CLK_ != 0;
	localparam DEADB = _TECHMAP_CONSTMSK_PORT_B_CLK_ != 0;
	localparam CSA = DEADA ? "0" : _TECHMAP_CONSTMSK_PORT_A_CLK_EN_ ? (_TECHMAP_CONSTVAL_PORT_A_CLK_EN_ ? "1" : "0") : "SIG";
	localparam CSB = DEADB ? "0" : _TECHMAP_CONSTMSK_PORT_B_CLK_EN_ ? (_TECHMAP_CONSTVAL_PORT_B_CLK_EN_ ? "1" : "0") : "SIG";
	localparam WEA = DEADA ? "0" : _TECHMAP_CONSTMSK_PORT_A_WR_EN_ ? (_TECHMAP_CONSTVAL_PORT_A_WR_EN_ ? "1" : "0") : "SIG";
	localparam WEB = DEADB ? "0" : _TECHMAP_CONSTMSK_PORT_B_WR_EN_ ? (_TECHMAP_CONSTVAL_PORT_B_WR_EN_ ? "1" : "0") : "SIG";
	function [255:0] init_slice;
		input integer idx;
		init_slice = INIT[idx * 256 +: 256];
	endfunction
	wire [15:0] qa, qb, da, db;
	wire ba, bb;
	generate
		if (PORT_A_WIDTH == 8) begin
			assign PORT_A_RD_DATA = qa[7:0], da = {8'bzzzzzzzz, PORT_A_WR_DATA}, ba = PORT_A_ADDR[0];
		end else begin
			assign PORT_A_RD_DATA = qa, da = PORT_A_WR_DATA, ba = 1'bz;
		end
		if (PORT_B_WIDTH == 8) begin
			assign PORT_B_RD_DATA = qb[7:0], db = {8'bzzzzzzzz, PORT_B_WR_DATA}, bb = PORT_B_ADDR[0];
		end else begin
			assign PORT_B_RD_DATA = qb, db = PORT_B_WR_DATA, bb = 1'bz;
		end
	endgenerate
	EG_PHY_BRAM32K #(.CSAMUX(CSA), .CSBMUX(CSB), .WEAMUX(WEA), .WEBMUX(WEB),
		.DATA_WIDTH_A(PORT_A_WIDTH == 8 ? "8" : "16"), .DATA_WIDTH_B(PORT_B_WIDTH == 8 ? "8" : "16"),
		.OCEAMUX("0"), .OCEBMUX("0"), .READBACK("OFF"), .RSTAMUX("0"), .RSTBMUX("0"), .SRMODE("SYNC"),
		.INIT_00(init_slice('h00)), .INIT_01(init_slice('h01)), .INIT_02(init_slice('h02)), .INIT_03(init_slice('h03)),
		.INIT_04(init_slice('h04)), .INIT_05(init_slice('h05)), .INIT_06(init_slice('h06)), .INIT_07(init_slice('h07)),
		.INIT_08(init_slice('h08)), .INIT_09(init_slice('h09)), .INIT_0A(init_slice('h0a)), .INIT_0B(init_slice('h0b)),
		.INIT_0C(init_slice('h0c)), .INIT_0D(init_slice('h0d)), .INIT_0E(init_slice('h0e)), .INIT_0F(init_slice('h0f)),
		.INIT_10(init_slice('h10)), .INIT_11(init_slice('h11)), .INIT_12(init_slice('h12)), .INIT_13(init_slice('h13)),
		.INIT_14(init_slice('h14)), .INIT_15(init_slice('h15)), .INIT_16(init_slice('h16)), .INIT_17(init_slice('h17)),
		.INIT_18(init_slice('h18)), .INIT_19(init_slice('h19)), .INIT_1A(init_slice('h1a)), .INIT_1B(init_slice('h1b)),
		.INIT_1C(init_slice('h1c)), .INIT_1D(init_slice('h1d)), .INIT_1E(init_slice('h1e)), .INIT_1F(init_slice('h1f)),
		.INIT_20(init_slice('h20)), .INIT_21(init_slice('h21)), .INIT_22(init_slice('h22)), .INIT_23(init_slice('h23)),
		.INIT_24(init_slice('h24)), .INIT_25(init_slice('h25)), .INIT_26(init_slice('h26)), .INIT_27(init_slice('h27)),
		.INIT_28(init_slice('h28)), .INIT_29(init_slice('h29)), .INIT_2A(init_slice('h2a)), .INIT_2B(init_slice('h2b)),
		.INIT_2C(init_slice('h2c)), .INIT_2D(init_slice('h2d)), .INIT_2E(init_slice('h2e)), .INIT_2F(init_slice('h2f)),
		.INIT_30(init_slice('h30)), .INIT_31(init_slice('h31)), .INIT_32(init_slice('h32)), .INIT_33(init_slice('h33)),
		.INIT_34(init_slice('h34)), .INIT_35(init_slice('h35)), .INIT_36(init_slice('h36)), .INIT_37(init_slice('h37)),
		.INIT_38(init_slice('h38)), .INIT_39(init_slice('h39)), .INIT_3A(init_slice('h3a)), .INIT_3B(init_slice('h3b)),
		.INIT_3C(init_slice('h3c)), .INIT_3D(init_slice('h3d)), .INIT_3E(init_slice('h3e)), .INIT_3F(init_slice('h3f)),
		.INIT_40(init_slice('h40)), .INIT_41(init_slice('h41)), .INIT_42(init_slice('h42)), .INIT_43(init_slice('h43)),
		.INIT_44(init_slice('h44)), .INIT_45(init_slice('h45)), .INIT_46(init_slice('h46)), .INIT_47(init_slice('h47)),
		.INIT_48(init_slice('h48)), .INIT_49(init_slice('h49)), .INIT_4A(init_slice('h4a)), .INIT_4B(init_slice('h4b)),
		.INIT_4C(init_slice('h4c)), .INIT_4D(init_slice('h4d)), .INIT_4E(init_slice('h4e)), .INIT_4F(init_slice('h4f)),
		.INIT_50(init_slice('h50)), .INIT_51(init_slice('h51)), .INIT_52(init_slice('h52)), .INIT_53(init_slice('h53)),
		.INIT_54(init_slice('h54)), .INIT_55(init_slice('h55)), .INIT_56(init_slice('h56)), .INIT_57(init_slice('h57)),
		.INIT_58(init_slice('h58)), .INIT_59(init_slice('h59)), .INIT_5A(init_slice('h5a)), .INIT_5B(init_slice('h5b)),
		.INIT_5C(init_slice('h5c)), .INIT_5D(init_slice('h5d)), .INIT_5E(init_slice('h5e)), .INIT_5F(init_slice('h5f)),
		.INIT_60(init_slice('h60)), .INIT_61(init_slice('h61)), .INIT_62(init_slice('h62)), .INIT_63(init_slice('h63)),
		.INIT_64(init_slice('h64)), .INIT_65(init_slice('h65)), .INIT_66(init_slice('h66)), .INIT_67(init_slice('h67)),
		.INIT_68(init_slice('h68)), .INIT_69(init_slice('h69)), .INIT_6A(init_slice('h6a)), .INIT_6B(init_slice('h6b)),
		.INIT_6C(init_slice('h6c)), .INIT_6D(init_slice('h6d)), .INIT_6E(init_slice('h6e)), .INIT_6F(init_slice('h6f)),
		.INIT_70(init_slice('h70)), .INIT_71(init_slice('h71)), .INIT_72(init_slice('h72)), .INIT_73(init_slice('h73)),
		.INIT_74(init_slice('h74)), .INIT_75(init_slice('h75)), .INIT_76(init_slice('h76)), .INIT_77(init_slice('h77)),
		.INIT_78(init_slice('h78)), .INIT_79(init_slice('h79)), .INIT_7A(init_slice('h7a)), .INIT_7B(init_slice('h7b)),
		.INIT_7C(init_slice('h7c)), .INIT_7D(init_slice('h7d)), .INIT_7E(init_slice('h7e)), .INIT_7F(init_slice('h7f)))
	_TECHMAP_REPLACE_ (
		.clka(DEADA ? 1'bz : PORT_A_CLK), .csa(CSA == "SIG" ? PORT_A_CLK_EN : 1'bz), .wea(WEA == "SIG" ? PORT_A_WR_EN : 1'bz),
		.addra(PORT_A_ADDR[11:1]), .bytea(ba), .dia(da), .doa(qa),
		// 16-bit port: byte write enable driven 0 as TD does (no mux setting; an open pin reads 1 on the chip)
		.bytewea(PORT_A_WIDTH == 8 ? 1'bz : 1'b0), .byteweb(PORT_B_WIDTH == 8 ? 1'bz : 1'b0),
		.clkb(DEADB ? 1'bz : PORT_B_CLK), .csb(CSB == "SIG" ? PORT_B_CLK_EN : 1'bz), .web(WEB == "SIG" ? PORT_B_WR_EN : 1'bz),
		.addrb(PORT_B_ADDR[11:1]), .byteb(bb), .dib(db), .dob(qb));
endmodule
