`include "accelerator_types.vh"

module AdderTree (
    input clk,
    input rst,
    input enc_data_t enc_data [0:3],  // Encoder data with correction terms
    input [8:0] partial_products [0:3],  // 4 partial product rows
    input valid_in,
    output reg [15:0] accumulated_result,
    output reg valid_out
);
    // =============================================
    // Pipeline Stage 1: Sign Extension + cori Addition
    // =============================================
    wire [15:0] pp_extended [0:3];
    
    // PP0 (×1) + cori0 at bit position 0
    assign pp_extended[0] = {{7{partial_products[0][8]}}, partial_products[0]} + 
                          {15'b0, enc_data[0].cor};
    
    // PP1 (×4) + cori1 at bit position 2  
    assign pp_extended[1] = {{5{partial_products[1][8]}}, partial_products[1], 2'b0} + 
                          {13'b0, enc_data[1].cor, 2'b0};
    
    // PP2 (×16) + cori2 at bit position 4
    assign pp_extended[2] = {{3{partial_products[2][8]}}, partial_products[2], 4'b0} + 
                          {11'b0, enc_data[2].cor, 4'b0};
    
    // PP3 (×64) + cori3 at bit position 6
    assign pp_extended[3] = {partial_products[3][8], partial_products[3], 6'b0} + 
                          {9'b0, enc_data[3].cor, 6'b0};

    // =============================================
    // Pipeline Stage 2: 4:2 CSA Compression
    // =============================================
    wire [15:0] csa1_sum, csa1_carry;
    
    CarrySaveAdder4to2 csa_stage1 (
        .in1(pp_extended[0]),
        .in2(pp_extended[1]),
        .in3(pp_extended[2]),
        .in4(pp_extended[3]),
        .sum(csa1_sum),
        .carry(csa1_carry)
    );
    
    reg [15:0] csa1_sum_reg, csa1_carry_reg;
    reg stage1_valid;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            stage1_valid <= 0;
            csa1_sum_reg <= 0;
            csa1_carry_reg <= 0;
        end else begin
            stage1_valid <= valid_in;
            if (valid_in) begin
                csa1_sum_reg <= csa1_sum;
                csa1_carry_reg <= csa1_carry;
            end
        end
    end

    // =============================================
    // Pipeline Stage 3: Final Carry-Propagate Addition
    // =============================================
    reg [15:0] final_sum;
    reg stage2_valid;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            stage2_valid <= 0;
            final_sum <= 0;
        end else begin
            stage2_valid <= stage1_valid;
            if (stage1_valid) begin
                final_sum <= csa1_sum_reg + csa1_carry_reg;
            end
        end
    end

    // =============================================
    // Output Assignment
    // =============================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            valid_out <= 0;
            accumulated_result <= 0;
        end else begin
            valid_out <= stage2_valid;
            if (stage2_valid) begin
                accumulated_result <= final_sum;
            end
        end
    end

endmodule

// =============================================
// 4:2 Carry-Save Adder Module
// =============================================
module CarrySaveAdder4to2 (
    input [15:0] in1, in2, in3, in4,
    output [15:0] sum,
    output [15:0] carry
);
    // First level CSA (3:2)
    wire [15:0] s1 = in1 ^ in2 ^ in3;
    wire [15:0] c1 = ((in1 & in2) | (in1 & in3) | (in2 & in3)) << 1;
    
    // Second level CSA (3:2)
    assign sum = s1 ^ c1 ^ in4;
    assign carry = ((s1 & c1) | (s1 & in4) | (c1 & in4)) << 1;
endmodule