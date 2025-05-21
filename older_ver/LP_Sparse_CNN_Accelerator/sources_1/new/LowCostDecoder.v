`include "accelerator_types.vh"

module LowCostDecoder (
    input negi,      // enc_data.neg
    input oti,       // enc_data.ot  
    input zeroi,     // enc_data.zero
    input xj,        // Current multiplicand bit
    input xj_minus1, // Previous multiplicand bit
    output reg PP,   // Partial product bit
    output reg nxj   // Negative xj for next stage
);
    always @(*) begin
        if (zeroi) begin
            // "0X" case - output zero
            PP = 1'b0;
            nxj = 1'b0;
        end else begin
            nxj = xj; // Default pass-through
            
            if (oti) begin
                // Case: ±1X operation (single multiplicand bit operation).
                if (negi) begin
                    // Case: -1X, negate xj.
                    PP = negi ^ xj; // XOR negi with xj to produce negated output.
                end else begin
                    // Case: +1X, output xj directly.
                    PP = xj;
                end
            end else begin
                // Case: ±2X operation (double multiplicand bit operation).
                if (negi) begin
                    // Case: -2X, negate xj_minus1.
                    PP = negi ^ xj_minus1; // XOR negi with xj_minus1 to produce negated output.
                end else begin
                    // Case: +2X, output xj_minus1 directly.
                    PP = xj_minus1;
                end
            end
        end
    end
endmodule

module LowCostCompactDecoder (
    input neg_i,     // enc_data.neg
    input cori,      // enc_data.cor
    input xj,        // Should be 0 for compact decoder
    input zeroi,     // enc_data.zero
    output nx_minus1 // Negative x-1 output
);
    assign nx_minus1 = zeroi ? 1'b0 : (neg_i ^ xj ^ cori);
endmodule