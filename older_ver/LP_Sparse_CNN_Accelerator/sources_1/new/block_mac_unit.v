`timescale 1ns/1ps
module block_mac_unit (
	//input wire clk,         // Added clock
    //input wire reset,       // Added reset
    input wire [47:0] booth_encoded,  // 4x 12-bit encoded weights
    input wire [31:0] selected_act,   // 4x 8-bit selected activations
    output wire [17:0] block_result   // 18-bit result (10 sum + 8 carry)
);
    // Instantiate 4 MAC Units
    //wire [9:0] mac_sums [0:3];
    //wire [7:0] mac_carries [0:3];
	wire [16:0] full_result [0:3];
    genvar i;
    generate
        for (i=0; i<4; i=i+1) begin : MAC_UNITS
            mac_unit mac_inst (
                //.clk(clk),
                //.reset(reset),
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
                //.sum_out(mac_sums[i]),
                //.carry_out(mac_carries[i])
				.full_result(full_result[i])
            );
        end
    endgenerate
	/*
	// Optimized Adder Tree for FPGA // Combine Results with CSA Tree
    // Stage 1: First level of CSA (4:2 compression)
	wire [9:0] sum1, sum2;
    wire [9:0] carry1, carry2;
    
    csa_3to2 csa1 (
        .a(mac_sums[0]),
        .b(mac_sums[1]),
        .c(mac_sums[2]),
        .sum(sum1),
        .carry(carry1)
    );
    // Stage 2: Combine results
    wire [10:0] sum_inter = sum1 + {carry1[8:0], 1'b0};
    wire [10:0] sum_final = sum_inter + mac_sums[3];
    // Combine carries similarly
    wire [8:0] carry_inter = mac_carries[0] + mac_carries[1] + mac_carries[2];
    wire [8:0] carry_final = carry_inter + mac_carries[3];
	*/
	
	// Registered output
    /*always @(posedge clk or posedge reset) begin
        if (reset) begin
            block_result <= 18'b0;
        end else begin
            block_result <= full_result[0] + full_result[1] + full_result[2] + full_result[3];
        end
    end*/
    assign block_result = full_result[0] + full_result[1] + full_result[2] + full_result[3];

    //assign block_result = {carry_final[7:0], sum_final[9:0]};
endmodule

/*
module approx_block_mac (
    input wire [47:0] booth_encoded,
    input wire [31:0] selected_act,
    input wire [1:0] approx_level,   // 00: Exact, 01: Low, 10: Medium, 11: High
    output wire [17:0] block_result
);
    // Configuration based on approximation level
    wire approx_en = |approx_level;
    wire [1:0] trunc_bits = approx_level;
    wire [1:0] approx_mode = approx_level;

    // Instantiate approximate MACs
    wire [9:0] mac_sums [0:3];
    wire [7:0] mac_carries [0:3];
    
    genvar i;
    generate
        for (i=0; i<4; i=i+1) begin : MAC_UNITS
            approx_mac_unit mac (
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
                .approx_en(approx_en),
                .trunc_bits(trunc_bits),
                .sum_out(mac_sums[i]),
                .carry_out(mac_carries[i])
            );
        end
    endgenerate

    // Exact accumulation (critical path remains precise)
    assign block_result[9:0] = mac_sums[0] + mac_sums[1] + mac_sums[2] + mac_sums[3];
    assign block_result[17:10] = mac_carries[0] + mac_carries[1] + mac_carries[2] + mac_carries[3];
endmodule
*/

/*
// 3:2 Compressor (10-bit version)
module csa_3to2 (
    input wire [9:0] a, b, c,
    output wire [9:0] sum,
    output wire [9:0] carry
);
    assign sum = a ^ b ^ c;
    assign carry = { (a[8:0] & b[8:0]) | 
                     (a[8:0] & c[8:0]) | 
                     (b[8:0] & c[8:0]), 1'b0 };
endmodule

// 3:2 Compressor (8-bit version)
module csa_3to2_8bit (
    input wire [7:0] a, b, c,
    output wire [7:0] sum,
    output wire [7:0] carry
);
    assign sum = a ^ b ^ c;
    assign carry = { (a[6:0] & b[6:0]) | 
                     (a[6:0] & c[6:0]) | 
                     (b[6:0] & c[6:0]), 1'b0 };
endmodule

	*/
	
 /*   wire [9:0] sum1, sum2;
    wire [7:0] carry1, carry2;
    csa_3to2 #(.WIDTH(10)) csa_sum1 (
        .a(mac_sums[0]),
        .b(mac_sums[1]),
        .c(mac_sums[2]),
        .sum(sum1),
        .carry(carry1)
    );
    csa_3to2 #(.WIDTH(8)) csa_carry1 (
        .a(mac_carries[0]),
        .b(mac_carries[1]),
        .c(mac_carries[2]),
        .sum(sum2),
        .carry(carry2)
    );
    // Final adder (2:1 compression)
    assign block_result[9:0] = sum1 + sum2 + mac_sums[3];
    assign block_result[17:10] = carry1 + carry2 + mac_carries[3];
endmodule

// Parameterized 3:2 Compressor
module csa_3to2 #(
    parameter WIDTH = 10
)(
    input wire [WIDTH-1:0] a, b, c,
    output wire [WIDTH-1:0] sum,
    output wire [WIDTH-1:0] carry
);
    assign sum = a ^ b ^ c;
    assign carry = {{a[WIDTH-2:0] & b[WIDTH-2:0]} | 
                  {a[WIDTH-2:0] & c[WIDTH-2:0]} | 
                  {b[WIDTH-2:0] & c[WIDTH-2:0]}, 1'b0};
endmodule*/
