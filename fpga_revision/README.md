# Four-lane FPGA RTL revision

This page describes the initial shared baseline. The later pipelined `heap` and `heap-local` variants both completed full 16-engine out-of-context implementation at 100 MHz on 29 December 2026. See [the verified results and reports](verification/vivado/README.md). The results below describe the earlier stage, not the final candidates.

This revision keeps the hardware-sharing approach of the original FPGA work: four signed radix-4 Booth multipliers per processing block, time-multiplexed across up to eight selected activation bytes. The historical Vivado projects, source files, reports and the parallel `corrected/` reference are unchanged. The new top uses the Booth encoder and multiplier modules from `corrected/core.v`.

## Interface

The default configuration has 16 engines, eight processing blocks per engine, and the original packed data widths.

| Port | Direction | Meaning |
| --- | --- | --- |
| `clk` | In | Rising-edge clock |
| `reset` | In | Active-high asynchronous reset |
| `weight_mask[639:0]` | In | One 40-bit word per engine; mask in bits 39:32 and four signed weights in bits 31:0 |
| `activations[511:0]` | In | Eight 64-bit activation banks shared across engines |
| `in_valid`, `in_ready` | In, out | Input accepted only when both are high at a rising edge |
| `results[2303:0]` | Out | 128 signed 18-bit results, indexed by engine*8 + block |
| `out_valid`, `out_ready` | Out, in | Output transferred only when both are high at a rising edge |

Within each 64-bit bank, byte 0 is in bits 7:0. Mask bits are visited in increasing index order. The selected activation of rank r is multiplied by weight r % 4. The sum uses 19 signed bits internally and returns the low 18 bits, matching the reference's modular overflow behavior.

One full-array transaction can be outstanding. All input data is latched on acceptance. If every engine has at most four active mask bits, output valid is asserted one rising edge after acceptance. If any engine has more than four, a second computation edge is required. Sparse engines contribute zero during the second group. Output data and valid are held until the consumer accepts the result; no new input is accepted until the following edge. Reset aborts any outstanding transaction. This is intentionally not a cycle-compatible replacement for the historical wrapper or the seven-cycle streaming parallel reference.

## Verification

Run from the repository root:

```sh
iverilog -g2012 -s tb_booth_exhaustive -o /tmp/booth corrected/core.v fpga_revision/tb_shared.sv
vvp /tmp/booth
iverilog -g2012 -s tb_shared -o /tmp/shared corrected/core.v corrected/fpga_wrapper.v fpga_revision/shared_core.sv fpga_revision/tb_shared.sv
vvp /tmp/shared
```

The testbench checks every mask, signed arithmetic (including the wrap boundary), per-engine mask/weight variation, mixed sparse/dense masks, transaction latency, backpressure, input isolation, reset and comparison with the parallel reference. The development-branch workflow also checks the elaborated multiplier/encoder counts and runs generic synthesis of a reduced configuration.

For the revision, set the top to `fpga_shared_top` and include only `corrected/core.v` and `fpga_revision/shared_core.sv` as design sources. The historical files contain duplicate module names and must not all be compiled together. The original Vivado constraints and reports do not apply to this new handshaked interface without reviewing the ports and target board/part.

The 512 multipliers in the default RTL are half the 1,024 in the parallel reference; that is an architectural comparison, not a measurement of mapped FPGA resources or power. FPGA-specific mapping and the initial reduced implementation were evaluated separately below.


## FPGA mapping and routed timing (26 December 2026)

The original [Vivado project screenshot](../older_ver/project_1/Screenshot%20%28817%29.png) identifies the target as XC7Z020CLG400-1. The [old dashboard](../older_ver/project_1/Screenshot%20%28818%29.png) shows 120% LUT and 2766% I/O utilization for a historical synthesis run, not an implemented design.

The [7-series verification run](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/51898017190) mapped both complete 16-engine cores with Yosys 0.52 (no I/O pads or clock buffers):

| Resource | Parallel reference | Shared |
| --- | ---: | ---: |
| LUT1–LUT6 primitives | 175,114 | 102,473 |
| Estimated logic cells | 144,166 | 89,631 |
| Flip-flops | 54,528 | 5,764 |
| CARRY4 | 15,856 | 7,536 |
| DSP48E1 / BRAM | 0 / 0 | 0 / 0 |

These are the native Yosys hierarchy statistics, not placed utilization. The initial run's secondary JSON counter incorrectly recursed into LUT timing model cells; the workflow was amended to parse the native statistics. The shared estimate is 37.8% below the parallel reference, but still exceeds the target's 53,200 LUTs, so this initial shared baseline did not demonstrate full-array fit.

The same run placed and routed a **one-engine, eight-block** serial measurement harness (not a deployed board interface) on XC7Z020CLG400-1 using the pinned 2026-12-25 openXC7 and matching OSS CAD suite, seed 42.

- Routed frequency: **36.84 MHz**, fails the 100 MHz target.
- Reported critical path: **27.14 ns** (7.44 ns logic, 19.70 ns routing).
- Placed LUT sites: 5,209 / 53,200; FF sites: 1,540 / 106,400; 0 DSP/BRAM.
- Full-array placement and routing were not demonstrated for this initial shared baseline; board interface and measured power remain incomplete.

The workflow deliberately allows timing failure to produce the diagnostic report. Its successful execution is not timing closure. Subsequent [pipelining](pipelined/README.md) and [area optimization](area_optimization/README.md) addressed these limitations while retaining four Booth lanes per block.

If Vivado is installed, run the provided out-of-context script:
```sh
vivado -mode batch -source fpga_revision/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8
```
The shared 1x8 Vivado run is summarized in the [pipelined revision notes](pipelined/README.md).
