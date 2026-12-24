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
| [corrected/](corrected/) | December 2026 RTL reference revision and verification |

The original supporting files are organized by purpose:

- [Research manuscript](docs/manuscript/) — original co-authored manuscript.
- [Project review presentations](docs/project_reviews/) — first, second and final reviews.
- [Reference papers](references/) — original literature collection.
- [Archive](archive/) — administrative documents, unclassified files, presentation template and images.

## Further RTL verification — December 2026

The [RTL reference revision](corrected/README.md) passed [33,024 block comparisons](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/50462619996) using Icarus Verilog, covering all mask values, per-engine input variations and signed overflow behaviour.

Vivado synthesis, FPGA implementation and updated timing and power measurements for this revision remain pending.

## Tools

Verilog, Xilinx Vivado, Icarus Verilog and XDC timing constraints.
