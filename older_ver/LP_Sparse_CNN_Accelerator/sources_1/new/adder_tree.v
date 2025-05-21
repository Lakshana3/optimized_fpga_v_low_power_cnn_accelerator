module adder_tree (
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
endmodule