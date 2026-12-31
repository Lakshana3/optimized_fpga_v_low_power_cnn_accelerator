# Activity-based power comparison (Vivado 2024.2)

This experiment compares the two previously routed 16-engine, 128-block configurations without changing their RTL or implementation. Use the original **heap** and **heap-local** routed checkpoints, not the historical RTL projects or smaller probes.

## Workload

- 100 MHz, one accepted array transaction per 12 clock cycles (120 ns), output always ready.
- Same xorshift32 seed (0x31415926), signed 8-bit weights and activations across the variants.
- Eight warm-up transactions, then 64 measured transactions: 16 each at 0, 2, 4 and 8 active mask bits (100%, 75%, 50% and 0% sparsity). Rotate each mask between engines and transactions.
- Every transaction checks all 128 block results against an independent signed MAC calculation (9,216 checks including warm-up; 8,192 measured).
- Capture starts at 1169 ns, just before the first measured transaction; duration is 7680 ns. Reset and warm-up are excluded.
- This is a synthetic repeatable mixed-sparsity workload, not measured inference activity from an actual CNN dataset.

## Run

Download the development branch into a short folder with no spaces. Copy the existing checkpoints into the appropriate paths, or use the optional absolute checkpoint path below. There is no need to re-synthesize or reroute.

From the repository root in the Vivado Tcl Console:

```tcl
exec vivado -mode batch -source fpga_revision/power_saif/run.tcl -tclargs heap
exec vivado -mode batch -source fpga_revision/power_saif/run.tcl -tclargs heap-local
```

For a checkpoint stored in another download folder:

```tcl
exec vivado -mode batch -source fpga_revision/power_saif/run.tcl -tclargs heap {C:/path/to/heap/routed.dcp}
exec vivado -mode batch -source fpga_revision/power_saif/run.tcl -tclargs heap-local {C:/path/to/heap-local/routed.dcp}
```

Replace the example checkpoint paths with your actual paths. The default paths match the existing OOC Tcl scripts' output directories.

The script validates the target part, port widths and clock; exports a functional Verilog netlist from the routed checkpoint; compiles and simulates it with XSim and the vendor primitive libraries; captures DUT signal activity; checks the workload completion marker; and annotates the same routed design.

Results are saved in a new ignored `runs/<variant>_<timestamp>/` directory for each invocation. Keep all outputs locally, especially original checkpoints; the repository does not store large generated files. The supplied scripts and workload do not rewrite existing reports.

## Evidence to retain

For each variant, upload:

- `workload_summary.txt` (functional pass and workload details)
- `power_vectorless.rpt` (fresh unannotated comparison)
- `power_activity.rpt` (SAIF-annotated estimate)
- `saif_mapping.rpt` (unmatched signal and mapping information)
- `xsim_console.log` and the Vivado batch log if there is a failure or mapping is unclear.

Check the SAIF mapping statistics, clock/activity period, power confidence, operating conditions and static/dynamic components before comparing power. Any unannotated signals are still estimated by Vivado. If the mapping is low or asymmetric, investigate before concluding which variant is lower power. Functional netlist simulation does not account for all delay-induced glitches, so these results are still estimates, not board power measurements or post-route timing simulation.

## Results (31 December 2026)

Vivado 2024.2, XC7Z020-CLG400-1, routed checkpoints, typical process, 25 °C ambient, 10 ns clock. Both independently completed the same workload (72 total transactions, 64 measured, 9,216 block comparisons including warm-up).

| Metric | Heap | Heap-local |
| --- | ---: | ---: |
| Vectorless on-chip power (W) | 0.462 | 0.653 |
| SAIF on-chip power (W) | 0.379 | 0.440 |
| SAIF dynamic power (W) | 0.272 | 0.332 |
| SAIF static power (W) | 0.107 | 0.108 |
| SAIF clock power (W) | 0.042 | 0.098 |
| SAIF slice logic power (W) | 0.111 | 0.119 |
| SAIF signal power (W) | 0.119 | 0.115 |
| SAIF junction temperature (°C) | 29.4 | 30.1 |
| Direct net mapping | 47,127 / 105,922 (44.49%) | 50,015 / 106,605 (46.92%) |
| Vivado confidence (vectorless / SAIF) | Medium / High | Medium / High |

Heap has 13.86% lower estimated total on-chip power under this matched synthetic workload, compared with 29.25% lower using vectorless estimates. Heap-local retains better setup margin (+0.361 ns vs +0.082 ns); both meet specified internal 100 MHz timing. The largest estimated component difference is clock power. No new RTL changes were made to gather these estimates.

The SAIF mapping coverage is partial; both report High confidence, but Vivado estimates activity for unmatched nets. The simulation is functional rather than timing-annotated, and the stimulus is synthetic rather than a real CNN dataset. These are estimates, not measurements or proof of board-level power or timing.

## Archived evidence

- [Heap reports](results/heap/): [vectorless](results/heap/power_vectorless.rpt), [SAIF-based](results/heap/power_activity.rpt), [functional summary](results/heap/workload_summary.txt), [full mapping report (xz)](results/heap/saif_mapping.rpt.xz).
- [Heap-local reports](results/heap-local/): [vectorless](results/heap-local/power_vectorless.rpt), [SAIF-based](results/heap-local/power_activity.rpt), [functional summary](results/heap-local/workload_summary.txt), [full mapping report (xz)](results/heap-local/saif_mapping.rpt.xz).
- [SHA-256 manifest](results/report_manifest.tsv) records every input filename, original checksum, archived checksum and transformation. The original files are unchanged. Power report copies redact only local computer name and local directory prefix. The two large mapping reports are losslessly xz-compressed and retain every original byte after extraction (use 7-Zip, `xz -dk saif_mapping.rpt.xz`, or Python's `lzma` module). The raw workload.saif, routed checkpoint and XSim console log were not supplied and are not archived.

The matching RTL workload also passed the [GitHub Actions smoke tests](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/52472740406). The [full implementation comparison](../verification/vivado/README.md) retains the earlier Vivado reports and internal timing/DRC evidence.

Command references (Vivado 2024.2): [write_verilog](https://docs.amd.com/r/2024.2-English/ug835-vivado-tcl-commands/write_verilog), [XSim SAIF examples](https://docs.amd.com/r/2024.2-English/ug900-vivado-logic-simulation/Example-SAIF-Tcl-Commands), [read_saif](https://docs.amd.com/r/2024.2-English/ug835-vivado-tcl-commands/read_saif), [switching activity guidance](https://docs.amd.com/r/2024.2-English/ug907-vivado-power-analysis-optimization/Specifying-Switching-Activity-for-Power-Analysis).
