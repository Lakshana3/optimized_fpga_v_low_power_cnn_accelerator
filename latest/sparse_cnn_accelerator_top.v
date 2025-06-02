`timescale 1ns/1ps
//   Top-level module for a sparse CNN accelerator. It instantiates 16 processing
//   engines, each with 8 MAC units (blocks), supporting sparse weights and dense
//   activations. Weights are encoded with Booth encoding before MAC computation.
module sparse_cnn_accelerator_top (
    input wire clk,                     // System clock
    input wire reset,                   // Synchronous reset
    input wire [639:0] weight_mask,     // 16 engines × (32b weight + 8b mask) = 40b × 16 = 640b
    input wire [511:0] activations,     // 8 blocks × 64b activations = 512b
    output wire [2303:0] results        // 16 engines × 8 blocks × 18b results = 2304b
);

    // Synchronized reset
    (* async_reg = "true" *) reg reset_sync1, reset_sync2;
    always @(posedge clk) begin
        reset_sync1 <= reset;
        reset_sync2 <= reset_sync1;
    end
    
    // Input pipeline stage
    reg [639:0] weight_mask_reg;
    reg [511:0] activations_reg;
    always @(posedge clk) begin
        if (reset_sync2) begin
            weight_mask_reg <= 640'b0;
            activations_reg <= 512'b0;
        end else begin
            weight_mask_reg <= weight_mask;
            activations_reg <= activations;
        end
    end

    // Engine instances (16 total)
    // Internal results wires: 2D array [engine][block] of 18-bit results
    wire [17:0] block_results [0:15][0:7]; 
    
    // Generate 16 engines, each with 8 Block_MACs
    genvar eng, blk;
    generate
        for (eng = 0; eng < 16; eng = eng + 1) begin : engine_gen
            // Extract weight (32b) and mask (8b) for current engine
            wire [31:0] engine_weight = weight_mask_reg[eng*40 +: 32];
            wire [7:0] engine_mask = weight_mask_reg[eng*40 + 32 +: 8];
            
            // Booth pre-encoder for this engine
            wire [47:0] booth_encoded;
            booth_pre_encoder encoder_inst (
                .clk(clk),
                .reset(reset_sync2),
                .weight(engine_weight),
                .booth_encoded(booth_encoded)
            );
            
            // Registered booth encoded output
            reg [47:0] booth_encoded_reg;
            always @(posedge clk) begin
                if (reset_sync2)
                    booth_encoded_reg <= 48'b0;
                else
                    booth_encoded_reg <= booth_encoded;
            end
            
            // Generate 8 blocks per engine
            for (blk = 0; blk < 8; blk = blk + 1) begin : block_gen
                // Each block gets same mask and booth_encoded weight
                // Each block gets its own 64b activation slice
                wire [63:0] block_activations = activations_reg[blk*64 +: 64];
                // Output register
                reg [17:0] result_reg;
                // Multiply-accumulate block with sparsity mask and Booth-encoded weight
                block_mac_unit block_inst (
                    .clk(clk),
                    .reset(reset_sync2),
                    .mask(engine_mask),
                    .booth_encoded(booth_encoded_reg),
                    .activations(block_activations),
                    .result(block_results[eng][blk])
                );
                // Assign output to corresponding position in flattened results
                // Connect to output
                // Output pipeline stage
                always @(posedge clk) begin
                    if (reset_sync2)
                        result_reg <= 18'b0;
                    else
                        result_reg <= block_results[eng][blk];
                end
                assign results[(eng*8 + blk)*18 +: 18] = result_reg;
            end
        end
    endgenerate
endmodule

/*`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module sparse_cnn_accelerator_top (
    input wire clk,
    input wire reset,
    input wire [639:0] weight_mask,  // 16 engines × (32b weight + 8b mask)
    input wire [511:0] activations,  // 8 blocks × 64b activations
    output wire [2303:0] results     // 16 engines × 8 blocks × 18b results
);

    // Engine-level signals - explicitly declared for all 16 engines
    wire [47:0] booth_encoded [0:15];
    wire [31:0] selected_act [0:15];
    
    // Block results for all 16 engines (8 blocks each) - only using [17:0] bits
    wire [17:0] block_result0_0, block_result0_1, block_result0_2, block_result0_3,
                block_result0_4, block_result0_5, block_result0_6, block_result0_7;
    wire [17:0] block_result1_0, block_result1_1, block_result1_2, block_result1_3,
                block_result1_4, block_result1_5, block_result1_6, block_result1_7;
    wire [17:0] block_result2_0, block_result2_1, block_result2_2, block_result2_3,
                block_result2_4, block_result2_5, block_result2_6, block_result2_7;
    wire [17:0] block_result3_0, block_result3_1, block_result3_2, block_result3_3,
                block_result3_4, block_result3_5, block_result3_6, block_result3_7;
    wire [17:0] block_result4_0, block_result4_1, block_result4_2, block_result4_3,
                block_result4_4, block_result4_5, block_result4_6, block_result4_7;
    wire [17:0] block_result5_0, block_result5_1, block_result5_2, block_result5_3,
                block_result5_4, block_result5_5, block_result5_6, block_result5_7;
    wire [17:0] block_result6_0, block_result6_1, block_result6_2, block_result6_3,
                block_result6_4, block_result6_5, block_result6_6, block_result6_7;
    wire [17:0] block_result7_0, block_result7_1, block_result7_2, block_result7_3,
                block_result7_4, block_result7_5, block_result7_6, block_result7_7;
    wire [17:0] block_result8_0, block_result8_1, block_result8_2, block_result8_3,
                block_result8_4, block_result8_5, block_result8_6, block_result8_7;
    wire [17:0] block_result9_0, block_result9_1, block_result9_2, block_result9_3,
                block_result9_4, block_result9_5, block_result9_6, block_result9_7;
    wire [17:0] block_result10_0, block_result10_1, block_result10_2, block_result10_3,
                block_result10_4, block_result10_5, block_result10_6, block_result10_7;
    wire [17:0] block_result11_0, block_result11_1, block_result11_2, block_result11_3,
                block_result11_4, block_result11_5, block_result11_6, block_result11_7;
    wire [17:0] block_result12_0, block_result12_1, block_result12_2, block_result12_3,
                block_result12_4, block_result12_5, block_result12_6, block_result12_7;
    wire [17:0] block_result13_0, block_result13_1, block_result13_2, block_result13_3,
                block_result13_4, block_result13_5, block_result13_6, block_result13_7;
    wire [17:0] block_result14_0, block_result14_1, block_result14_2, block_result14_3,
                block_result14_4, block_result14_5, block_result14_6, block_result14_7;
    wire [17:0] block_result15_0, block_result15_1, block_result15_2, block_result15_3,
                block_result15_4, block_result15_5, block_result15_6, block_result15_7;

    // Instantiate all 16 engines explicitly
    engine engine0 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[39:0]),
        .activations(activations),
        .booth_encoded(booth_encoded[0]),
        .selected_act(selected_act[0]),
        .block_result0(block_result0_0),
        .block_result1(block_result0_1),
        .block_result2(block_result0_2),
        .block_result3(block_result0_3),
        .block_result4(block_result0_4),
        .block_result5(block_result0_5),
        .block_result6(block_result0_6),
        .block_result7(block_result0_7)
    );
    
    engine engine1 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[79:40]),
        .activations(activations),
        .booth_encoded(booth_encoded[1]),
        .selected_act(selected_act[1]),
        .block_result0(block_result1_0),
        .block_result1(block_result1_1),
        .block_result2(block_result1_2),
        .block_result3(block_result1_3),
        .block_result4(block_result1_4),
        .block_result5(block_result1_5),
        .block_result6(block_result1_6),
        .block_result7(block_result1_7)
    );
    
    engine engine2 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[119:80]),
        .activations(activations),
        .booth_encoded(booth_encoded[2]),
        .selected_act(selected_act[2]),
        .block_result0(block_result2_0),
        .block_result1(block_result2_1),
        .block_result2(block_result2_2),
        .block_result3(block_result2_3),
        .block_result4(block_result2_4),
        .block_result5(block_result2_5),
        .block_result6(block_result2_6),
        .block_result7(block_result2_7)
    );
    
    // Engine 3
    engine engine3 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[159:120]),
        .activations(activations),
        .booth_encoded(booth_encoded[3]),
        .selected_act(selected_act[3]),
        .block_result0(block_result3_0),
        .block_result1(block_result3_1),
        .block_result2(block_result3_2),
        .block_result3(block_result3_3),
        .block_result4(block_result3_4),
        .block_result5(block_result3_5),
        .block_result6(block_result3_6),
        .block_result7(block_result3_7)
    );
    
    // Engine 4
    engine engine4 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[199:160]),
        .activations(activations),
        .booth_encoded(booth_encoded[4]),
        .selected_act(selected_act[4]),
        .block_result0(block_result4_0),
        .block_result1(block_result4_1),
        .block_result2(block_result4_2),
        .block_result3(block_result4_3),
        .block_result4(block_result4_4),
        .block_result5(block_result4_5),
        .block_result6(block_result4_6),
        .block_result7(block_result4_7)
    );
    
    // Engine 5
    engine engine5 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[239:200]),
        .activations(activations),
        .booth_encoded(booth_encoded[5]),
        .selected_act(selected_act[5]),
        .block_result0(block_result5_0),
        .block_result1(block_result5_1),
        .block_result2(block_result5_2),
        .block_result3(block_result5_3),
        .block_result4(block_result5_4),
        .block_result5(block_result5_5),
        .block_result6(block_result5_6),
        .block_result7(block_result5_7)
    );
    
    // Engine 6
    engine engine6 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[279:240]),
        .activations(activations),
        .booth_encoded(booth_encoded[6]),
        .selected_act(selected_act[6]),
        .block_result0(block_result6_0),
        .block_result1(block_result6_1),
        .block_result2(block_result6_2),
        .block_result3(block_result6_3),
        .block_result4(block_result6_4),
        .block_result5(block_result6_5),
        .block_result6(block_result6_6),
        .block_result7(block_result6_7)
    );
    
    // Engine 7
    engine engine7 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[319:280]),
        .activations(activations),
        .booth_encoded(booth_encoded[7]),
        .selected_act(selected_act[7]),
        .block_result0(block_result7_0),
        .block_result1(block_result7_1),
        .block_result2(block_result7_2),
        .block_result3(block_result7_3),
        .block_result4(block_result7_4),
        .block_result5(block_result7_5),
        .block_result6(block_result7_6),
        .block_result7(block_result7_7)
    );
    
    // Engine 8
    engine engine8 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[359:320]),
        .activations(activations),
        .booth_encoded(booth_encoded[8]),
        .selected_act(selected_act[8]),
        .block_result0(block_result8_0),
        .block_result1(block_result8_1),
        .block_result2(block_result8_2),
        .block_result3(block_result8_3),
        .block_result4(block_result8_4),
        .block_result5(block_result8_5),
        .block_result6(block_result8_6),
        .block_result7(block_result8_7)
    );
    
    // Engine 9
    engine engine9 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[399:360]),
        .activations(activations),
        .booth_encoded(booth_encoded[9]),
        .selected_act(selected_act[9]),
        .block_result0(block_result9_0),
        .block_result1(block_result9_1),
        .block_result2(block_result9_2),
        .block_result3(block_result9_3),
        .block_result4(block_result9_4),
        .block_result5(block_result9_5),
        .block_result6(block_result9_6),
        .block_result7(block_result9_7)
    );
    
    // Engine 10
    engine engine10 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[439:400]),
        .activations(activations),
        .booth_encoded(booth_encoded[10]),
        .selected_act(selected_act[10]),
        .block_result0(block_result10_0),
        .block_result1(block_result10_1),
        .block_result2(block_result10_2),
        .block_result3(block_result10_3),
        .block_result4(block_result10_4),
        .block_result5(block_result10_5),
        .block_result6(block_result10_6),
        .block_result7(block_result10_7)
    );
    
    // Engine 11
    engine engine11 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[479:440]),
        .activations(activations),
        .booth_encoded(booth_encoded[11]),
        .selected_act(selected_act[11]),
        .block_result0(block_result11_0),
        .block_result1(block_result11_1),
        .block_result2(block_result11_2),
        .block_result3(block_result11_3),
        .block_result4(block_result11_4),
        .block_result5(block_result11_5),
        .block_result6(block_result11_6),
        .block_result7(block_result11_7)
    );
    
    // Engine 12
    engine engine12 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[519:480]),
        .activations(activations),
        .booth_encoded(booth_encoded[12]),
        .selected_act(selected_act[12]),
        .block_result0(block_result12_0),
        .block_result1(block_result12_1),
        .block_result2(block_result12_2),
        .block_result3(block_result12_3),
        .block_result4(block_result12_4),
        .block_result5(block_result12_5),
        .block_result6(block_result12_6),
        .block_result7(block_result12_7)
    );
    
    // Engine 13
    engine engine13 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[559:520]),
        .activations(activations),
        .booth_encoded(booth_encoded[13]),
        .selected_act(selected_act[13]),
        .block_result0(block_result13_0),
        .block_result1(block_result13_1),
        .block_result2(block_result13_2),
        .block_result3(block_result13_3),
        .block_result4(block_result13_4),
        .block_result5(block_result13_5),
        .block_result6(block_result13_6),
        .block_result7(block_result13_7)
    );
    
    // Engine 14
    engine engine14 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[599:560]),
        .activations(activations),
        .booth_encoded(booth_encoded[14]),
        .selected_act(selected_act[14]),
        .block_result0(block_result14_0),
        .block_result1(block_result14_1),
        .block_result2(block_result14_2),
        .block_result3(block_result14_3),
        .block_result4(block_result14_4),
        .block_result5(block_result14_5),
        .block_result6(block_result14_6),
        .block_result7(block_result14_7)
    );
    
    // Engine 15
    engine engine15 (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask[639:600]),
        .activations(activations),
        .booth_encoded(booth_encoded[15]),
        .selected_act(selected_act[15]),
        .block_result0(block_result15_0),
        .block_result1(block_result15_1),
        .block_result2(block_result15_2),
        .block_result3(block_result15_3),
        .block_result4(block_result15_4),
        .block_result5(block_result15_5),
        .block_result6(block_result15_6),
        .block_result7(block_result15_7)
    );
    
    // Concatenate all results into the output vector
    assign results = {
        // Engine 15
        block_result15_7[17:0], block_result15_6[17:0], block_result15_5[17:0], block_result15_4[17:0],
        block_result15_3[17:0], block_result15_2[17:0], block_result15_1[17:0], block_result15_0[17:0],
        // Engine 14
        block_result14_7[17:0], block_result14_6[17:0], block_result14_5[17:0], block_result14_4[17:0],
        block_result14_3[17:0], block_result14_2[17:0], block_result14_1[17:0], block_result14_0[17:0],
        // Engine 13
        block_result13_7[17:0], block_result13_6[17:0], block_result13_5[17:0], block_result13_4[17:0],
        block_result13_3[17:0], block_result13_2[17:0], block_result13_1[17:0], block_result13_0[17:0],
        // Engine 12
        block_result12_7[17:0], block_result12_6[17:0], block_result12_5[17:0], block_result12_4[17:0],
        block_result12_3[17:0], block_result12_2[17:0], block_result12_1[17:0], block_result12_0[17:0],
        // Engine 11
        block_result11_7[17:0], block_result11_6[17:0], block_result11_5[17:0], block_result11_4[17:0],
        block_result11_3[17:0], block_result11_2[17:0], block_result11_1[17:0], block_result11_0[17:0],
        // Engine 10
        block_result10_7[17:0], block_result10_6[17:0], block_result10_5[17:0], block_result10_4[17:0],
        block_result10_3[17:0], block_result10_2[17:0], block_result10_1[17:0], block_result10_0[17:0],
        // Engine 9
        block_result9_7[17:0], block_result9_6[17:0], block_result9_5[17:0], block_result9_4[17:0],
        block_result9_3[17:0], block_result9_2[17:0], block_result9_1[17:0], block_result9_0[17:0],
        // Engine 8
        block_result8_7[17:0], block_result8_6[17:0], block_result8_5[17:0], block_result8_4[17:0],
        block_result8_3[17:0], block_result8_2[17:0], block_result8_1[17:0], block_result8_0[17:0],
        // Engine 7
        block_result7_7[17:0], block_result7_6[17:0], block_result7_5[17:0], block_result7_4[17:0],
        block_result7_3[17:0], block_result7_2[17:0], block_result7_1[17:0], block_result7_0[17:0],
        // Engine 6
        block_result6_7[17:0], block_result6_6[17:0], block_result6_5[17:0], block_result6_4[17:0],
        block_result6_3[17:0], block_result6_2[17:0], block_result6_1[17:0], block_result6_0[17:0],
        // Engine 5
        block_result5_7[17:0], block_result5_6[17:0], block_result5_5[17:0], block_result5_4[17:0],
        block_result5_3[17:0], block_result5_2[17:0], block_result5_1[17:0], block_result5_0[17:0],
        // Engine 4
        block_result4_7[17:0], block_result4_6[17:0], block_result4_5[17:0], block_result4_4[17:0],
        block_result4_3[17:0], block_result4_2[17:0], block_result4_1[17:0], block_result4_0[17:0],
        // Engine 3
        block_result3_7[17:0], block_result3_6[17:0], block_result3_5[17:0], block_result3_4[17:0],
        block_result3_3[17:0], block_result3_2[17:0], block_result3_1[17:0], block_result3_0[17:0],
        // Engine 2
        block_result2_7[17:0], block_result2_6[17:0], block_result2_5[17:0], block_result2_4[17:0],
        block_result2_3[17:0], block_result2_2[17:0], block_result2_1[17:0], block_result2_0[17:0],
        // Engine 1
        block_result1_7[17:0], block_result1_6[17:0], block_result1_5[17:0], block_result1_4[17:0],
        block_result1_3[17:0], block_result1_2[17:0], block_result1_1[17:0], block_result1_0[17:0],
        // Engine 0
        block_result0_7[17:0], block_result0_6[17:0], block_result0_5[17:0], block_result0_4[17:0],
        block_result0_3[17:0], block_result0_2[17:0], block_result0_1[17:0], block_result0_0[17:0]
    };

