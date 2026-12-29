# Full-array area experiments

The previously verified `pipelined/` RTL remains intact at e25d62f066b58da505443bd13736649ef062fa2d; these variants are independent experiments, not final replacements.

## Vivado 2024.2 baseline evidence (100 MHz, XC7Z020-CLG400-1, OOC)

| Engines x blocks | Routed LUTs | Slice registers | Slices | WNS (ns) | WHS (ns) | Total estimated power (W) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 x 8 | 3694 | 2118 | 1180 | 0.785 | 0.124 | 0.130 |
| 4 x 8 | 14596 | 6897 | 4330 | 0.371 | 0.121 | 0.212 |
| 8 x 8 | 29652 | 13269 | 8520 | 0.150 | 0.108 | 0.301 |

The 8-engine run had 0 failing setup/hold endpoints and all 38,608 routable nets fully routed. Its critical path is v_reg[2] to a group_sum register enable (9.597 ns data delay, 9.079 ns routing). 835 inputs and 1,154 outputs lack external timing delays; no board signoff is implied. The power estimate is vectorless, medium confidence. The full 16-engine LUT projection of 59,304 is not a measured result.

## Candidates

- baseline: original pipelined RTL, unchanged.
- heap: sign-eliminated Booth rows with three stages of column-height compression (4, 3, 2), one final carry-propagating adder.
- select: compact valid/index representation with impossible rank positions excluded.
- control: free-running product/pair/group registers; engine-local final/partial enables registered one cycle ahead. May increase switching.
- heap-control: heap plus control.
- combined: all three.

All use the same 16 engines x 8 blocks, four signed Booth lanes per block, same output width and bus/handshake, and unchanged 6/7-cycle sparse/dense latency. No DSP substitution. A candidate is not accepted until independent regressions and physical timing/resource checks pass.

## Vivado run

Use a short path without spaces. From the repo root:

```tcl
exec vivado -mode batch -source fpga_revision/area_optimization/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8 baseline synth
```

Change variant to a candidate above. The final argument is `synth` or `route`. Reports are isolated by configuration, variant and mode. Routing is optional and guarded by post-optimization LUT capacity. The clock is 10 ns; boundary and clock-source constraints are intentionally not claimed as complete board signoff.

GitHub Actions checks exhaustive Booth products, all 580 array transactions and hierarchy, then compares full hierarchical and reduced flattened XC7 mappings. These Yosys estimates do not establish Vivado fit or timing closure.

## Verified heap result (29 Dec 2026)

The full 16x8 `heap` variant placed and routed in Vivado at 100 MHz: 50,088 LUTs, 13,231 slices, +0.082 ns WNS, +0.109 ns WHS, no routing errors. It has lower vectorless estimated power than `heap-local` (0.462 W vs 0.653 W), but a narrower timing margin. See the [complete comparison and reports](../verification/vivado/README.md).
