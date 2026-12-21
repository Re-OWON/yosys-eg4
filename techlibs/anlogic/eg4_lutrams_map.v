// yosys techmap for lutrams_eg4.txt: 16 x 4 distributed RAM -> EG_PHY_LSLICE MODE RAMW (write port:
// address {d0,c0,b0,a0}, data {d1,c1,b1,a1}, write enable e0, write clock clk) + two EG_PHY_MSLICE MODE DPRAM
// (read address on a/b/c/d of both halves, data bit 2s+k = LUT k of MSLICE s, read data on f), joined by the
// dpram_* pseudo-nets the uarch clusters on (decoded form of TD's mapping, ../tools/sim/tests/t_mem.v).
module \$__EG4_DRAM16X4_ (...);
	parameter INIT = 64'h0;
	input PORT_W_CLK, PORT_W_WR_EN;
	input [3:0] PORT_W_ADDR, PORT_W_WR_DATA;
	input [3:0] PORT_R_ADDR;
	output [3:0] PORT_R_RD_DATA;
	function [15:0] lut;
		input integer j;
		integer k;
		for (k = 0; k < 16; k = k + 1) lut[k] = INIT[4 * k + j];
	endfunction
	wire [3:0] di, wa;
	wire we, wclk, mode;
	EG_PHY_LSLICE #(.MODE("RAMW")) w (
		.a({PORT_W_WR_DATA[0], PORT_W_ADDR[0]}), .b({PORT_W_WR_DATA[1], PORT_W_ADDR[1]}),
		.c({PORT_W_WR_DATA[2], PORT_W_ADDR[2]}), .d({PORT_W_WR_DATA[3], PORT_W_ADDR[3]}),
		.e({1'bz, PORT_W_WR_EN}), .clk(PORT_W_CLK),
		.dpram_di(di), .dpram_waddr(wa), .dpram_we(we), .dpram_wclk(wclk), .dpram_mode(mode));
	// keep both MSLICEs: RAMW puts slices 0 and 1 of the tile into DPRAM mode (one shared MODE setting, decoder:
	// a LUT placed in the unused half was written by the RAM), so an unused one must still occupy its slice
	(* keep *) EG_PHY_MSLICE #(.INIT_LUT0(lut(0)), .INIT_LUT1(lut(1)), .MODE("DPRAM")) r0 (
		.a({2{PORT_R_ADDR[0]}}), .b({2{PORT_R_ADDR[1]}}), .c({2{PORT_R_ADDR[2]}}), .d({2{PORT_R_ADDR[3]}}),
		.dpram_di(di[1:0]), .dpram_waddr(wa), .dpram_we(we), .dpram_wclk(wclk), .dpram_mode(mode),
		.f(PORT_R_RD_DATA[1:0]));
	(* keep *) EG_PHY_MSLICE #(.INIT_LUT0(lut(2)), .INIT_LUT1(lut(3)), .MODE("DPRAM")) r1 (
		.a({2{PORT_R_ADDR[0]}}), .b({2{PORT_R_ADDR[1]}}), .c({2{PORT_R_ADDR[2]}}), .d({2{PORT_R_ADDR[3]}}),
		.dpram_di(di[3:2]), .dpram_waddr(wa), .dpram_we(we), .dpram_wclk(wclk), .dpram_mode(mode),
		.f(PORT_R_RD_DATA[3:2]));
endmodule
