# Follow-up area and control experiments

The first sweep identified a promising sign-corrected Booth compressor with a 13.3% reduction in full hierarchical estimated LCs (66,629 to 57,768), and 10.1% in flattened 1x8 estimates (4,115 to 3,698), with exhaustive products and full-array regression passed (GitHub Actions run 52240462431). These are Yosys estimates, not actual Vivado results.

This follow-up retains that compressor and evaluates an input-gated accumulator instead of a wide result mux:
- heap-acc: gate the partial sum operand (zero in the sparse case). Signed result is unchanged modulo 2^18.
- heap-local: heap-acc plus free-running intermediate stages, replicated engine-local final and partial tags, issue and second-group select registers. All tags and outputs retain original timing.

The prior pipelined RTL and first-sweep files are unchanged. Same tests and constraints; no DSP substitution or change to the number of lanes.

Run full synthesis first, then attempt route only if area permits:
```tcl
exec vivado -mode batch -source fpga_revision/area_followup/vivado_ooc.tcl -tclargs xc7z020clg400-1 16 8 heap-acc synth
```
Replace heap-acc with heap-local to compare; final arg route requests placement and routing. Results are isolated. No board-level timing claim.
