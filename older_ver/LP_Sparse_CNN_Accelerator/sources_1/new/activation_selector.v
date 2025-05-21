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


/*module activation_selector (
    input wire clk,
    input wire reset,
    input wire [7:0] mask,          // 8-bit mask (1=non-zero weight)
    input wire [63:0] activations,   // 8x 8-bit activations
    //input wire sparsity_ge_50,       // 1=sparsity≥50%, 0=sparsity<50%
    output reg [31:0] selected_act,  // 4x 8-bit selected activations
    output reg done                  // Selection complete
);
    reg [7:0] remaining_mask;
    reg [1:0] cycle_count;
	// Calculate sparsity level internally
    wire sparsity_ge_50;
    function integer count_ones;
        input [7:0] mask;  // Assuming mask is 8-bit
        integer i, count;
        begin
            count = 0;
            for (i = 0; i < 8; i = i + 1) begin
                count = count + mask[i];
            end
            count_ones = count;
        end
    endfunction
    assign sparsity_ge_50 = (count_ones(mask) <= 4); // ≥50% sparsity when ≤4 non-zero weights
    wire [7:0] current_mask = (sparsity_ge_50 || cycle_count == 0) ? mask : remaining_mask;
    // Priority encoder with dynamic masking
    function [2:0] get_next_index;
        input [7:0] active_mask;
        integer i;
        begin
            get_next_index = 3'b0;
            begin: find_first_set_bit // Named block
                for (i=0; i<8; i=i+1) begin
                    if (active_mask[i]) begin
                        get_next_index = i[2:0];
                        disable find_first_set_bit; // Equivalent to break
                    end
                end
            end
        end
    endfunction
    wire [2:0] sel[0:3];
    assign sel[0] = get_next_index(current_mask);
    assign sel[1] = get_next_index(current_mask & ~(8'b1 << sel[0]));
    assign sel[2] = get_next_index(current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]));
    assign sel[3] = get_next_index(current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]) & ~(8'b1 << sel[2]));
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            cycle_count <= 0;
            done <= 0;
            remaining_mask <= 0;
        end else begin
            if (sparsity_ge_50) begin
                // Single cycle processing
                selected_act <= {activations[8*sel[3] +: 8], activations[8*sel[2] +: 8],
                               activations[8*sel[1] +: 8], activations[8*sel[0] +: 8]};
                done <= 1;
                cycle_count <= 0;
            end else begin
                if (cycle_count == 0) begin
                    // First cycle - process first 4 non-zero weights
                    selected_act[15:0] <= {activations[8*sel[1] +: 8], activations[8*sel[0] +: 8]};
                    remaining_mask <= current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]);
                    done <= 0;
                    cycle_count <= 1;
                end else begin
                    // Second cycle - process remaining weights
                    selected_act[31:16] <= {activations[8*sel[3] +: 8], activations[8*sel[2] +: 8]};
                    done <= 1;
                    cycle_count <= 0;
                end
            end
        end
    end
endmodule*/



