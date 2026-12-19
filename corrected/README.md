# Correctness-first FPGA reference revision

Original Vivado coursework and latest/ are preserved unchanged. This is an AI-assisted post-course reference implementation using the corrected ASIC arithmetic and streaming pipeline, adapted to the FPGA legacy input ordering (mask bits 39:32, weight bits 31:0). All engines accept input each clock; output valid is implicit after seven cycles (no valid port in the historical interface). Reset is asynchronously asserted. Eight active activation bytes reuse four signed weight bytes in ascending mask order; 19-bit accumulator wraps to the legacy 18-bit output width.

```sh
iverilog -g2012 -s tb_fpga -o /tmp/fpga corrected/core.v corrected/fpga_wrapper.v corrected/tb_fpga.sv
vvp /tmp/fpga
```

The original [ASIC correctness regression](https://github.com/Lakshana3/Sparse-CNN-Accelerator/actions/runs/50462266173) tested the same core arithmetic and pipeline before its module rename. The FPGA wrapper's [19 December Icarus regression](https://github.com/Lakshana3/optimized_fpga_v_low_power_cnn_accelerator/actions/runs/50462619996) passed 33,024 block checks on commit `3d75cc41b0c8a98ffcfab51d855d0545b0798005`, covering all mask values, distinct per-engine inputs and signed overflow behavior. The new core is not a claimed low-power optimized design; Vivado synthesis, FPGA implementation and timing/power measurements remain pending. Do not compile legacy and corrected sources together. Keep repository private until original materials and design claims are reviewed.
