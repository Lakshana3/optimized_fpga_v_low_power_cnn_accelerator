`timescale 1ns/1ps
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
endmodule