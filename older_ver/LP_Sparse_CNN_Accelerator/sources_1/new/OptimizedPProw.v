`include "accelerator_types.vh"

module OptimizedPProw (
    input [7:0] x,
    input enc_data_t enc_data,
    output [8:0] pp
);
    wire nx_minus1;
    wire [8:0] nxj;
    
    LowCostCompactDecoder compact_dec (
        .neg_i(enc_data.neg),
        .cori(enc_data.cor),
        .xj(1'b0),
        .zeroi(enc_data.zero),
        .nx_minus1(nx_minus1)
    );
    
    genvar i;
    generate
        for (i=1; i<8; i=i+1) begin : DEC_CHAIN
            LowCostDecoder dec (
                .negi(enc_data.neg),
                .oti(enc_data.ot),
                .zeroi(enc_data.zero),
                .xj(x[i]),
                .xj_minus1(nxj[i-1]),
                .PP(pp[i]),
                .nxj(nxj[i])
            );
        end
    endgenerate
    
    LowCostDecoder decoder0 (
        .negi(enc_data.neg),
        .oti(enc_data.ot),
        .zeroi(enc_data.zero),
        .xj(x[0]),
        .xj_minus1(nx_minus1),
        .PP(pp[0]),
        .nxj(nxj[0])
    );
    
    LowCostDecoder decoder8 (
        .negi(enc_data.neg),
        .oti(enc_data.ot),
        .zeroi(enc_data.zero),
        .xj(x[7]),
        .xj_minus1(nxj[7]),
        .PP(pp[8]),
        .nxj(nxj[8])
    );
endmodule