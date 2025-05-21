
`timescale 1ns/1ps
module generate_pprow (
    input wire [2:0] ctrl,  // {zero, neg, ot}
    input wire [7:0] x,     // 8-bit multiplicand
    output wire [8:0] pp,    // 9-bit partial product row
	output wire cor			 // correction bit
);
    wire signed [8:0] multiplicand = {x[7], x};  // Sign extend
	assign cor = ctrl[1] & ~ctrl[0]; // cor = neg & ~ot
	wire signed [8:0] pp_temp;
    assign pp_temp = (ctrl == 3'b100 || ctrl == 3'b110) ? 9'sd0 :
                     (ctrl == 3'b001) ? multiplicand :
                     (ctrl == 3'b000) ? (multiplicand <<< 1) :
                     (ctrl == 3'b011) ? (-multiplicand + cor) :
                     (ctrl == 3'b010) ? (-(multiplicand <<< 1) + cor) : 9'sd0;
    assign pp = pp_temp;
endmodule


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


`timescale 1ns/1ps
module generate_pprow (
    input  wire [2:0] ctrl,    // {zero, neg, ot}
    input  wire [7:0] x,       // 8-bit multiplicand
    output wire [8:0] pp,      // 9-bit partial product row
    output wire cor            // correction bit
);

    wire zero = ctrl[2];
    wire neg  = ctrl[1];
    wire ot   = ctrl[0];

    assign cor = neg & ~ot;

    wire nx_minus1 = zero ? 1'b0 : (neg ^ 1'b0 ^ cor);
    wire [8:0] nx = {x[7], x};  // Extend for easier access in MSB

    wire [8:0] pp_temp;
    
    assign pp_temp[0] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[0]) : x[0]) :
                             (neg ? (neg ^ nx_minus1) : nx_minus1);

    assign pp_temp[1] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[1]) : x[1]) :
                             (neg ? (neg ^ x[0]) : x[0]);

    assign pp_temp[2] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[2]) : x[2]) :
                             (neg ? (neg ^ x[1]) : x[1]);

    assign pp_temp[3] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[3]) : x[3]) :
                             (neg ? (neg ^ x[2]) : x[2]);

    assign pp_temp[4] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[4]) : x[4]) :
                             (neg ? (neg ^ x[3]) : x[3]);

    assign pp_temp[5] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[5]) : x[5]) :
                             (neg ? (neg ^ x[4]) : x[4]);

    assign pp_temp[6] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[6]) : x[6]) :
                             (neg ? (neg ^ x[5]) : x[5]);

    assign pp_temp[7] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[7]) : x[7]) :
                             (neg ? (neg ^ x[6]) : x[6]);

    assign pp_temp[8] = zero ? 1'b0 :
                        ot ? (neg ? (neg ^ x[7]) : x[7]) :
                             (neg ? (neg ^ x[7]) : x[7]);

    assign pp = pp_temp;

endmodule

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