# FPGA implementation results — December 2026

This is the verification record for the later FPGA optimization of the 2025 M.E. academic design. Original RTL, testbenches, project reports, and the parallel reference are retained in their existing paths. The verified versions are the `heap` and `heap-local` candidates, not the original historical Vivado project.

## Design and test configuration

- Vivado 2024.2 (build 5239630), XC7Z020-CLG400-1, 10 ns clock period, out-of-context synthesis and implementation.
- 16 engines, 8 processing blocks per engine, 128 blocks, 4 signed 8x8 radix-4 Booth lanes per block (512 lanes), 64 shared weight encoders.
- Masked activations in ascending index order; weight rank modulo four. 18-bit modular signed result. Ready/valid interface, one outstanding transaction, 6/7 edges from acceptance to valid for sparse/dense input. Reset, input isolation and output backpressure tested.
- `heap`: sign-corrected Booth partial-product compressor, clock-enabled intermediate pipeline.
- `heap-local`: same compressor, gated partial operand, free-running intermediate stages and engine-local issue/select/output controls. Neither uses DSP48 or block RAM.

The uploaded generated `candidate.sv` snapshots were checked against the branch source (line ending normalization and removal of the generated define header only). Source commit: `a2e227cb6f305000618f53b86333286c4570f726`. Both matched.
 
| Variant | RTL source | Defines | Git blob SHA |
| --- | --- | --- | --- |
| Heap | [area_optimization/core.sv](../../area_optimization/core.sv) | AREA_HEAP | `a52d5839e0370fbc80d81d6f251068623c4cfbf9` |
| Heap-local | [area_followup/core.sv](../../area_followup/core.sv) | AREA_HEAP, AREA_ACC, AREA_CTRL, AREA_LOCAL_ISSUE | `3f67e75a370c25ccdfed98091690519a588f40a7` |

SHA-256 of the uploaded generated snapshots (unmodified): heap `b95ddaa6648be05f18070115727d1335f88cf9de344d40ff8e7fdadbdfb5d77a`; heap-local `3a377be70fca8bd79bf4628fae743beca8858e2b609659e462ff0768f9718c11`. The generated snapshots are not duplicated as design sources in this archive.

## Full-array Vivado synthesis (same device and clock)

| Metric | Baseline | Heap | Heap-local |
| --- | ---: | ---: | ---: |
| LUTs | 62,243 | 50,392 | 51,052 |
| LUT utilization | 117.00% | 94.72% | 95.96% |
| LUT reduction vs baseline | — | 19.04% | 17.98% |
| Slice registers | 26,013 | 26,013 | 26,078 |
| CARRY4 | 4,608 | 4,608 | 4,608 |
| WNS / WHS (ns) | +4.889 / +0.256 | +4.788 / +0.256 | +4.788 / +0.256 |
| DSP / BRAM | 0 / 0 | 0 / 0 | 0 / 0 |

The 28 December baseline is over capacity at synthesis and was not routed. The 29 December heap and heap-local route runs reproduced their preceding synthesis results.

## Final post-route comparison (29 December 2026)

| Metric | Heap | Heap-local |
| --- | ---: | ---: |
| LUTs | 50,088 (94.15%) | 50,746 (95.39%) |
| Slice registers | 26,013 (24.45%) | 26,078 (24.51%) |
| Slices | 13,231 (99.48%) | 13,279 (99.84%) |
| Unused LUTs / slices | 3,112 / 69 | 2,454 / 21 |
| CARRY4 | 4,608 | 4,608 |
| WNS (ns) | +0.082 | +0.361 |
| WHS (ns) | +0.109 | +0.108 |
| TNS / THS (ns) | 0 / 0 | 0 / 0 |
| Setup / hold failing endpoints | 0 / 0 | 0 / 0 |
| Worst pulse-width slack (ns) | +4.020 | +4.500 |
| Routable nets fully routed | 62,972 / 62,972 | 63,621 / 63,621 |
| Routing errors | 0 | 0 |
| DRC errors / critical warnings / warnings | 0 / 0 / 1 | 0 / 0 / 1 |
| Methodology warnings reported | 1,000 | 1,000 |
| Vectorless estimated dynamic power (W) | 0.354 | 0.541 |
| Vectorless estimated static power (W) | 0.108 | 0.111 |
| Vectorless estimated total on-chip power (W) | 0.462 | 0.653 |

Both meet specified 100 MHz internal timing constraints. Heap uses 658 fewer LUTs and has approximately 29.25% lower estimated total power than heap-local. Heap-local has 0.279 ns more setup slack. Use heap as the primary lower-area, lower-estimated-power variant and heap-local as the timing-margin alternative. The 31 December matched synthetic workload comparison below gives a 13.86% lower SAIF-based estimate for heap. Component power totals may differ from the rounded total.

The critical path for heap is a global product-register enable (9.665 ns data path, 0.518 logic, 9.147 routing); heap-local's is an activation register to a lane activation register (9.584 ns data path, 0.642 logic, 8.942 routing). The critical path shifted away from the global enable. Routing dominates both.

## Post-route DRC and methodology checks (29 December 2026)

Both report pairs identify `fpga_pipelined_top` on XC7Z020-CLG400-1, design state Fully Routed, netlist `netlist` and floorplan `checkpoint_routed`.

| Check | Heap | Heap-local |
| --- | ---: | ---: |
| Default DRC rule deck: errors / critical warnings | 0 / 0 | 0 / 0 |
| ZPS7-1 — PS7 block required (warning) | 1 | 1 |
| TIMING-18 — missing input or output delay (reported warnings) | 1,000 | 1,000 |

