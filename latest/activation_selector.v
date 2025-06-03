`timescale 1ns/1ps

module activation_selector (
    input wire clk,
    input wire reset,
    input wire [7:0] mask,          // Which activations are valid
    input wire [63:0] activations,  // 8 × 8-bit activations
    output reg [31:0] selected_act, // 4 × 8b // 4 selected activations
    output reg done                 // Indicates valid output
);
    // Synchronized reset
    (* async_reg = "true" *) reg reset_sync1, reset_sync2;
    always @(posedge clk) begin
        reset_sync1 <= reset;
        reset_sync2 <= reset_sync1;
    end
    
    // Pipeline registers
    reg [7:0] mask_reg;
    reg [63:0] activations_reg;
    always @(posedge clk) begin
        mask_reg <= mask;
        activations_reg <= activations;
    end
    
    // Population count with proper width
    // Count how many activations are valid (sparsity check)
    wire [4:0] count = mask_reg[0] + mask_reg[1] + mask_reg[2] + mask_reg[3] + 
                       mask_reg[4] + mask_reg[5] + mask_reg[6] + mask_reg[7];
    
    // Two-cycle mode for <50% sparsity
    wire sparsity_ge_50 = (count <= 4); // If sparsity is ≥50%, use 1 cycle
    reg cycle_count;                    // Tracks first/second cycle
    reg [7:0] remaining_mask;           // Remaining activations for next cycle
    
    // Priority encoder to get the next 1 in the mask
    //checks LSB-first (bit 0 highest priority)
    function [2:0] get_next_index;
        input [7:0] active_mask;
        begin
            casez (active_mask)
                8'b???????1: get_next_index = 3'd0;
                8'b??????10: get_next_index = 3'd1;
                8'b?????100: get_next_index = 3'd2;
                8'b????1000: get_next_index = 3'd3;
                8'b???10000: get_next_index = 3'd4;
                8'b??100000: get_next_index = 3'd5;
                8'b?1000000: get_next_index = 3'd6;
                8'b10000000: get_next_index = 3'd7;
                default:     get_next_index = 3'd0;
            endcase
        end
    endfunction
    /*// MSB-first indexing (bit 7 → highest activation) // scans MSB-first
    function [2:0] get_next_index;
        input [7:0] active_mask;
        begin
            casez (active_mask)
                8'b1???????: get_next_index = 3'd7;
                8'b01??????: get_next_index = 3'd6;
                8'b001?????: get_next_index = 3'd5;
                8'b0001????: get_next_index = 3'd4;
                8'b00001???: get_next_index = 3'd3;
                8'b000001??: get_next_index = 3'd2;
                8'b0000001?: get_next_index = 3'd1;
                8'b00000001: get_next_index = 3'd0;
                default:     get_next_index = 3'd0;
            endcase
        end
    endfunction*/
    
    // Current mask selection
    wire [7:0] current_mask = (sparsity_ge_50 || !cycle_count) ? mask_reg : remaining_mask;
    
    // Get top 4 valid activation indicesGet 4 indices in parallel
    wire [2:0] sel0 = get_next_index(current_mask);
    wire [2:0] sel1 = get_next_index(current_mask & ~(8'b1 << sel0));
    wire [2:0] sel2 = get_next_index(current_mask & ~(8'b1 << sel0) & ~(8'b1 << sel1));
    wire [2:0] sel3 = get_next_index(current_mask & ~(8'b1 << sel0) & ~(8'b1 << sel1) & ~(8'b1 << sel2));
    
    // Activation selection from indices
    wire [7:0] act0 = activations_reg[sel0*8 +: 8];
    wire [7:0] act1 = activations_reg[sel1*8 +: 8];
    wire [7:0] act2 = activations_reg[sel2*8 +: 8];
    wire [7:0] act3 = activations_reg[sel3*8 +: 8];
    
    // Output pipeline stage
    reg [31:0] selected_act_reg;
    reg done_reg;
    
    // Pipeline stage
    always @(posedge clk) begin
        if (reset_sync2) begin
            selected_act <= 32'b0;
            done <= 1'b0;
            cycle_count <= 1'b0;
            remaining_mask <= 8'b0;
            selected_act_reg <= 32'b0;
            done_reg <= 1'b0;
        end else begin
            // Main logic remains the same
            if (sparsity_ge_50) begin
                // Debug output
                $display("Mask: %b, Selected Act: %h", current_mask, {act3, act2, act1, act0});
                // Single-cycle mode // One cycle enough for sparse inputs
                selected_act_reg <= {current_mask[sel3] ? act3 : 8'b0,
                                   current_mask[sel2] ? act2 : 8'b0,
                                   current_mask[sel1] ? act1 : 8'b0,
                                   current_mask[sel0] ? act0 : 8'b0};
                done_reg <= 1'b1;
                cycle_count <= 1'b0;    
            end else begin
                // Two-cycle mode for dense input
                if (!cycle_count) begin
                    // First cycle
                    selected_act_reg <= {mask_reg[sel3] ? act3 : 8'b0,
                                       mask_reg[sel2] ? act2 : 8'b0,
                                       mask_reg[sel1] ? act1 : 8'b0,
                                       mask_reg[sel0] ? act0 : 8'b0};
                    remaining_mask <= mask_reg & ~(8'b1 << sel0) & 
                                    ~(8'b1 << sel1) & 
                                    ~(8'b1 << sel2) & 
                                    ~(8'b1 << sel3);
                    done_reg <= 1'b0;
                    cycle_count <= 1'b1;
                end else begin
                    // Second cycle
                    selected_act_reg <= {remaining_mask[sel3] ? act3 : 8'b0,
                                       remaining_mask[sel2] ? act2 : 8'b0,
                                       remaining_mask[sel1] ? act1 : 8'b0,
                                       remaining_mask[sel0] ? act0 : 8'b0};
                    done_reg <= 1'b1;
                    cycle_count <= 1'b0;
                end
            end
            
            // Final output stage
            selected_act <= selected_act_reg;
            done <= done_reg;
        end
    end
endmodule


/*`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module activation_selector (
    input wire clk,
    input wire reset,
    input wire [7:0] mask,
    input wire [63:0] activations,
    output reg [31:0] selected_act,
    output reg done
);

    // Use Xilinx-specific attributes for better implementation
    (* use_dsp48 = "no" *)
    reg [7:0] remaining_mask;
    reg cycle_count;
    
    // Population count using Xilinx-optimized approach
    wire [3:0] count = mask[0] + mask[1] + mask[2] + mask[3] + 
                       mask[4] + mask[5] + mask[6] + mask[7];
    
    wire sparsity_ge_50 = (count <= 4);
    
    // Priority encoder using case statement for better LUT utilization
    function [2:0] get_next_index;
        input [7:0] active_mask;
        begin
            casez (active_mask)
                8'b???????1: get_next_index = 3'd0;
                8'b??????10: get_next_index = 3'd1;
                8'b?????100: get_next_index = 3'd2;
                8'b????1000: get_next_index = 3'd3;
                8'b???10000: get_next_index = 3'd4;
                8'b??100000: get_next_index = 3'd5;
                8'b?1000000: get_next_index = 3'd6;
                8'b10000000: get_next_index = 3'd7;
                default:     get_next_index = 3'd0;
            endcase
        end
    endfunction
    
    wire [7:0] current_mask = (sparsity_ge_50 || !cycle_count) ? mask : remaining_mask;
    
    // Get indices in parallel
    wire [2:0] sel0 = get_next_index(current_mask);
    wire [2:0] sel1 = get_next_index(current_mask & ~(8'b1 << sel0));
    wire [2:0] sel2 = get_next_index(current_mask & ~(8'b1 << sel0) & ~(8'b1 << sel1));
    wire [2:0] sel3 = get_next_index(current_mask & ~(8'b1 << sel0) & ~(8'b1 << sel1) & ~(8'b1 << sel2));
    
    // Activation selection multiplexers
    wire [7:0] act0 = activations[8*sel0 +: 8];
    wire [7:0] act1 = activations[8*sel1 +: 8];
    wire [7:0] act2 = activations[8*sel2 +: 8];
    wire [7:0] act3 = activations[8*sel3 +: 8];
    
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            selected_act <= 32'b0;
            done <= 1'b0;
            cycle_count <= 1'b0;
            remaining_mask <= 8'b0;
        end else begin
            if (sparsity_ge_50) begin
                // Single-cycle mode
                selected_act <= {current_mask[sel3] ? act3 : 8'b0,
                                current_mask[sel2] ? act2 : 8'b0,
                                current_mask[sel1] ? act1 : 8'b0,
                                current_mask[sel0] ? act0 : 8'b0};
                done <= 1'b1;
                cycle_count <= 1'b0;
            end else begin
                // Two-cycle mode
                if (!cycle_count) begin
                    // First cycle
                    selected_act <= {mask[sel3] ? act3 : 8'b0,
                                    mask[sel2] ? act2 : 8'b0,
                                    mask[sel1] ? act1 : 8'b0,
                                    mask[sel0] ? act0 : 8'b0};
                    remaining_mask <= mask & ~(8'b1 << sel0) & 
                                     ~(8'b1 << sel1) & 
                                     ~(8'b1 << sel2) & 
                                     ~(8'b1 << sel3);
                    done <= 1'b0;
                    cycle_count <= 1'b1;
                end else begin
                    // Second cycle
                    selected_act <= {remaining_mask[sel3] ? act3 : 8'b0,
                                    remaining_mask[sel2] ? act2 : 8'b0,
                                    remaining_mask[sel1] ? act1 : 8'b0,
                                    remaining_mask[sel0] ? act0 : 8'b0};
                    done <= 1'b1;
                    cycle_count <= 1'b0;
                end
            end
        end
    end
endmodule*/