endmodule

// Engine module with flattened outputs
`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module engine (
    input wire clk,
    input wire reset,
    input wire [39:0] weight_mask,
    input wire [511:0] activations,
    output wire [47:0] booth_encoded,
    output wire [31:0] selected_act,
    output wire [17:0] block_result0,
    output wire [17:0] block_result1,
    output wire [17:0] block_result2,
    output wire [17:0] block_result3,
    output wire [17:0] block_result4,
    output wire [17:0] block_result5,
    output wire [17:0] block_result6,
    output wire [17:0] block_result7
);
    // Internal signals
    wire [31:0] engine_weight = weight_mask[31:0];
    wire [7:0] engine_mask = weight_mask[39:32];
    
    // Internal full-precision results (20-bit)
    wire [19:0] full_result0, full_result1, full_result2, full_result3;
    wire [19:0] full_result4, full_result5, full_result6, full_result7;
    
    // Booth encoder instance
    booth_pre_encoder encoder_inst (
        .clk(clk),
        .reset(reset),
        .weight(engine_weight),
        .booth_encoded(booth_encoded)
    );
    
    // Activation selector instance
    activation_selector act_sel_inst (
        .clk(clk),
        .reset(reset),
        .mask(engine_mask),
        .activations(activations),
        .selected_act(selected_act),
        .done()
    );
    
    // Instantiate all 8 blocks with full precision
    block_mac_unit block_inst0 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result0)
    );
    
    block_mac_unit block_inst1 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result1)
    );
    
    block_mac_unit block_inst2 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result2)
    );
    
    block_mac_unit block_inst3 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result3)
    );
    
    block_mac_unit block_inst4 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result4)
    );
    
    block_mac_unit block_inst5 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result5)
    );
    
    block_mac_unit block_inst6 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result6)
    );
    
    block_mac_unit block_inst7 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(full_result7)
    );
    
    // Truncate to 18-bit outputs (preserve sign bit)
    assign block_result0 = full_result0[17:0];
    assign block_result1 = full_result1[17:0];
    assign block_result2 = full_result2[17:0];
    assign block_result3 = full_result3[17:0];
    assign block_result4 = full_result4[17:0];
    assign block_result5 = full_result5[17:0];
    assign block_result6 = full_result6[17:0];
    assign block_result7 = full_result7[17:0];
    
endmodule
*/