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


/*
`timescale 1ns/1ps

module sparse_cnn_accelerator_top (
    input wire clk,
    input wire reset,
    input wire [639:0] weight_mask,  // 16x (32b weight + 8b mask)
    input wire [511:0] activations,   // 8x 64b activations
    output reg [2303:0] results      // 16x8x18b results (registered)
);

    // =============================================
    // Signal Declarations with Clock/Reset
    // =============================================
    reg [639:0] weight_mask_reg;
    reg [511:0] activations_reg;
    
    // Engine signals
    wire [31:0] engine_weights [0:15];
    wire [7:0] engine_masks [0:15];
    wire [63:0] block_activations [0:7];
    wire [47:0] booth_encoded [0:15];
    
    // Block signals with clock/reset
    wire [31:0] selected_act [0:15][0:7];
    wire selector_done [0:15][0:7];
    wire [17:0] block_result [0:15][0:7];
    
    // Pipeline control
    reg stage1_valid, stage2_valid;

    // =============================================
    // Stage 1: Input Registration (with reset)
    // =============================================
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            weight_mask_reg <= 640'b0;
            activations_reg <= 512'b0;
            stage1_valid <= 1'b0;
        end else begin
            weight_mask_reg <= weight_mask;
            activations_reg <= activations;
            stage1_valid <= 1'b1;
        end
    end

    // =============================================
    // Stage 2: Weight Encoding (with clock/reset)
    // =============================================
    generate
        genvar eng, blk;
        
        // Distribute weights and masks to engines
        for (eng = 0; eng < 16; eng = eng + 1) begin : ENGINE_INPUTS
            assign engine_weights[eng] = weight_mask_reg[40*eng +: 32];
            assign engine_masks[eng] = weight_mask_reg[40*eng + 32 +: 8];
            
            // Booth encoder with clock/reset
            booth_pre_encoder encoder_inst (
                .clk(clk),
                .reset(reset),  // Added reset
                .weight(engine_weights[eng]),
                .booth_encoded(booth_encoded[eng])
            );
        end
        
        // Distribute activations to block positions
        for (blk = 0; blk < 8; blk = blk + 1) begin : ACTIVATION_DIST
            assign block_activations[blk] = activations_reg[64*blk +: 64];
        end
    endgenerate

    // Pipeline stage 2 registration
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            stage2_valid <= 1'b0;
        end else begin
            stage2_valid <= stage1_valid;
        end
    end

    // =============================================
    // Stage 3: MAC Computation (all with clock/reset)
    // =============================================
    generate
        for (genvar e = 0; e < 16; e = e + 1) begin : ENGINES
            for (genvar b = 0; b < 8; b = b + 1) begin : BLOCKS
                // Activation selector with clock/reset
                activation_selector selector_inst (
                    .clk(clk),
                    .reset(reset),
                    .mask(engine_masks[e]),
                    .activations(block_activations[b]),
                    .selected_act(selected_act[e][b]),
                    .done(selector_done[e][b])
                );
                
                // Block MAC unit with clock/reset
                block_mac_unit mac_block (
                    .clk(clk),       // Added clock
                    .reset(reset),    // Added reset
                    .booth_encoded(booth_encoded[e]),
                    .selected_act(selected_act[e][b]),
                    .block_result(block_result[e][b])
                );
            end
        end
    endgenerate

    // =============================================
    // Output Stage (registered with clock/reset)
    // =============================================
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            results <= 2304'b0;
        end else if (stage2_valid) begin
            for (int e = 0; e < 16; e = e + 1) begin
                for (int b = 0; b < 8; b = b + 1) begin
                    if (selector_done[e][b]) begin
                        results[144*e + 18*b +: 18] <= block_result[e][b];
                    end
                end
            end
        end
    end

endmodule
*/