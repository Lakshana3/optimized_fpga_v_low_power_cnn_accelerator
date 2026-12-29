# Pipelined four-lane FPGA revision

The original `latest/`, `older_ver/`, `corrected/` and initial `fpga_revision/shared_core.sv` are unmodified.

Top: `fpga_pipelined_top` (sources: `corrected/core.v`, `fpga_revision/pipelined/core.sv`). Same packed input/output and ready/valid contract as the shared baseline. One outstanding transaction. At acceptance, latch inputs; prepare mask selectors and shared weight encodings; issue one group for sparse or two groups on consecutive edges for dense; register selected activations, products, pair sums, group sums and final result. Output valid six edges after acceptance for sparse transactions (all engine masks have <=4 bits set) or seven for dense. Results remain stable under backpressure. Reset aborts an in-flight transaction and clears externally visible results.

The multiplier generates one's-complement signed Booth rows, folds negative-digit corrections into unused row bits, uses carry-save reduction and one final carry-propagating adder. Fixed-width rank selectors avoid the original variable-index compaction logic. Four multipliers per processing block; 512 total; 64 shared encoders. Signed result semantics and 18-bit modular wrap are unchanged.

## Verification (26 Dec 2026)

| Metric | Shared baseline | Pipeline iteration 1 (selected) | Pipeline iteration 2 |
| --- | ---: | ---: | ---: |
| Estimated logic cells (full 16x8, Yosys 0.52 hierarchical XC7 mapping) | 89,631 | 66,629 | 84,117 |
| LUT primitives | 102,473 | 85,668 | 100,323 |
| FF primitives | 5,764 | 26,239 | 25,887 |
| Reduced routed frequency (same 1x8 serial harness, openXC7 seed 42) | 36.84 MHz | 116.36 MHz | 116.89 MHz |
| Reduced placed LUT sites, including harness | 5,209 | 4,433 | 4,192 |
| Reduced placed FF sites, including harness | 1,540 | 2,829 | 2,807 |

Both pipeline iterations passed 65,536 signed Booth tests, 74,240 block checks, 66,048 reference comparisons, 580 transactions, 646 stall cycles, eight reset cases and structural checks for 512 multipliers and 64 encoders.
The first version was retained as the baseline for subsequent area experiments because it has the lower hierarchical mapping estimate and satisfies the reduced 100 MHz timing target. Iteration 2 tried compact index selection and sign-extension elimination and remains in Git history; the smaller placed result is for the flattened reduced harness only.

- [Iteration 1 run](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/51906930667) (commit `d04b5027ddb0cd79b722a8d1351ba28542d04681`).
- [Iteration 2 run](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/51907219817) (commit `dbc060e444e247195b2ff0af2d42b7a3448a14d0`).

The user's preceding Vivado 2024.2 out-of-context shared baseline (1x8, no serial harness) routed all 5,139 routable nets, 4,331 LUTs, 844 FFs; WNS -5.881 ns, TNS -863.753 ns, 261 setup violations, 0 hold violations, 0.176 W vectorless estimated power. Do not compare these figures directly with the openXC7 harness. Later Vivado runs of the pipeline baseline passed internal 100 MHz post-route timing at 1x8, 4x8 and 8x8 (3,694, 14,596 and 29,652 routed LUTs respectively). The full 16x8 pipeline baseline synthesized to 62,243 LUTs, above the 53,200-LUT capacity. Subsequent `heap` and `heap-local` variants both fit and routed at 100 MHz; see the [verified comparison and report archive](../verification/vivado/README.md).

## Reproduce in Vivado

From the repository root, run:
```sh
vivado -mode batch -source fpga_revision/pipelined/vivado_ooc.tcl -tclargs xc7z020clg400-1 1 8
```
Reports go to `fpga_revision/pipelined/vivado_reports/xc7z020clg400-1_1x8/`. The script was used for the reduced Vivado configurations. For the full 16x8 use the area variants in the linked comparison.
