`timescale 1ns/1ps
module mac_unit (
	//input wire clk,         // Added clock
    //input wire reset,       // Added reset
    input wire [11:0] booth_encoded,  // 12-bit encoded weight segment
    input wire [7:0] selected_act,    // 8-bit selected activation
	output wire [16:0] full_result
    //output reg [9:0] sum_out,        // 10-bit sum output
    //output reg [7:0] carry_out       // 8-bit carry output
);
    // Extract Control Signals
    wire [2:0] ctrl0 = booth_encoded[2:0];   // {zero, neg, ot}
    wire [2:0] ctrl1 = booth_encoded[5:3];
    wire [2:0] ctrl2 = booth_encoded[8:6];
    wire [2:0] ctrl3 = booth_encoded[11:9];
    // Generate Partial Product Rows
    wire [8:0] pp0, pp1, pp2, pp3;
    wire cor0, cor1, cor2, cor3;
    generate_pprow pprow0 (.ctrl(ctrl0), .x(selected_act), .pp(pp0), .cor(cor0));
    generate_pprow pprow1 (.ctrl(ctrl1), .x(selected_act), .pp(pp1), .cor(cor1));
    generate_pprow pprow2 (.ctrl(ctrl2), .x(selected_act), .pp(pp2), .cor(cor2));
    generate_pprow pprow3 (.ctrl(ctrl3), .x(selected_act), .pp(pp3), .cor(cor3));
    // Apply Corrections and Shifts
    wire [11:0] pp0_adj = {~pp0[8], {2{pp0[8]}}, pp0} + {11'b0, cor0};
    wire [11:0] pp1_adj = {1'b0, 1'b1, ~pp1[8], pp1, 2'b0} + {9'b0, cor1, 2'b0};
    wire [11:0] pp2_adj = {1'b0, 1'b1, ~pp2[8], pp2, 4'b0} + {7'b0, cor2, 4'b0};
    wire [11:0] pp3_adj = {2'b0, ~pp3[8], pp3, 6'b0} + {5'b0, cor3, 6'b0};
	
	//{~pp0[8], {2{pp0[8]}}, pp0} + {1'b1, ~pp1[8], pp1, 1'b0, cor0} + {1'b1, ~pp2[8], pp2, 1'b0, cor1, 2'b0} + {~pp3[8], pp3, 1'b0, cor2, 4'b0} + {5'b0, cor3, 6'b0}
	/*
    // Optimized Wallace Tree for FPGA
    // Stage 1: 4:2 Compressor
    wire [10:0] s1_sum, s1_carry;
    compressor_4to2 stage1 (
        .a(pp0_adj),
        .b(pp1_adj),
        .c(pp2_adj),
        .d(pp3_adj),
        .sum(s1_sum),
        .carry(s1_carry)
    );
    // Stage 2: Final Addition
    wire [10:0] final_sum = s1_sum + {s1_carry[9:0], 1'b0};
	// Corrected output assignment:
    wire [17:0] full_result;  // First declare proper-sized container
    // Compute full 18-bit result (with proper sign extension)
    assign full_result = {{7{final_sum[10]}}, final_sum};  // Sign-extend to 18 bits
	*/
	/*always @(posedge clk or posedge reset) begin
        if (reset) begin
            //sum_out <= 10'b0;
            //carry_out <= 8'b0;
            full_result <= 17'b0;
        end else begin
            //sum_out <= full_result[9:0];    // Lower 10 bits
            //carry_out <= full_result[17:10]; // Upper 8 bits (now valid)
            full_result <= (pp0_adj + pp1_adj + pp2_adj + pp3_adj);
        end
    end*/
    assign full_result = (pp0_adj + pp1_adj + pp2_adj + pp3_adj);
    //assign sum_out = final_sum[9:0];
    //assign carry_out = final_sum[17:10]; // Properly aligned carry bits
endmodule
/*
    // Stage 2: Final 3:2 compression (s1_sum, s1_carry_shifted, accumulated carry)
    wire [10:0] s2_sum, s2_carry;
    csa_3to2 stage2 (
        .a(s1_sum),
        .b(s1_carry_shifted),
        .c(11'b0), // No additional inputs in final stage
        .sum(s2_sum),
        .carry(s2_carry)
    );
    // Final output assignment
    assign sum_out = s2_sum[9:0];
    assign carry_out = s2_carry[9:2]; // Properly aligned carry bits
endmodule*/
/*
// 4:2 Compressor Module (Optimized for FPGA)
module compressor_4to2 (
    input wire [10:0] a, b, c, d,
    output wire [10:0] sum, carry
);
    // First level of compression
    wire [10:0] s1 = a ^ b ^ c;
    wire [10:0] c1 = {(a[9:0] & b[9:0]) | (a[9:0] & c[9:0]) | (b[9:0] & c[9:0]), 1'b0};
    // Second level
    assign sum = s1 ^ d ^ {c1[10:1], 1'b0};
    assign carry = {(s1[9:0] & d[9:0]) | (s1[9:0] & {c1[10:1], 1'b0}) | (d[9:0] & {c1[10:1], 1'b0}), 1'b0};
endmodule
// 3:2 CSA Module (Optimized for FPGA)
module csa_3to2 (
    input wire [9:0] a, b, c,
    output wire [9:0] sum,
    output wire [9:0] carry
);
    assign sum = a ^ b ^ c;
    assign carry = {(a[8:0] & b[8:0]) | (a[8:0] & c[8:0]) | (b[8:0] & c[8:0]), 1'b0};
endmodule
*/
/*
module approx_mac_unit (
    input wire [11:0] booth_encoded,
    input wire [7:0] selected_act,
    input wire approx_en,
    input wire [1:0] trunc_bits,    // Number of LSBs to truncate (0-3)
    output wire [9:0] sum_out,
    output wire [7:0] carry_out
);
    // Original PP generation (unchanged)
    wire [8:0] pp0, pp1, pp2, pp3;
    // ... (same as original mac_unit)

    // Approximate correction application
    wire [10:0] pp0_c, pp1_c, pp2_c, pp3_c;
    assign pp0_c = approx_en ? 
        {{7{pp0[8]}}, pp0[8:trunc_bits], {trunc_bits{1'b0}} + {10'b0, cor0} :
        {{7{pp0[8]}}, pp0} + {10'b0, cor0};
    
    // ... (similar for pp1_c, pp2_c, pp3_c)

    // Modified Wallace Tree with LSB masking
    wire [10:0] s2_sum, s2_carry;
    // ... (compression stages same as original)

    assign sum_out = approx_en ? 
        {s2_sum[9:trunc_bits], {trunc_bits{1'b0}} : 
        s2_sum[9:0];
    
    assign carry_out = s2_carry[9:2]; // Unchanged
endmodule
*/



/*module mac_unit (
    input wire [11:0] booth_encoded,  // 12-bit encoded weight segment
    input wire [7:0] selected_act,    // 8-bit selected activation
    output wire [9:0] sum_out,        // 10-bit sum output
    output wire [7:0] carry_out       // 8-bit carry output
);
    // =============================================
    // Extract Control Signals and Generate PPs
    // =============================================
    wire [2:0] ctrl0 = booth_encoded[2:0];   // {zero, neg, ot}
    wire [2:0] ctrl1 = booth_encoded[5:3];
    wire [2:0] ctrl2 = booth_encoded[8:6];
    wire [2:0] ctrl3 = booth_encoded[11:9];
    // Generate correction bits (cori = neg & ~ot)
    wire cor0 = ctrl0[1] & ~ctrl0[0];
    wire cor1 = ctrl1[1] & ~ctrl1[0];
    wire cor2 = ctrl2[1] & ~ctrl2[0];
    wire cor3 = ctrl3[1] & ~ctrl3[0];
    // =============================================
    // Generate Partial Product Rows
    // =============================================
    wire [8:0] pp0, pp1, pp2, pp3;
    generate_pprow pprow0 (
        .ctrl(ctrl0),
        .cor(cor0),
        .x(selected_act),
        .pp(pp0)
    );
    generate_pprow pprow1 (
        .ctrl(ctrl1),
        .cor(cor1),
        .x(selected_act),
        .pp(pp1)
    );
    generate_pprow pprow2 (
        .ctrl(ctrl2),
        .cor(cor2),
        .x(selected_act),
        .pp(pp2)
    );
    generate_pprow pprow3 (
        .ctrl(ctrl3),
        .cor(cor3),
        .x(selected_act),
        .pp(pp3)
    );
    // =============================================
    // Apply Corrections and Shifts
    // =============================================
    wire [10:0] pp0_corrected = {{7{pp0[8]}}, pp0} + {10'b0, cor0}; // cor0 at bit 0
    wire [10:0] pp1_corrected = {{5{pp1[8]}}, pp1, 2'b0} + {8'b0, cor1, 1'b0}; // cor1 at bit 2
    wire [10:0] pp2_corrected = {{3{pp2[8]}}, pp2, 4'b0} + {6'b0, cor2, 3'b0}; // cor2 at bit 4
    wire [10:0] pp3_corrected = {pp3[8], pp3, 6'b0} + {4'b0, cor3, 5'b0}; // cor3 at bit 6
    // =============================================
    // Wallace Tree Reduction // The CSA tree is correct but could be optimized further (e.g., using 4:2 compressors)
    // =============================================
    // Level 1 CSA (3:2 compression)
    wire [12:0] sum1, carry1;
    csa_3to2 csa_level1 (
        .a(pp0_corrected),
        .b(pp1_corrected),
        .c(pp2_corrected),
        .sum(sum1),
        .carry(carry1)
    );
    // Level 2 CSA (3:2 compression)
    wire [13:0] sum2, carry2;
    csa_3to2 csa_level2 (
        .a({1'b0, sum1}),
        .b({carry1, 1'b0}),
        .c(pp3_corrected),
        .sum(sum2),
        .carry(carry2)
    );
    // Extract relevant 10 sum and 8 carry bits
    assign sum_out = sum2[9:0];
    assign carry_out = carry2[8:1]; // Skip LSB carry bit
endmodule*/


/*module mac_unit (
    input wire [8:0] pp0, pp1, pp2, pp3,  // 4 partial product rows
    input wire cor0, cor1, cor2, cor3,     // Correction bits
    output wire [15:0] final_result        // 16-bit final result
);

    // =============================================
    // Stage 1: Apply Corrections and Shifts
    // =============================================
    wire [10:0] pp0_corrected = {{7{pp0[8]}}, pp0} + {10'b0, cor0}; // cor0 at bit 0
    wire [10:0] pp1_corrected = {{5{pp1[8]}}, pp1, 2'b0} + {8'b0, cor1, 1'b0}; // cor1 at bit 2
    wire [10:0] pp2_corrected = {{3{pp2[8]}}, pp2, 4'b0} + {6'b0, cor2, 3'b0}; // cor2 at bit 4
    wire [10:0] pp3_corrected = {pp3[8], pp3, 6'b0} + {4'b0, cor3, 5'b0}; // cor3 at bit 6

    // =============================================
    // Stage 2: Wallace Tree Reduction
    // =============================================
    // Level 1 CSA (3:2 compression)
    wire [12:0] sum1, carry1;
    csa_3to2 csa_level1 (
        .a(pp0_corrected),
        .b(pp1_corrected),
        .c(pp2_corrected),
        .sum(sum1),
        .carry(carry1)
    );

    // Level 2 CSA (3:2 compression - adds pp3 and previous results)
    wire [13:0] sum2, carry2;
    csa_3to2 csa_level2 (
        .a({1'b0, sum1}),
        .b({carry1, 1'b0}),
        .c(pp3_corrected),
        .sum(sum2),
        .carry(carry2)
    );

    // =============================================
    // Final CPA (Carry Propagate Adder)
    // =============================================
    assign final_result = sum2 + (carry2 << 1);

endmodule

// Carry Save Adder (3:2 compressor)
module csa_3to2 (
    input wire [10:0] a, b, c,
    output wire [12:0] sum,
    output wire [12:0] carry
);
    // Custom FA cells with inverted outputs (FAN) as per paper
    genvar i;
    generate
        for (i=0; i<11; i=i+1) begin : CSA_STAGE
            fan_cell fa (
                .a(a[i]),
                .b(b[i]),
                .cin(c[i]),
                .s(sum[i]),
                .cout(carry[i+1])
            );
        end
    endgenerate
    
    assign sum[11:12] = 2'b0;
    assign carry[0] = 1'b0;
endmodule

// Custom Full Adder with inverted outputs (FAN)
module fan_cell (
    input wire a, b, cin,
    output wire s, cout
);
    // Implemented with inverted outputs to save inverters
    // As described in paper's Table II
    wire s_uninverted = a ^ b ^ cin;
    wire cout_uninverted = (a & b) | (a & cin) | (b & cin);
    
    assign s = ~s_uninverted;    // SN (inverted sum)
    assign cout = ~cout_uninverted; // CoN (inverted carry)
endmodule*/




