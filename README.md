# FPGA Implementation of a Low-Power CNN Accelerator

M.E. VLSI Design academic project (2025).

Design and development of a sparsity-aware CNN accelerator using shared Radix-4 Booth pre-encoding, mask-based activation selection and pipelined multiply-accumulate units in Verilog and Xilinx Vivado.

## Design architecture

- Radix-4 Booth multiplier with shared pre-encoding.
- Partial-product generation and accumulation.
- Mask-based activation selection to avoid unnecessary operations.
- Pipelined MAC units.
- 16-engine architecture with 128 processing blocks.

The project explores the trade-offs between computational efficiency, hardware utilization, power and timing.

## Functional verification

The original [Verilog testbench](latest/sparse_cnn_accelerator_top_tb.v) contains reset and initialization checks and an active 50% sparsity test across all 128 blocks. It also retains commented-out stimulus for maximum positive and minimum negative values, fully sparse inputs and fully dense inputs. Those additional cases are not executed by its current active test sequence.

## FPGA implementation

| Parameter | Details |
|---|---|
| Design language | Verilog |
| Development tool | Xilinx Vivado |
| Target clock period | 10 ns |
| Target clock frequency | 100 MHz |
| Architecture | 16 engines, 128 processing blocks |

The clock period represents the design constraint specified in the original [XDC file](latest/constraints.xdc). Achieved timing, resource utilization and power depend on the implementation results.

## Repository structure

| Directory | Contents |
|---|---|
| [latest/](latest/) | Latest original RTL, testbench and timing constraints |
| [older_ver/](older_ver/) | Earlier design iterations and Vivado source-directory layouts |
| [corrected/](corrected/) | December 2026 parallel RTL reference and verification |
| [fpga_revision/](fpga_revision/) | Shared and pipelined FPGA RTL revisions, optimization experiments and Vivado scripts |
| [Implementation reports](fpga_revision/verification/vivado/) | Full-array Vivado timing, utilization, routing and estimated power evidence |

The original supporting files are organized by purpose:

- [Research manuscript](docs/manuscript/) — original co-authored manuscript.
- [Project review presentations](docs/project_reviews/) — first, second and final reviews.
- [Reference papers](references/) — original literature collection.
- [Archive](archive/) — administrative documents, unclassified files, presentation template and images.

## Further RTL verification — December 2026

The [RTL reference revision](corrected/README.md) passed [33,024 block comparisons](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/50462619996) using Icarus Verilog, covering all mask values, per-engine input variations and signed overflow behaviour.

The parallel reference is distinct from the later four-lane FPGA revisions. The latter retain the original hardware-sharing approach and use four physical Booth multiplier lanes per processing block.

## FPGA implementation results — December 2026

Both full-array variants (16 engines, 128 processing blocks, 512 physical shared Booth multiplier lanes) were synthesized, placed and routed in Vivado 2024.2 on the XC7Z020-CLG400-1 at a 10 ns clock period. The original academic RTL and reports are retained separately.

| Post-route metric | Heap | Heap-local |
|---|---:|---:|
| LUTs | 50,088 (94.15%) | 50,746 (95.39%) |
| Flip-flops | 26,013 | 26,078 |
| Slices | 13,231 (99.48%) | 13,279 (99.84%) |
| Setup / hold slack | +0.082 / +0.109 ns | +0.361 / +0.108 ns |
| Routing errors | 0 | 0 |
| DRC errors / warnings | 0 / 1 | 0 / 1 |
| Methodology warnings reported | 1,000 | 1,000 |
| Vectorless on-chip power estimate | 0.462 W | 0.653 W |
| SAIF-based on-chip power estimate | 0.379 W | 0.440 W |
| SAIF net mapping | 44.49% | 46.92% |
| Post-route functional comparisons | 9,216 passed | 9,216 passed |

The heap variant uses fewer resources and has lower estimated power; heap-local provides greater setup margin. Both meet the specified internal 100 MHz timing constraints with no DSP or block RAM use. These are out-of-context implementation results, not board measurements: external I/O timing is unspecified. The 31 December 2026 post-route functional simulations used identical synthetic mixed-sparsity workloads and reported 13.86% lower estimated total on-chip power for heap than heap-local (both High confidence in Vivado). Unmatched nets still use estimated activity; see [activity-based power analysis and reports](fpga_revision/power_saif/README.md). The near-full slice utilization also limits room for a host interface.

Post-route DRC and methodology reports (29 December 2026) show no DRC errors or critical warnings. Both variants report one ZPS7-1 warning (PS7 block absent) and 1,000 TIMING-18 warnings (missing external I/O delays). These are standalone accelerator implementation limitations to address during board integration; a full Zynq system, bitstream and hardware test are not demonstrated.

See the [full comparison, reproducible commands, functional verification and archived reports](fpga_revision/verification/vivado/README.md).

## Tools

Verilog, Xilinx Vivado, Icarus Verilog and XDC timing constraints.
