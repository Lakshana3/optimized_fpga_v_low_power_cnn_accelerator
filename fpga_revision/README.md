# Four-lane FPGA RTL revision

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

The 512 multipliers in the default RTL are half the 1,024 in the parallel reference; that is an architectural comparison, not a measurement of mapped FPGA resources or power. FPGA-specific synthesis, implementation, timing, utilization and power remain to be measured.