The only reported DRC rule is ZPS7-1: the standalone accelerator does not instantiate the Zynq Processing System. Correct device configuration must be addressed at system integration. All reported methodology findings are TIMING-18. The warning count is the count reported by Vivado, not proof that only 1,000 ports lack constraints. These checks do not establish external interface timing or bitstream readiness. No arbitrary I/O delays or warning waivers were introduced.

- Heap: [DRC](heap_16x8_route/drc.rpt), [methodology](heap_16x8_route/methodology.rpt).
- Heap-local: [DRC](heap-local_16x8_route/drc.rpt), [methodology](heap-local_16x8_route/methodology.rpt).

The first uploaded heap-local DRC report was generated without a design netlist (project checks only) and is not used as routed-design evidence. The valid rerun is archived instead.

## Activity-based power verification (31 December 2026)

Both routed checkpoints were simulated at 100 MHz with the same deterministic mixed-sparsity workload: eight warm-up transactions and 64 measured transactions in 7.680 us, one transaction every 12 clocks, equal numbers of 0/2/4/8 active mask bits. Both passed 9,216 independent block comparisons including warm-up. The activity file was imported into each original routed checkpoint.

| Metric | Heap | Heap-local |
| --- | ---: | ---: |
| SAIF-based total on-chip power (W) | 0.379 | 0.440 |
| Dynamic power (W) | 0.272 | 0.332 |
| Device static power (W) | 0.107 | 0.108 |
| Clock power (W) | 0.042 | 0.098 |
| Matched design nets | 47,127 / 105,922 (44.49%) | 50,015 / 106,605 (46.92%) |
| Vivado confidence | High | High |

Heap's estimated total power is 13.86% lower under this specific workload. The clock power difference is the largest component difference; it is consistent with differences in pipeline enable/clock activity, not proof of a single causal mechanism. The incomplete direct net mapping (both below 50%) means Vivado estimates activity for unmatched nets. Functional netlist simulation omits delay-induced switching effects, so this is not measured board power or a universal energy-per-inference claim.

See the [SAIF testbench, reproducible commands, detailed comparison and archived reports](../../power_saif/README.md).

## Functional and FPGA mapping verification

Each of the two selected candidates passed exhaustive signed Booth tests (65,536 products), 580 full-array transactions, 74,240 independent block comparisons, 66,048 parallel-reference comparisons, 646 stalled cycles, eight reset cases and structural checks for 512 multipliers and 64 encoders. All compared candidate jobs also passed functional tests.

- [First optimization sweep](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/52240462431).
- [Follow-up accumulator and local control sweep](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/52241125679).
- [Reduced openXC7 routed probes](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/52241364725) (1x8 serial measurement harness, seed 42; heap-control 119.59 MHz, heap-local 102.76 MHz; not the full-array Vivado design).

The full-array Yosys hierarchy estimates (66,629 baseline, 57,768 heap, 55,023 heap-local) are not physical Vivado LUT counts; the actual Vivado comparison above takes precedence.

## Reproduce

Use the repository root with a short path without spaces. In Vivado Tcl Console:

```tcl
exec vivado -mode batch -source fpga_revision/area_optimization/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8 baseline synth
exec vivado -mode batch -source fpga_revision/area_optimization/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8 heap route
exec vivado -mode batch -source fpga_revision/area_followup/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8 heap-local route
```

Use only the design sources selected by the scripts: `corrected/core.v` and the relevant candidate core. Do not compile the historical files or both variants together (duplicate module names). Generated run files are separate from the report archive. To reproduce the post-route DRC and methodology checks, open the desired routed checkpoint in a fresh Vivado session and run `report_drc -file drc.rpt` and `report_methodology -file methodology.rpt` without switching design context. The Tcl scripts preserve separate configurations and guard against placement when post-optimization LUT usage exceeds device capacity. Results can vary with tool release or implementation options.

## Evidence

- [Baseline synthesis](baseline_16x8_synth/): 28 Dec 2026, synthesis and clock constraint.
- [Heap full implementation](heap_16x8_route/): synthesis, optimization, placement, routing, final timing, utilization, power, clock constraint, DRC and methodology reports.
- [Heap-local full implementation](heap-local_16x8_route/): same set of reports.

The archived reports are copies of the uploaded Vivado text reports. Only local Windows directory prefixes and computer name were replaced with `<repo-root>` and `<local-host>` respectively; technical values and report text are preserved. [SHA-256 manifest](report_manifest.tsv) records the original uploaded filenames, original and archived checksums. The user's original files are unchanged. No checkpoint, bitstream, or additional report is represented as archived unless it is actually in these folders.

## Scope and remaining work

- Out-of-context core timing only. No external input delay for 1,155 input ports or output delay for 2,306 output ports; physical clock-source location not set by the script. Post-route DRC and methodology reports have been reviewed; the PS7 and I/O delay warnings remain. No board-level timing or full system signoff, bitstream or board test is claimed. Internally unconstrained endpoints and no-clock endpoints are zero.
- Power estimates include both vectorless (Medium confidence) and SAIF-based (High confidence) results. They are not measured hardware power or energy per inference; SAIF used a synthetic workload, partially matched nets and functional simulation without routing delays.
- The core has extremely high slice utilization; a board interface (e.g. serialized/AXI data transport) requires additional logic. For a real board demonstration, use a smaller engine configuration or a larger device, then add clock/reset/IO constraints and validate timing, DRC, and function.
