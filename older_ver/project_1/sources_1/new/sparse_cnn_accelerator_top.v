`timescale 1ns/1ps

module sparse_cnn_accelerator_top (
    input wire clk,                  // System clock
    input wire reset,                // Active-high reset
    input wire [639:0] weight_mask,  // 16x (32b weight + 8b mask) = 640 bits
    input wire [511:0] activations,   // 8x 64b activations = 512 bits
    output wire [2303:0] results     // 16 engines x 8 blocks x 18b results = 2304 bits
);

    // =============================================
    // Engine and Block Declarations
    // =============================================
    
    // Weight and mask distribution
    wire [31:0] engine_weights [0:15];
    wire [7:0] engine_masks [0:15];
    
    // Activation distribution
    wire [63:0] block_activations [0:7];
    
    // Booth encoding
    wire [47:0] booth_encoded [0:15];
    
    // Selected activations
    wire [31:0] selected_act [0:15][0:7];
    wire selector_done [0:15][0:7];
    
    // Block results
    reg [17:0] block_results [0:15][0:7];
    reg [17:0] results_reg [0:15][0:7];

    // =============================================
    // Input Distribution Logic
    // =============================================
    
    // Distribute weights and masks to engines
    genvar eng;
    generate
        for (eng = 0; eng < 16; eng = eng + 1) begin : ENGINE_INPUTS
            assign engine_weights[eng] = weight_mask[40*eng +: 32];
            assign engine_masks[eng] = weight_mask[40*eng + 32 +: 8];
        end
    endgenerate
    
    // Distribute activations to block positions
    genvar blk_pos;
    generate
        for (blk_pos = 0; blk_pos < 8; blk_pos = blk_pos + 1) begin : ACTIVATION_DIST
            assign block_activations[blk_pos] = activations[64*blk_pos +: 64];
        end
    endgenerate

    // =============================================
    // Engine and Block Instantiation
    // =============================================
    
    generate
        for (eng = 0; eng < 16; eng = eng + 1) begin : ENGINES
            // Booth Pre-Encoder per engine
            booth_pre_encoder encoder_inst (
                .clk(clk),
                .reset(reset),
                .weight(engine_weights[eng]),
                .booth_encoded(booth_encoded[eng])
            );
            
            // 8 Blocks per engine
            for (blk_pos = 0; blk_pos < 8; blk_pos = blk_pos + 1) begin : BLOCKS
                // Temporary wires for MAC outputs
                wire [17:0] block_result_wire;
                
                // Activation Selector
                activation_selector act_selector (
                    .clk(clk),
                    .reset(reset),
                    .mask(engine_masks[eng]),
                    .activations(block_activations[blk_pos]),
                    .selected_act(selected_act[eng][blk_pos]),
                    .done(selector_done[eng][blk_pos])
                );
                
                // Block MAC Unit
                block_mac_unit mac_block (
                    .booth_encoded(booth_encoded[eng]),
                    .selected_act(selected_act[eng][blk_pos]),
                    .block_result(block_result_wire)
                );
                
                // Register block results
                always @(posedge clk or posedge reset) begin
                    if (reset) begin
                        //block_results[eng][blk_pos] <= 18'b0;
                        results_reg[eng][blk_pos] <= 18'b0;
                    end else if (selector_done[eng][blk_pos]) begin
                        block_results[eng][blk_pos] <= block_result_wire;
                        results_reg[eng][blk_pos] <= block_result_wire;
                    end
                end
            end
        end
    endgenerate

    // =============================================
    // Output Logic
    // =============================================
    
    // Flatten the results into a single output vector
    genvar out_eng, out_blk;
    generate
        for (out_eng = 0; out_eng < 16; out_eng = out_eng + 1) begin : OUTPUT_ENGINES
            for (out_blk = 0; out_blk < 8; out_blk = out_blk + 1) begin : OUTPUT_BLOCKS
                assign results[144*out_eng + 18*out_blk +: 18] = results_reg[out_eng][out_blk];
            end
        end
    endgenerate

endmodule