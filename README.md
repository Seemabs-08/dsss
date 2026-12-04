# DSSS-32 Baseband Controller

This repository contains the Verilog RTL and testbench for a 32-chip direct sequence spread spectrum (DSSS) controller, along with scripts for Cadence Genus synthesis and Cadence Conformal logic equivalence checking (LEC).

## Repository layout

| Path | Purpose |
| --- | --- |
| `rtl/dsss_32_controller.v` | Controller RTL and golden design for LEC |
| `test_benches/dsss_32_controller_tb.v` | RTL simulation testbench |
| `sdc/dsss_32_controller.sdc` | Synthesis timing constraints |
| `synthesis_scripts/syn_dsss_baseline.tcl` | Baseline synthesis flow |
| `synthesis_scripts/syn_dsss_optimised.tcl` | Synthesis flow with additional library cells |
| `lec_scripts/lec.do` | Equivalence check for one mapped netlist |

Run all commands from the repository root. Ensure `genus` and `lec` are available in your shell and that you have access to the required Liberty files. The commands below use C shell (`csh` or `tcsh`).

## 1. Set the library environment variable

Set the case-sensitive environment variable `lib_file` in the shell **before** launching Genus or Conformal. Its value is a Tcl list of Liberty paths. Replace the example paths with readable absolute paths on your system.

```csh
# Baseline configuration
setenv lib_file '/path/to/reference.lib'

# Configuration with additional cells
setenv lib_file '/path/to/reference.lib /path/to/additional.lib'

# Example when a path contains spaces
setenv lib_file '{/path/with spaces/reference.lib} /path/to/additional.lib'
```

Choose the assignment for the run you are about to start. For each LEC run, use the same library list that produced the mapped netlist.

## 2. Run synthesis

From the repository root, run each synthesis configuration in its own Genus process. The Tcl script writes its actual `report_dir` to a separate `report_dir.txt` after the run completes. Because Genus runs as a child process, load that file into the parent C shell with `setenv`.

```csh
setenv lib_file '/path/to/reference.lib'
genus -batch -files synthesis_scripts/syn_dsss_baseline.tcl
if ($status == 0 && -r dsss_32_controller/baseline/report_dir.txt) then
    setenv BASELINE_REPORT_DIR "`cat dsss_32_controller/baseline/report_dir.txt`"
endif
```

```csh
setenv lib_file '/path/to/reference.lib /path/to/additional.lib'
genus -batch -files synthesis_scripts/syn_dsss_optimised.tcl
if ($status == 0 && -r dsss_32_controller/optimised/report_dir.txt) then
    setenv OPTIMISED_REPORT_DIR "`cat dsss_32_controller/optimised/report_dir.txt`"
endif
```

Each handoff file records the latest completed run for that configuration. If a run fails, investigate it before proceeding to LEC with an older directory. In a new shell, reload the relevant handoff file with the same `setenv` command.

Both scripts read the same RTL and SDC. Start with the same Genus version and use the same RTL revision and constraints when comparing the runs.

## 3. Find the synthesis results

Genus prints the exact output folder and netlist path for each run.

| Run | Output folder |
| --- | --- |
| Baseline | `dsss_32_controller/baseline/run_<timestamp>_<pid>/` |
| With additional cells | `dsss_32_controller/optimised/run_<timestamp>_<pid>/` |

Look in each run directory for:

| File | What to check |
| --- | --- |
| `dsss_32_controller_mapped.v` | Mapped netlist to use as the revised design in LEC |
| `01_area.rpt` | Mapped area |
| `03_timing_setup.rpt` | Setup paths and slack |
| `04_timing_hold.rpt` | Reported hold paths and slack |
| `07_qor.rpt` | Quality-of-results summary |
| `08_gate_statistics.rpt` | Mapped cell usage |
| `09_power.rpt` | Genus power estimate. These scripts do not import a VCD. |
| `10_clocks.rpt`, `11_units.rpt` | Clock and unit settings |

Some reports depend on the installed Genus release. If an expected file is absent or empty, check the Genus console for warnings. For a VCD-based power estimate, import the activity and verify its annotation in your power analysis flow.

## 4. Check logic equivalence

Run Conformal separately for each mapped netlist. Set `lec_run` to select the corresponding report directory and set `lib_file` to the library list used for that synthesis run.

```csh
setenv lib_file '/path/to/reference.lib'
setenv lec_run baseline
lec -nogui -tclmode -dofile lec_scripts/lec.do
```

```csh
setenv lib_file '/path/to/reference.lib /path/to/additional.lib'
setenv lec_run optimised
lec -nogui -tclmode -dofile lec_scripts/lec.do
```

The dofile finds `dsss_32_controller_mapped.v` inside `BASELINE_REPORT_DIR` or `OPTIMISED_REPORT_DIR`.

The dofile uses `rtl/dsss_32_controller.v` as the golden design. It compares each selected netlist against that RTL and writes a separate `lec_<epoch>_<pid>/` folder beside the netlist.

| File | What to check |
| --- | --- |
| `lec_verification.rpt`, `lec_statistics.rpt` | Intended compare points are present and equivalent |
| `lec_compare_data.rpt` | No non-equivalent or aborted compare points |
| `lec_unmapped_points.rpt` | Investigate and explain any unmapped points |
| `lec_synthesis.log`, `lec_messages.rpt` | Investigate unresolved cells, unexpected black boxes, errors, or relevant warnings |

A completed command alone does not establish equivalence. Accept the result after the intended compare points pass and any unmapped points or black boxes are accounted for. LEC checks functional equivalence and does not measure timing or power.

## Optional RTL simulation

With Icarus Verilog installed, compile and run the provided testbench from the repository root:

```csh
iverilog -g2012 -o dsss_sim rtl/dsss_32_controller.v test_benches/dsss_32_controller_tb.v
vvp dsss_sim
```

Inspect the console result and any waveform the testbench generates. Keep generated netlists, reports, run-directory handoff files, waveforms, logs, and local libraries outside version control unless approved for redistribution.