/*module activation_selector (
    input wire clk,
    input wire reset,
    input wire [7:0] mask,          // 8-bit mask (1=non-zero weight)
    input wire [63:0] activations,   // 8x 8-bit activations
    input wire sparsity_ge_50,       // 1=sparsity≥50%, 0=sparsity<50%
    output reg [31:0] selected_act,  // 4x 8-bit selected activations
    output reg done                  // Selection complete
);
    // Unpack activations
    wire [7:0] act[0:7];
    assign act[0] = activations[7:0];
    assign act[1] = activations[15:8];
    assign act[2] = activations[23:16];
    assign act[3] = activations[31:24];
    assign act[4] = activations[39:32];
    assign act[5] = activations[47:40];
    assign act[6] = activations[55:48];
    assign act[7] = activations[63:56];
    // Cycle control for <50% sparsity
    reg cycle; // 0=first cycle, 1=second cycle
    reg [7:0] active_mask; // Current mask being processed
    // Priority encoder outputs (4x 3-bit select signals) //The current implementation may miss some cases (e.g., if sel[0] is invalid). A more robust priority encoder (e.g., using casez) is recommended.
    wire [2:0] sel[0:3];
    // Generate selection signals based on current mask
    assign sel[0] = active_mask[0] ? 3'b000 :
                   active_mask[1] ? 3'b001 :
                   active_mask[2] ? 3'b010 :
                   active_mask[3] ? 3'b011 :
                   active_mask[4] ? 3'b100 :
                   active_mask[5] ? 3'b101 :
                   active_mask[6] ? 3'b110 : 
                   active_mask[7] ? 3'b111 : 3'b000;
    assign sel[1] = (active_mask[1] && sel[0] != 3'b001) ? 3'b001 :
                   (active_mask[2] && sel[0] != 3'b010) ? 3'b010 :
                   (active_mask[3] && sel[0] != 3'b011) ? 3'b011 :
                   (active_mask[4] && sel[0] != 3'b100) ? 3'b100 :
                   (active_mask[5] && sel[0] != 3'b101) ? 3'b101 :
                   (active_mask[6] && sel[0] != 3'b110) ? 3'b110 :
                   (active_mask[7] && sel[0] != 3'b111) ? 3'b111 : 3'b000;
    assign sel[2] = (active_mask[2] && sel[0] != 3'b010 && sel[1] != 3'b010) ? 3'b010 :
                   (active_mask[3] && sel[0] != 3'b011 && sel[1] != 3'b011) ? 3'b011 :
                   (active_mask[4] && sel[0] != 3'b100 && sel[1] != 3'b100) ? 3'b100 :
                   (active_mask[5] && sel[0] != 3'b101 && sel[1] != 3'b101) ? 3'b101 :
                   (active_mask[6] && sel[0] != 3'b110 && sel[1] != 3'b110) ? 3'b110 :
                   (active_mask[7] && sel[0] != 3'b111 && sel[1] != 3'b111) ? 3'b111 : 3'b000;
    assign sel[3] = (active_mask[3] && sel[0] != 3'b011 && sel[1] != 3'b011 && sel[2] != 3'b011) ? 3'b011 :
                   (active_mask[4] && sel[0] != 3'b100 && sel[1] != 3'b100 && sel[2] != 3'b100) ? 3'b100 :
                   (active_mask[5] && sel[0] != 3'b101 && sel[1] != 3'b101 && sel[2] != 3'b101) ? 3'b101 :
                   (active_mask[6] && sel[0] != 3'b110 && sel[1] != 3'b110 && sel[2] != 3'b110) ? 3'b110 :
                   (active_mask[7] && sel[0] != 3'b111 && sel[1] != 3'b111 && sel[2] != 3'b111) ? 3'b111 : 3'b000;
    // MUX implementation
    always @(*) begin
        // Default outputs (X case)
        selected_act = 32'b0;
        // Process each selector
        if (sel[0][2:0] != 3'b000 || active_mask[sel[0]]) begin
            selected_act[7:0] = act[sel[0]];
        end
        if (sel[1][2:0] != 3'b000 || active_mask[sel[1]]) begin
            selected_act[15:8] = act[sel[1]];
        end
        if (sel[2][2:0] != 3'b000 || active_mask[sel[2]]) begin
            selected_act[23:16] = act[sel[2]];
        end
        if (sel[3][2:0] != 3'b000 || active_mask[sel[3]]) begin
            selected_act[31:24] = act[sel[3]];
        end
    end
    // Control logic
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            cycle <= 0;
            done <= 0;
            active_mask <= 0;
        end else begin
            if (sparsity_ge_50) begin
                // Single cycle processing
                active_mask <= mask;
                done <= 1;
                cycle <= 0;
            end else begin
                if (cycle == 0) begin
                    // First cycle - process first 4 non-zero weights
                    active_mask <= mask;
                    done <= 0;
                    cycle <= 1;
                end else begin
                    // Second cycle - process remaining weights
                    active_mask <= mask & ~(8'b00001111); // Example mask for cycle 2 //Masking for Low Sparsity: active_mask & ~(8'b00001111) (for second cycle) should be dynamically generated based on actual mask distribution. //It should dynamically track unprocessed activations (e.g., using a bitmask register).
                    done <= 1;
                    cycle <= 0;
                end
            end
        end
    end
endmodule
*/

