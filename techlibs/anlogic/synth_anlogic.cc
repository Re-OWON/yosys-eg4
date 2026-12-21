/*
 *  yosys -- Yosys Open SYnthesis Suite
 *
 *  Copyright (C) 2018  Miodrag Milanovic <micko@yosyshq.com>
 *  Copyright (C) 2018  Claire Xenia Wolf <claire@yosyshq.com>
 *
 *  Permission to use, copy, modify, and/or distribute this software for any
 *  purpose with or without fee is hereby granted, provided that the above
 *  copyright notice and this permission notice appear in all copies.
 *
 *  THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 *  WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 *  MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 *  ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 *  WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
 *  ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
 *  OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 *
 */

#include "kernel/register.h"
#include "kernel/celltypes.h"
#include "kernel/rtlil.h"
#include "kernel/log.h"

USING_YOSYS_NAMESPACE
PRIVATE_NAMESPACE_BEGIN

struct SynthAnlogicPass : public ScriptPass
{
	SynthAnlogicPass() : ScriptPass("synth_anlogic", "synthesis for Anlogic FPGAs") { }

	void on_register() override
	{
		target_register.emplace("anlogic", Target{
			"Anlogic",
			{
				{"", { // default
					"",
					{"+/anlogic/cells_sim.v", "+/anlogic/eagle_bb.v"}
				}}
			}
		});
	}

	void help() override
	{
		//   |---v---|---v---|---v---|---v---|---v---|---v---|---v---|---v---|---v---|---v---|
		log("\n");
		log("    synth_anlogic [options]\n");
		log("\n");
		log("This command runs synthesis for Anlogic FPGAs.\n");
		log("\n");
		log("    -top <module>\n");
		log("        use the specified module as top module\n");
		log("\n");
		log("    -edif <file>\n");
		log("        write the design to the specified EDIF file. writing of an output file\n");
		log("        is omitted if this parameter is not specified.\n");
		log("\n");
		log("    -json <file>\n");
		log("        write the design to the specified JSON file. writing of an output file\n");
		log("        is omitted if this parameter is not specified.\n");
		log("\n");
		log("    -run <from_label>:<to_label>\n");
		log("        only run the commands between the labels (see below). an empty\n");
		log("        from label is synonymous to 'begin', and empty to label is\n");
		log("        synonymous to the end of the command list.\n");
		log("\n");
		log("    -noflatten\n");
		log("        do not flatten design before synthesis\n");
		log("\n");
		log("    -nolutram\n");
		log("        do not use EG_LOGIC_DRAM16X4 cells in output netlist\n");
		log("\n");
		log("    -nobram\n");
		log("        do not use EG_PHY_BRAM or EG_PHY_BRAM32K cells in output netlist\n");
		log("\n");
		log("    -eg4\n");
		log("        map for the nextpnr-himbaechel EG4 flow (EG4S20) instead of the TD flow:\n");
		log("        output cells LUT4 / DFF / AL_MAP_ADDER (+/anlogic/eg4_cells_sim.v), $lut\n");
		log("        cells with 5 or 6 inputs, EG_PHY_BRAM / BRAM32K / FIFO / MULT18 and\n");
		log("        16 x 4 distributed RAM as EG_PHY_LSLICE RAMW + EG_PHY_MSLICE DPRAM\n");
		log("        (+/anlogic/eg4_cells_bb.v). The options below apply\n");
		log("        to -eg4 only; -noflatten, -edif and -json with -eg4: see the script.\n");
		log("\n");
		log("    -lut <spec>\n");
		log("        LUT sizes passed to abc / abc9 -lut (default 4:6)\n");
		log("\n");
		log("    -abc\n");
		log("        map LUTs with abc instead of abc9\n");
		log("\n");
		log("    -abc9script <name>\n");
		log("        use yosys' abc9.script.<name> (scratchpad) for abc9\n");
		log("\n");
		log("    -abcexe <file>\n");
		log("        abc binary passed as -exe to abc / abc9\n");
		log("\n");
		log("    -nocmp2lut\n");
		log("        do not map comparisons with constants to LUTs (synth -lut 4)\n");
		log("\n");
		log("\n");
		log("The following commands are executed by this synthesis command:\n");
		help_script();
		log("\n");
		log("With -eg4 the following commands are executed instead:\n");
		help_eg4 = true;
		help_script();
		help_eg4 = false;
		log("\n");
	}

