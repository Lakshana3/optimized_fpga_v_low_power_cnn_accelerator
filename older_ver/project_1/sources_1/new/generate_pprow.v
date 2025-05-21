`timescale 1ns/1ps
module generate_pprow (
    input wire [2:0] ctrl,  // {zero, neg, ot}
    input wire [7:0] x,     // 8-bit multiplicand
    output wire [8:0] pp,    // 9-bit partial product row
	output wire cor			 // correction bit
);
    wire nx_minus1;
    wire [8:0] nxj;
	assign cor = ctrl[1] & ~ctrl[0];
    // Compact decoder for LSB
    assign nx_minus1 = ctrl[2] ? 1'b0 : (ctrl[1] ^ 1'b0 ^ cor);
    // Decoder chain
    // decoder0 (special case)
    assign pp[0] = ctrl[2] ? 1'b0 : (ctrl[0] ? (ctrl[1] ? (ctrl[1] ^ x[0]) : (x[0])) : (ctrl[1] ? (ctrl[1] ^ nx_minus1) : (nx_minus1))); 
    assign nxj[0] = ctrl[2] ? 1'b0 : x[0];
    // decoder1 to decoder7
    genvar i;
    generate
        for (i=1; i<8; i=i+1) begin : DEC_CHAIN
            assign pp[i] = ctrl[2] ? 1'b0 : (ctrl[0]/*ot*/ ? (ctrl[1]/*neg*/ ? (ctrl[1] ^ x[i]) : (x[i])) : (ctrl[1] ? (ctrl[1] ^ nxj[i-1]) : (nxj[i-1]))); 
            assign nxj[i] = ctrl[2] ? 1'b0 : x[i];
        end
    endgenerate
    // decoder8 (MSB/sign bit)
	assign pp[8] = ctrl[2]/*zero*/ ? 1'b0 : (ctrl[0]/*ot*/ ? (ctrl[1]/*neg*/ ? (ctrl[1] ^ x[7]) : (x[7])) : (ctrl[1] ? (ctrl[1] ^ nxj[7]) : (nxj[7]))); 
    assign nxj[8] = ctrl[2] ? 1'b0 : x[7];
endmodule