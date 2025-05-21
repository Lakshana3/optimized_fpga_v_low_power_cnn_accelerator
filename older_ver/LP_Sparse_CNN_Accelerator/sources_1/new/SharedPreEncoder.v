`include "accelerator_types.vh"

module SharedPreEncoder (
    input clk, rst,
    input [7:0] weight,
    output enc_data_t enc_data [0:3]
);
    generate
        for (genvar i=0; i<4; i=i+1) begin : ENC_GEN
            wire y2i_plus1 = (i==3) ? weight[7] : weight[2*i+1];
            wire y2i = weight[2*i];
            wire y2i_minus1 = (i==0) ? 1'b0 : weight[2*i-1];
            
            assign enc_data[i].zero = (y2i_plus1 & y2i & y2i_minus1) | (~y2i_plus1 & ~y2i & ~y2i_minus1);
            assign enc_data[i].neg = ~enc_data[i].zero ? y2i_plus1 : 1'b0;
            assign enc_data[i].ot = ~enc_data[i].zero ? (y2i ^ y2i_minus1) : 1'b0;
            assign enc_data[i].cor = ~enc_data[i].zero ? y2i_plus1 : 1'b0;
        end
    endgenerate
endmodule