	string top_opt, edif_file, json_file;
	bool flatten, retime, nolutram, nobram;
	bool eg4, eg4_abc, eg4_cmp2lut, help_eg4 = false;
	string eg4_lut, eg4_abc9script, eg4_abcexe;

	void clear_flags() override
	{
		top_opt = "-auto-top";
		edif_file = "";
		json_file = "";
		flatten = true;
		nolutram = false;
		nobram = false;
		eg4 = false;
		eg4_abc = false;
		eg4_cmp2lut = true;
		eg4_lut = "4:6";
		eg4_abc9script = "";
		eg4_abcexe = "";
	}

	void execute(std::vector<std::string> args, RTLIL::Design *design) override
	{
		string run_from, run_to;
		clear_flags();

		size_t argidx;
		for (argidx = 1; argidx < args.size(); argidx++)
		{
			if (args[argidx] == "-top" && argidx+1 < args.size()) {
				top_opt = "-top " + args[++argidx];
				continue;
			}
			if (args[argidx] == "-edif" && argidx+1 < args.size()) {
				edif_file = args[++argidx];
				continue;
			}
			if (args[argidx] == "-json" && argidx+1 < args.size()) {
				json_file = args[++argidx];
				continue;
			}
			if (args[argidx] == "-run" && argidx+1 < args.size()) {
				size_t pos = args[argidx+1].find(':');
				if (pos == std::string::npos)
					break;
				run_from = args[++argidx].substr(0, pos);
				run_to = args[argidx].substr(pos+1);
				continue;
			}
			if (args[argidx] == "-noflatten") {
				flatten = false;
				continue;
			}
			if (args[argidx] == "-nolutram") {
				nolutram = true;
				continue;
			}
			if (args[argidx] == "-nobram") {
				nobram = true;
				continue;
			}
			if (args[argidx] == "-eg4") {
				eg4 = true;
				continue;
			}
			if (args[argidx] == "-lut" && argidx+1 < args.size()) {
				eg4_lut = args[++argidx];
				continue;
			}
			if (args[argidx] == "-abc") {
				eg4_abc = true;
				continue;
			}
			if (args[argidx] == "-abc9script" && argidx+1 < args.size()) {
				eg4_abc9script = args[++argidx];
				continue;
			}
			if (args[argidx] == "-abcexe" && argidx+1 < args.size()) {
				eg4_abcexe = args[++argidx];
				continue;
			}
			if (args[argidx] == "-nocmp2lut") {
				eg4_cmp2lut = false;
				continue;
			}
			break;
		}
		extra_args(args, argidx, design);

		if (!design->full_selection())
			log_cmd_error("This command only operates on fully selected designs!\n");
		if (!eg4 && (eg4_abc || !eg4_cmp2lut || eg4_lut != "4:6" || !eg4_abc9script.empty() || !eg4_abcexe.empty()))
			log_cmd_error("-lut, -abc, -abc9script, -abcexe and -nocmp2lut need -eg4.\n");
		if (eg4 && !flatten)
			log_cmd_error("-eg4 always flattens (-noflatten not supported).\n");
		if (eg4 && eg4_abc && !eg4_abc9script.empty())
			log_cmd_error("-abc9script needs abc9 (not -abc).\n");
		if (eg4 && top_opt == "-auto-top")
			log_cmd_error("-eg4 needs -top <module>.\n");

		log_header(design, "Executing SYNTH_ANLOGIC pass.\n");
		log_push();

		run_script(design, run_from, run_to);

		log_pop();
	}

