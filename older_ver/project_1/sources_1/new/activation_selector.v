`timescale 1ns/1ps  // Added time unit/precision
module activation_selector (
    input wire clk,                // System clock
    input wire reset,              // Active-high reset
    input wire [7:0] mask,         // Bitmask of non-zero weights (1=non-zero)
    input wire [63:0] activations,  // 8 input activations (8x8 bits = 64 bits total)
    output reg [31:0] selected_act, // 4 selected activations (4x8 bits = 32 bits)
    output reg done                 // Asserted when selection is complete
);
    // Internal Registers and Wires
    reg [7:0] remaining_mask;      // Stores remaining activations after 1st cycle
    reg cycle_count;               // 0=first cycle, 1=second cycle (<50% sparsity)
    wire sparsity_ge_50;           // High when sparsity ≥50%
    // Sparsity Calculation (Count # of non-zero weights)
    reg [3:0] count;               // Count of non-zero weights (0-8) (1s in mask)
    integer i;                     // Loop counter
    always @(*) begin
        count = 4'b0;              // Initialize counter
        for (i = 0; i < 8; i = i + 1) begin
            if (mask[i]) count = count + 1;  // Increment for each non-zero weight
        end
    end
    // Sparsity ≥50% when ≤4 non-zero weights (since 4/8 = 50%)
    assign sparsity_ge_50 = (count <= 4); 
    // Priority Encoder Function
    // Finds first set bit in mask (LSB has highest priority)
    // Returns 3-bit index of first set bit (0-7)
    function [2:0] get_next_index;
        input [7:0] active_mask;   // Input mask to scan
        integer i;                 // Loop counter
        reg found;                 // Early termination flag
        begin
            get_next_index = 3'b0; // Default return (index 0)
            found = 0;             // Not found yet
            // Scan from bit 0 to 7
            for (i = 0; i < 8; i = i + 1) begin
                // If bit is set and we haven't found one yet
                if (active_mask[i] && !found) begin
                    get_next_index = i;  // Return current index
                    found = 1;           // Mark as found to exit early
                end
            end
        end
    endfunction
    // Generate 4 Selection Indices
    // Finds positions of first 4 non-zero weights in current mask
    wire [2:0] sel[0:3];           // Selection indices (0-7)
	wire [7:0] current_mask = (sparsity_ge_50 || !cycle_count) ? mask : remaining_mask;
    // First non-zero weight position
    assign sel[0] = get_next_index(current_mask);
    // Second non-zero (mask out first found)
    assign sel[1] = get_next_index(current_mask & ~(8'b1 << sel[0]));
    // Third non-zero (mask out first two)
    assign sel[2] = get_next_index(current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]));
    // Fourth non-zero (mask out first three)
    assign sel[3] = get_next_index(current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]) & ~(8'b1 << sel[2]));
    // Main Selection Logic
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            // Synchronous reset
            selected_act <= 32'b0;    // Clear outputs
            done <= 1'b0;             // Not done
            cycle_count <= 2'b0;      // Reset cycle counter
            remaining_mask <= 8'b0;    // Clear remaining mask
        end else begin
            if (sparsity_ge_50) begin
                // Single-Cycle Mode (≥50% sparsity) - order: [sel3][sel2][sel1][sel0]
                // Select all 4 activations in one cycle (may include zeros)
                selected_act <= { // 4x 8-bit selected activations (or 0 if mask bit not set)
                    // If mask bit is set, select activation, else 0
                    (current_mask[sel[3]] ? activations[8*sel[3] +: 8] : 8'b0),
                    (current_mask[sel[2]] ? activations[8*sel[2] +: 8] : 8'b0),
                    (current_mask[sel[1]] ? activations[8*sel[1] +: 8] : 8'b0),
                    (current_mask[sel[0]] ? activations[8*sel[0] +: 8] : 8'b0)
                };
                done <= 1'b1;         // Operation complete
            end else begin
                // Two-Cycle Mode (<50% sparsity)
                // Select 4 activations per cycle (total 8 activations) Same 32-bit output port used for both cycles
                if (!cycle_count) begin
                    // CYCLE 1: Process first 4 activations
                    selected_act <= {
                        (mask[sel[3]] ? activations[8*sel[3] +: 8] : 8'b0),
                        (mask[sel[2]] ? activations[8*sel[2] +: 8] : 8'b0),
                        (mask[sel[1]] ? activations[8*sel[1] +: 8] : 8'b0),
                        (mask[sel[0]] ? activations[8*sel[0] +: 8] : 8'b0)
                    };
                    // Update mask for cycle 2 (remove processed bits)
                    remaining_mask <= mask & ~(8'b1 << sel[0]) & 
                                     ~(8'b1 << sel[1]) & 
                                     ~(8'b1 << sel[2]) & 
                                     ~(8'b1 << sel[3]);
                    done <= 1'b0;     // Not done yet
                    cycle_count <= 1'b1; // Advance to cycle 2
                end else begin
                    // CYCLE 2: Process remaining activations
                    // (Overwrites same 32-bit output register)
                    selected_act <= {
                        (remaining_mask[sel[3]] ? activations[8*sel[3] +: 8] : 8'b0),
                        (remaining_mask[sel[2]] ? activations[8*sel[2] +: 8] : 8'b0),
                        (remaining_mask[sel[1]] ? activations[8*sel[1] +: 8] : 8'b0),
                        (remaining_mask[sel[0]] ? activations[8*sel[0] +: 8] : 8'b0)
                    };
                    done <= 1'b1;     // Operation complete
                    cycle_count <= 1'b0; // Reset for next operation
                end
            end
        end
    end
endmodule