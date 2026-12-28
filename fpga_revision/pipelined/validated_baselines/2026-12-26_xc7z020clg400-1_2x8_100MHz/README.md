# Pipelined FPGA baseline — 2 engines × 8 blocks, 100 MHz

## Run identification

- Vivado 2024.2 (Windows), reports dated 2026-12-26.
- Target part: `xc7z020clg400-1`; top: `fpga_pipelined_top`.
- Out-of-context (OOC), two engines and eight blocks per engine (2×8 configuration).
- Target clock: 10.000 ns (100 MHz), as recorded in [ooc.xdc](ooc.xdc).
- Archived RTL/configuration base: `e25d62f066b58da505443bd13736649ef062fa2d` from `fix/fpga-hardware-sharing`. This is the Git baseline retained alongside the supplied run artifacts; the reports do not contain a source commit hash that independently establishes the exact local checkout used for the Vivado run.

## Timing results

| Stage | Setup WNS (ns) | Hold WHS (ns) | Setup TNS (ns) | Hold THS (ns) |
|---|---:|---:|---:|---:|
| Synthesis | +4.889 | +0.256 | 0.000 | 0.000 |
| Placement | +1.592 | +0.147 | 0.000 | 0.000 |
| Routing | +0.198 | +0.125 | 0.000 | 0.000 |

All three reports show zero failing setup and hold endpoints under the supplied constraints. The routed design meets its OOC 100 MHz clock target. [Route status](route_status.rpt): 9,838 of 9,838 routable nets fully routed, zero routing errors. The routed critical setup path is routing-dominated (9.057 ns of routing delay vs. 0.456 ns of logic delay; a 545-load high-fanout net).

## Routed utilization and estimated power

| Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Slice LUTs | 7,361 | 53,200 | 13.84% |
| Slice registers | 3,711 | 106,400 | 3.49% |
| Slices | 2,251 | 13,300 | 16.92% |
| DSPs | 0 | 220 | 0.00% |
| Block RAM tiles | 0 | 140 | 0.00% |

Vivado's estimated on-chip power is **0.157 W**, comprising 0.054 W dynamic and 0.103 W device static. The power report indicates medium confidence and no simulation activity file. This is an estimate, not a measured board-power result.

## Scope and limitations

The reports establish timing closure for the constrained OOC implementation, not complete board-level timing signoff. The timing report lists 595 inputs and 290 outputs without I/O delay constraints, consistent with the clock-only OOC constraint supplied. Board-level I/O constraints, a final hardware bitstream, board testing, and functional equivalence are not established by these reports. No new synthesis or implementation was performed while archiving them. The original RTL, configuration, historical reports, and development history have been retained without changes.

## Original files and SHA-256

The nine supplied files are archived without modification, including their report headers. The SHA-256 digests below identify the supplied file bytes.

| File | SHA-256 |
|---|---|
| [ooc.xdc](ooc.xdc) | `23631270fc4b6dbd54cf42a726b8a93e9a91d9cdcfe4e908fff0108728145419` |
| [synth_timing.rpt](synth_timing.rpt) | `cb215171bb1b73f3e27fb981b56738bf9d06439cd9c9c346c576d6fee59ac264` |
| [synth_utilization.rpt](synth_utilization.rpt) | `8bfec432b2432259f4fa53151346e8046957a05e0d1afdf4c442b9563c630129` |
| [placed_timing.rpt](placed_timing.rpt) | `adf307074c44021d9d80f8084908a3f3c252b170faaada35b6cf5796d9a3582b` |
| [placed_utilization.rpt](placed_utilization.rpt) | `c00a3291802efb32639b56436ca4a0fbcaae7ce32542c0b1c2a5052e1c0eaa8c` |
| [routed_timing.rpt](routed_timing.rpt) | `d4542328cf23b453659a513b2dc60109f87288f723e5150c5fcf78578fcac848` |
| [routed_utilization.rpt](routed_utilization.rpt) | `af0054dc31859ef28605c6b149fd65669aefd3aefb6f093a1d889dd787853a07` |
| [estimated_power.rpt](estimated_power.rpt) | `7d35df98088cb675bbdd5541ad943dcce485364249d376112471dc42e2ca9fd6` |
| [route_status.rpt](route_status.rpt) | `d5e52351ea578aa8004a7680d901720b22d1539ca5c2f636875d402cf484fe33` |
