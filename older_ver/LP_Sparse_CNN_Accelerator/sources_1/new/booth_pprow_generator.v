/*module booth_pprow_generator (
    input wire [11:0] enc_data,   // 12-bit encoded weight segment (4x 3-bit groups)
    input wire [7:0] x,           // 8-bit multiplicand
    output wire [8:0] pp0,        // 9-bit partial product row 0
    output wire [8:0] pp1,        // 9-bit partial product row 1
    output wire [8:0] pp2,        // 9-bit partial product row 2
    output wire [8:0] pp3         // 9-bit partial product row 3
);
    // Extract control signals for each PP row
    wire [2:0] ctrl0 = enc_data[2:0];   // {zero, neg, ot} for pp0
    wire [2:0] ctrl1 = enc_data[5:3];   // {zero, neg, ot} for pp1
    wire [2:0] ctrl2 = enc_data[8:6];   // {zero, neg, ot} for pp2
    wire [2:0] ctrl3 = enc_data[11:9];  // {zero, neg, ot} for pp3
    // Generate correction bits (cori = neg & ~ot)
    wire cor0 = ctrl0[1] & ~ctrl0[0];
    wire cor1 = ctrl1[1] & ~ctrl1[0];
    wire cor2 = ctrl2[1] & ~ctrl2[0];
    wire cor3 = ctrl3[1] & ~ctrl3[0];
    // Generate each partial product row
    generate_pprow pprow0 (.ctrl(ctrl0), .cor(cor0), .x(x), .pp(pp0));
    generate_pprow pprow1 (.ctrl(ctrl1), .cor(cor1), .x(x), .pp(pp1));
    generate_pprow pprow2 (.ctrl(ctrl2), .cor(cor2), .x(x), .pp(pp2));
    generate_pprow pprow3 (.ctrl(ctrl3), .cor(cor3), .x(x), .pp(pp3));
endmodule*/

module generate_pprow (
    input wire [2:0] ctrl,  // {zero, neg, ot}
    input wire cor,         // correction bit
    input wire [7:0] x,     // 8-bit multiplicand
    output wire [8:0] pp    // 9-bit partial product row
);
    wire nx_minus1;
    wire [8:0] nxj;
    // Compact decoder for LSB
    assign nx_minus1 = ctrl[2] ? 1'b0 : (ctrl[1] ^ 1'b0 ^ cor);
    // Decoder chain
    // decoder0 (special case)
    assign pp[0] = ctrl[2] ? 1'b0 : 
                  (ctrl[0] ? (ctrl[1] ^ x[0]) : (ctrl[1] ^ nx_minus1));
    assign nxj[0] = ctrl[2] ? 1'b0 : x[0];
    // decoder1 to decoder7
    genvar i;
    generate
        for (i=1; i<8; i=i+1) begin : DEC_CHAIN
            assign pp[i] = ctrl[2] ? 1'b0 : 
                         (ctrl[0] ? (ctrl[1] ^ x[i]) : (ctrl[1] ^ nxj[i-1]));
            assign nxj[i] = ctrl[2] ? 1'b0 : x[i];
        end
    endgenerate
    // decoder8 (MSB/sign bit)
    assign pp[8] = ctrl[2] ? 1'b0 : 
                  (ctrl[0] ? (ctrl[1] ^ x[7]) : (ctrl[1] ^ nxj[7]));
endmodule