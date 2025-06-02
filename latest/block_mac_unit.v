`timescale 1ns/1ps

module block_mac_unit (
    input wire clk,
    input wire reset,
    input wire [7:0] mask,
    input wire [47:0] booth_encoded,  // 4 MACs × 12b
    input wire [63:0] activations,    // 8 × 8b activations
    output wire [17:0] result         // 18b Accumulated result
);
    // Synchronized reset
    (* async_reg = "true" *) reg reset_sync1, reset_sync2;
    always @(posedge clk) begin
        reset_sync1 <= reset;
        reset_sync2 <= reset_sync1;
    end
    
    // Input pipeline stage
    reg [7:0] mask_reg;
    reg [47:0] booth_encoded_reg;
    reg [63:0] activations_reg;
    always @(posedge clk) begin
        mask_reg <= mask;
        booth_encoded_reg <= booth_encoded;
        activations_reg <= activations;
    end
    
    // Activation selector
    wire [31:0] selected_act;
    // Select 4 activations based on sparsity
    activation_selector act_sel (
        .clk(clk),
        .reset(reset_sync2),
        .mask(mask_reg),
        .activations(activations_reg),
        .selected_act(selected_act),
        .done()
    );
    
    // Pipeline stage for selected activations
    reg [31:0] selected_act_reg;
    always @(posedge clk) begin
        selected_act_reg <= selected_act;
    end

    // MAC units (4 total)
    wire [16:0] mac_results [0:3];  // 17b results
    // Instantiate 4 MAC units, each operating on 1 weight + 1 activation
    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : mac_gen
            mac_unit mac_inst (
                .clk(clk),
                .reset(reset_sync2),
                .booth_encoded(booth_encoded_reg[i*12 +: 12]),
                .selected_act(selected_act_reg[i*8 +: 8]),
                .full_result(mac_results[i])
            );
        end
    endgenerate

    // Extended Accumulation pipeline (3 stages) // Tree-style accumulation (3-stage pipeline)
    reg signed [17:0] sum_stage0;  // MAC0 + MAC1 // Extended to 19 bits
    reg signed [17:0] sum_stage1;  // MAC2 + MAC3
    reg signed [17:0] sum_stage2;  // Final sum
    //reg signed [17:0] sum_final;   // Final sum
    
    always @(posedge clk) begin
        if (reset_sync2) begin
            sum_stage0 <= 18'b0;
            sum_stage1 <= 18'b0;
            sum_stage2 <= 18'b0;
            //sum_final <= 18'b0;
        end else begin
            // Stage 1: First two MACs
            sum_stage0 <= $signed(mac_results[0]) + $signed(mac_results[1]);
            
            // Stage 2: Last two MACs
            sum_stage1 <= $signed(mac_results[2]) + $signed(mac_results[3]);
            
            // Stage 3: Combine sums Final stage
            sum_stage2 <= sum_stage0 + sum_stage1;
            
            // Final stage: Truncate to 18 bits
            //sum_final <= sum_stage2;
        end
    end

    assign result = sum_stage2;
endmodule

/*`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module block_mac_unit (
    input wire clk,
    input wire reset,
    input wire [47:0] booth_encoded,
    input wire [31:0] selected_act,
    output wire [19:0] block_result
);

    // MAC unit outputs
    wire [16:0] mac_result0, mac_result1, mac_result2, mac_result3;
    
    // Pipeline registers
    reg [16:0] mac_result0_r, mac_result1_r, mac_result2_r, mac_result3_r;
    reg [19:0] sum_stage0, sum_stage1;
    reg [19:0] block_result_r;
    
    // Instantiate MAC units
    mac_unit mac_inst0 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded[11:0]),
        .selected_act(selected_act[7:0]),
        .full_result(mac_result0)
    );
    
    mac_unit mac_inst1 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded[23:12]),
        .selected_act(selected_act[15:8]),
        .full_result(mac_result1)
    );
    
    mac_unit mac_inst2 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded[35:24]),
        .selected_act(selected_act[23:16]),
        .full_result(mac_result2)
    );
    
    mac_unit mac_inst3 (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded[47:36]),
        .selected_act(selected_act[31:24]),
        .full_result(mac_result3)
    );

    // Pipeline stage 1: Register MAC outputs
    always @(posedge clk) begin
        if (reset) begin
            mac_result0_r <= 17'b0;
            mac_result1_r <= 17'b0;
            mac_result2_r <= 17'b0;
            mac_result3_r <= 17'b0;
        end else begin
            mac_result0_r <= mac_result0;
            mac_result1_r <= mac_result1;
            mac_result2_r <= mac_result2;
            mac_result3_r <= mac_result3;
        end
    end

    // Pipeline stage 2: First level of addition
    always @(posedge clk) begin
        if (reset) begin
            sum_stage0 <= 20'b0;
            sum_stage1 <= 20'b0;
        end else begin
            sum_stage0 <= $signed(mac_result0_r) + $signed(mac_result1_r);
            sum_stage1 <= $signed(mac_result2_r) + $signed(mac_result3_r);
        end
    end

    // Pipeline stage 3: Final addition
    always @(posedge clk) begin
        if (reset) begin
            block_result_r <= 20'b0;
        end else begin
            block_result_r <= $signed(sum_stage0) + $signed(sum_stage1);
        end
    end

    assign block_result = block_result_r;

endmodule*/

/*`timescale 1ns/1ps
module block_mac_unit (
    input wire clk,                          // System clock
    input wire reset,                        // Active-high synchronous reset
    input wire [47:0] booth_encoded,         // 4x 12-bit weights
    input wire [31:0] selected_act,          // 4x 8-bit activations
    output reg signed [19:0] block_result    // Registered 20-bit output
);

    // Each MAC unit produces a 17-bit signed result
    wire signed [16:0] full_result [0:3];

    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : MAC_UNITS
            mac_unit mac_inst (
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
                .full_result(full_result[i])
            );
        end
    endgenerate

    // Registered output on clock edge
    always @(posedge clk) begin
        if (reset)
            block_result <= 20'sd0;
        else
            block_result <= full_result[0] +
                            full_result[1] +
                            full_result[2] +
                            full_result[3];
    end

endmodule
*/