	// -eg4: the nextpnr-himbaechel EG4 flow. Command for command the flow script of the Re-OWON project
	// (synth_eg4.ys + the edits of its build script + the netlist steps after it), so a design maps to the same
	// netlist as with that script.
	void script_eg4()
	{
		string top = help_mode ? "<top>" : top_opt.substr(5);
		if (check_label("begin"))
		{
			// the cell libraries are read only if the design does not hold them yet (a flow that reads them
			// before the RTL keeps its module order)
			if (help_mode || design_lacks("\\EG_LOGIC_BUF"))
				run("read_verilog -lib +/anlogic/eg4_cells_bb.v", "(unless already loaded)");
			if (help_mode || design_lacks("\\LUT4"))
				run("read_verilog -lib +/anlogic/eg4_cells_sim.v", "(unless already loaded)");
			run(stringf("hierarchy -check -top %s", top));
			run(stringf("synth -flatten -top %s -run begin:coarse", top));
			run("tribuf");
		}

		if (check_label("map_dsp"))
		{
			run("proc");
			run("flatten");
			run("opt_expr");
			run("opt_clean");
			run("wreduce");
			run("opt_clean");
			run("techmap -map +/anlogic/eg4_dsp_map.v -map +/mul2dsp.v -D DSP_A_MAXWIDTH=18 -D DSP_B_MAXWIDTH=18 "
			    "-D DSP_A_MINWIDTH=2 -D DSP_B_MINWIDTH=2 -D DSP_NAME=$__EG4_MUL18X18 t:$mul");
		}

		if (check_label("coarse"))
		{
			run(stringf("synth -flatten -top %s -run coarse:fine%s", top, help_mode ? " [-lut 4]" : (eg4_cmp2lut ? " -lut 4" : "")),
			    "(-lut 4 unless -nocmp2lut)");
		}

		if (check_label("map_ram"))
		{
			std::string args = "";
			if (help_mode)
				args += " [-no-auto-block] [-no-auto-distributed]";
			else {
				if (nobram)
					args += " -no-auto-block";
				if (nolutram)
					args += " -no-auto-distributed";
			}
			run("memory_libmap -lib +/anlogic/eg4_brams.txt -lib +/anlogic/eg4_lutrams.txt" + args, "(-no-auto-block if -nobram, -no-auto-distributed if -nolutram)");
			run("techmap -map +/anlogic/eg4_brams_map.v -map +/anlogic/eg4_lutrams_map.v");
			run("techmap -map +/anlogic/eg4_fifo_map.v");
			run("memory_map");
			run("opt -full");
		}

		if (check_label("map_gates"))
		{
			run("techmap -map +/techmap.v -map +/anlogic/arith_map.v");
			run("opt -fast");
		}

		if (check_label("map_ffs"))
		{
			// the slice REGSET bit is both the set/reset value and the power-up value: a flip-flop with set/reset
			// keeps an init value only if it equals the set/reset value
			run("dfflegalize -cell $_DFF_?_ 01 -cell $_DFFE_??_ 01 -cell $_DFF_??0_ 0 -cell $_DFF_??1_ 1 -cell $_DFFE_??0?_ 0 "
			    "-cell $_DFFE_??1?_ 1 -cell $_SDFF_??0_ 0 -cell $_SDFF_??1_ 1 -cell $_SDFFE_??0?_ 0 -cell $_SDFFE_??1?_ 1 "
			    "-cell $_DLATCH_?_ 01 -cell $_DLATCH_??0_ 0 -cell $_DLATCH_??1_ 1");
			// flip-flops mapped before abc: abc then maps the logic in one run instead of once per clock domain
			run("techmap -map +/anlogic/eg4_cells_map.v t:$_DFF_* t:$_DFFE_* t:$_SDFF_* t:$_SDFFE_* t:$_SDFFCE_* t:$_DLATCH_*");
		}

		if (check_label("map_luts"))
		{
			string exe = help_mode ? " [-exe <file>]" : (eg4_abcexe.empty() ? "" : " -exe " + eg4_abcexe);
			string lut = help_mode ? "<spec>" : eg4_lut;
			if (help_mode)
				run("scratchpad -copy abc9.script.<name> abc9.script", "(if -abc9script <name>)");
			else if (!eg4_abc && !eg4_abc9script.empty())
				run(stringf("scratchpad -copy abc9.script.%s abc9.script", eg4_abc9script));
			if (help_mode)
				run(stringf("abc9%s -lut %s", exe, lut), "(abc with -abc)");
			else
				run(stringf("%s%s -lut %s", eg4_abc ? "abc" : "abc9", exe, lut));
			run("opt_clean");
			run("opt_clean");
			run("stat");
		}

		if (check_label("map_cells"))
		{
			run("techmap -map +/anlogic/eg4_cells_map.v");
			run("delete t:$scopeinfo");
			run("opt_clean");
		}

		if (check_label("edif"))
		{
			if (!edif_file.empty() || help_mode)
				run(stringf("write_edif %s", help_mode ? "<file-name>" : edif_file));
		}

		if (check_label("json"))
		{
			if (!json_file.empty() || help_mode)
				run(stringf("write_json %s", help_mode ? "<file-name>" : json_file));
		}
	}