/*
// Activation Selector Module
// Purpose: Selects activations based on weight sparsity mask, supporting both high (>=50%) and low (<50%) sparsity cases
module ActivationSelector (
    // Clock and reset signals
    input clk,                   // System clock
    input rst,                   // Active-high reset (resets all registers)
    
    // Input ports
    input [7:0] mask,           // 8-bit mask where 1=non-zero weight, 0=zero weight
    input [63:0] activations,    // 8 packed 8-bit activation values (total 64 bits)
    input sparsity_ge_50,       // 1=high sparsity (>=50% zeros), 0=low sparsity (<50% zeros)
    
    // Output ports
    output reg [31:0] selected_act, // Selected 4x8-bit activations (packed as 32 bits)
    output reg valid_out,       // Asserted when selected_act contains valid data
    output reg needs_second_cycle, // Asserted when <50% sparsity requires second processing cycle
    output reg [7:0] updated_mask // Updated mask showing remaining unprocessed weights
);

    // =============================================
    // Activation Unpacking
    // =============================================
    
    // Unpack 64-bit activations into 8 separate bytes
    wire [7:0] act [0:7];  // Array of 8 activation bytes
    
    // Split the 64-bit input into individual 8-bit activations:
    assign act[0] = activations[7:0];    // Activation byte 0 (LSB)
    assign act[1] = activations[15:8];   // Activation byte 1
    assign act[2] = activations[23:16];  // Activation byte 2
    assign act[3] = activations[31:24];  // Activation byte 3
    assign act[4] = activations[39:32];  // Activation byte 4
    assign act[5] = activations[47:40];  // Activation byte 5
    assign act[6] = activations[55:48];  // Activation byte 6
    assign act[7] = activations[63:56];  // Activation byte 7 (MSB)

    // =============================================
    // Sparsity Analysis
    // =============================================
    
    // Count number of non-zero weights (1s in mask)
    // This determines if we need two processing cycles
    wire [3:0] nonzero_count;  // 4-bit count (max 8)
    assign nonzero_count = 
        mask[0] + mask[1] + mask[2] + mask[3] +  // Count first 4 mask bits
        mask[4] + mask[5] + mask[6] + mask[7];    // Count last 4 mask bits

    // Determine if we need two processing cycles:
    // - Only when sparsity <50% (sparsity_ge_50=0)
    // - And when more than 4 non-zero weights exist
    wire need_two_cycles;
    assign need_two_cycles = (nonzero_count > 4) && !sparsity_ge_50;

    // =============================================
    // Selection Logic Generation
    // =============================================
    
    // Selection signals for the 4 output activations
    reg [2:0] sel [0:3];  // 4 selection signals (each 3 bits to select from 0-7)
    
    // Number of valid selection signals (0-4)
    reg [1:0] sel_count;
    
    // Mask tracking remaining unprocessed weights for second cycle
    reg [7:0] remaining_mask;

    // Combinational logic to generate selection signals
    always @(*) begin
        // Initialize counters and masks
        sel_count = 0;            // Start with 0 selections
        remaining_mask = mask;    // Start with full mask
        
        // Scan through all 8 mask bits
        for (int i = 0; i < 8; i = i + 1) begin
            // If weight is non-zero (mask=1) and we have room (<4 selections)
            if (mask[i] && sel_count < 4) begin
                // Store the position (0-7) of this non-zero weight
                sel[sel_count] = i[2:0];
                // Increment selection count
                sel_count = sel_count + 1;
                // Clear this bit in remaining mask (mark as processed)
                remaining_mask[i] = 1'b0;
            end
        end
    end

    // =============================================
    // Pipeline Registers
    // =============================================
    
    // Registered versions of selection signals
    reg [2:0] sel_reg [0:3];
    reg [1:0] sel_count_reg;
    reg need_two_cycles_reg;
    reg [7:0] remaining_mask_reg;

    // Sequential logic for pipeline registers
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            // Reset all registers
            sel_count_reg <= 0;
            need_two_cycles_reg <= 0;
            remaining_mask_reg <= 0;
            for (int i = 0; i < 4; i = i + 1) begin
                sel_reg[i] <= 0;
            end
        end else begin
            // Pass signals through pipeline registers
            sel_count_reg <= sel_count;
            need_two_cycles_reg <= need_two_cycles;
            remaining_mask_reg <= remaining_mask;
            // Register all 4 selection signals
            for (int i = 0; i < 4; i = i + 1) begin
                sel_reg[i] <= sel[i];
            end
        end
    end

    // =============================================
    // Activation Multiplexing
    // =============================================
    
    // Selected activation bytes (before packing)
    reg [7:0] selected_bytes [0:3];

    // Combinational multiplexer logic
    always @(*) begin
        // Process all 4 possible output slots
        for (int i = 0; i < 4; i = i + 1) begin
            // Only select activation if this slot has valid selection
            if (i < sel_count_reg) begin
                // 8:1 multiplexer for each slot
                case (sel_reg[i])
                    0: selected_bytes[i] = act[0];  // Select activation 0
                    1: selected_bytes[i] = act[1];  // Select activation 1
                    2: selected_bytes[i] = act[2];  // Select activation 2
                    3: selected_bytes[i] = act[3];  // Select activation 3
                    4: selected_bytes[i] = act[4];  // Select activation 4
                    5: selected_bytes[i] = act[5];  // Select activation 5
                    6: selected_bytes[i] = act[6];  // Select activation 6
                    7: selected_bytes[i] = act[7];  // Select activation 7
                    default: selected_bytes[i] = 8'b0; // Safety default
                endcase
            end else begin
                // No valid selection for this slot - output zero
                selected_bytes[i] = 8'b0;
            end
        end
    end

    // =============================================
    // Output Generation
    // =============================================
    
    // Sequential output logic
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            // Reset all outputs
            selected_act <= 0;
            valid_out <= 0;
            needs_second_cycle <= 0;
            updated_mask <= 0;
        end else begin
            // Pack selected bytes into 32-bit output (MSB first)
            selected_act <= {selected_bytes[3], selected_bytes[2], 
                           selected_bytes[1], selected_bytes[0]};
            
            // Valid when at least one activation was selected
            valid_out <= (sel_count_reg > 0);
            
            // Signal if second cycle needed (<50% sparsity case)
            needs_second_cycle <= need_two_cycles_reg;
            
            // Pass through remaining mask for second cycle
            updated_mask <= remaining_mask_reg;
        end
    end

endmodule*/