	bool design_lacks(const std::string &name)
	{
		return active_design->module(name) == nullptr;
	}

	void script() override
	{
		if (eg4 || (help_mode && help_eg4)) {
			script_eg4();
			return;
		}
		if (check_label("begin"))
		{
			run("read_verilog -lib +/anlogic/cells_sim.v +/anlogic/eagle_bb.v");
			run(stringf("hierarchy -check %s", help_mode ? "-top <top>" : top_opt));
		}

		if (flatten && check_label("flatten", "(unless -noflatten)"))
		{
			run("proc");
			run("check");
			run("flatten");
			run("tribuf -logic");
			run("deminout");
		}

		if (check_label("coarse"))
		{
			run("synth -run coarse");
		}

		if (check_label("map_ram"))
		{
			std::string args = "";
			if (help_mode)
				args += " [-no-auto-block] [-no-auto-distributed]";
			else {
				if (nobram)
					args += " -no-auto-block";
				if (nolutram)
					args += " -no-auto-distributed";
			}
			run("memory_libmap -lib +/anlogic/lutrams.txt -lib +/anlogic/brams.txt" + args, "(-no-auto-block if -nobram, -no-auto-distributed if -nolutram)");
			run("techmap -map +/anlogic/lutrams_map.v -map +/anlogic/brams_map.v");
		}

		if (check_label("map_ffram"))
		{
			run("opt -fast -mux_undef -undriven -fine");
			run("memory_map");
			run("opt -undriven -fine");
		}

		if (check_label("map_gates"))
		{
			run("techmap -map +/techmap.v -map +/anlogic/arith_map.v");
			run("opt -fast");
		}

		if (check_label("map_ffs"))
		{
			run("dfflegalize -cell $_DFFE_P??P_ r -cell $_SDFFE_P??P_ r -cell $_DLATCH_N??_ r");
			run("techmap -D NO_LUT -map +/anlogic/cells_map.v");
			run("opt_expr -mux_undef");
			run("simplemap");
		}

		if (check_label("map_luts"))
		{
			run("abc9 -lut 4:6");
			run("clean");
		}

		if (check_label("map_cells"))
		{
			run("techmap -map +/anlogic/cells_map.v");
			run("clean");
		}

		if (check_label("map_anlogic"))
		{
			run("anlogic_fixcarry");
			run("anlogic_eqn");
		}

		if (check_label("check"))
		{
			run("hierarchy -check");
			run("stat");
			run("check -noinit");
			run("blackbox =A:whitebox");
		}

		if (check_label("edif"))
		{
			if (!edif_file.empty() || help_mode)
				run(stringf("write_edif %s", help_mode ? "<file-name>" : edif_file));
		}

		if (check_label("json"))
		{
			if (!json_file.empty() || help_mode)
				run(stringf("write_json %s", help_mode ? "<file-name>" : json_file));
		}
	}
} SynthAnlogicPass;

PRIVATE_NAMESPACE_END
