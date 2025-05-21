`timescale 1ns/1ps
module booth_pre_encoder (
    input wire clk,                  // System clock for pipelining
	input wire reset,
    input wire [31:0] weight,       // 4x 8-bit weights (W3, W2, W1, W0)
    output reg [47:0] booth_encoded  // 4x 12-bit encoded controls (registered)
);
    /*
     * Output Format:
     * [47:0] = {Ctrl_W3, Ctrl_W2, Ctrl_W1, Ctrl_W0}
     * Each Ctrl_Wx = {ctrl3, ctrl2, ctrl1, ctrl0} (4x 3-bit groups)
     * 
     * Booth Encoding Groups for each 8-bit weight:
     * ctrl3 = booth_lut({w[7], w[6], w[5]})
     * ctrl2 = booth_lut({w[5], w[4], w[3]})
     * ctrl1 = booth_lut({w[3], w[2], w[1]})
     * ctrl0 = booth_lut({w[1], w[0], 1'b0})
     */
    // Booth Look-Up Table function
    // Input: 3-bit booth_bits (y2j+1, y2j, y2j-1)
    // Output: {zero, neg, ot} control signals
    function automatic [2:0] booth_lut;
        input [2:0] booth_bits;
        case (booth_bits)
            3'b000: booth_lut = 3'b100; // +0 (zero=1, neg=0, ot=x) cor 0
            3'b001: booth_lut = 3'b001; // +1 (zero=0, neg=0, ot=1) cor 0
            3'b010: booth_lut = 3'b001; // +1 cor 0
            3'b011: booth_lut = 3'b000; // +2 (zero=0, neg=0, ot=0) cor 0
            3'b100: booth_lut = 3'b010; // -2 (zero=0, neg=1, ot=0) cor 1
            3'b101: booth_lut = 3'b011; // -1 (zero=0, neg=1, ot=1) cor 1
            3'b110: booth_lut = 3'b011; // -1 cor 1
            3'b111: booth_lut = 3'b110; // -0 (zero=1, neg=1, ot=x) cor 0
        endcase
    endfunction
    // Combinational logic for Booth encoding
    wire [47:0] booth_encoded_comb;
    // Generate Booth encoding for each weight
    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : WEIGHT_LOOP
            wire [7:0] w = weight[8*i +: 8];  // Extract each 8-bit weight
			assign booth_encoded_comb[i*12 +: 3]   = booth_lut({w[1], w[0], 1'b0});
            assign booth_encoded_comb[i*12+3 +: 3] = booth_lut({w[3], w[2], w[1]});
            assign booth_encoded_comb[i*12+6 +: 3] = booth_lut({w[5], w[4], w[3]});
            assign booth_encoded_comb[i*12+9 +: 3] = booth_lut({w[7], w[6], w[5]});
            /*for (j = 0; j < 4; j = j + 1) begin : BOOTH_GROUP_LOOP
                // Form Booth groups (3-bit overlapping windows)
                wire [2:0] booth_bits;
                if (j == 0) begin
                    // Special case for first group: {w[1], w[0], 1'b0}
                    assign booth_bits = {w[1], w[0], 1'b0};
                end else begin
                    // Normal case: {w[2j+1], w[2j], w[2j-1]}
                    assign booth_bits = {w[2*j+1], w[2*j], w[2*j-1]};
                end
                // Get Booth controls for this group
                assign booth_encoded_comb[12*i + 3*j +: 3] = booth_lut(booth_bits);
            end*/
        end
    endgenerate
    // Register output for better timing in FPGA
    always @(posedge clk or posedge reset) begin
        if (reset)
            booth_encoded <= 48'b0;
        else
            booth_encoded <= booth_encoded_comb;
    end
endmodule
//wire cori = neg & ~ot;  // cori=1 for -1X and -2X cases


/*
module approx_booth_pre_encoder (
    input wire [31:0] weight,        // 4x 8-bit weights
    input wire approx_en,            // Enable approximation
    input wire [1:0] approx_mode,    // 00: Exact, 01: LSB ignore, 10: Probabilistic
    output wire [47:0] booth_encoded
);
    // Modified Booth LUT with approximation
    function automatic [2:0] approx_booth_lut;
        input [2:0] booth_bits;
        input [7:0] act;            // Activation bits for context-aware approx
        input [1:0] mode;
        begin
            case (mode)
                2'b01: begin // LSB ignore mode
                    if ((booth_bits == 3'b001 || booth_bits == 3'b010) && (act[1:0] == 2'b00))
                        approx_booth_lut = 3'b100; // Force +0X for small activations
                    else
                        approx_booth_lut = exact_booth_lut(booth_bits);
                end
                2'b10: begin // Probabilistic mode (50% chance to skip ±1X)
                    if ((booth_bits == 3'b001 || booth_bits == 3'b110) && ($random % 2))
                        approx_booth_lut = 3'b100;
                    else
                        approx_booth_lut = exact_booth_lut(booth_bits);
                end
                default: approx_booth_lut = exact_booth_lut(booth_bits);
            endcase
        end
    endfunction

    // Original exact LUT
    function automatic [2:0] exact_booth_lut;
        input [2:0] booth_bits;
        case (booth_bits)
            3'b000: exact_booth_lut = 3'b100;
            3'b001: exact_booth_lut = 3'b001;
            // ... (other cases same as original)
        endcase
    endfunction

    // Generate encoded controls with approximation
    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : WEIGHT_LOOP
            wire [7:0] w = weight[8*i +: 8];
            for (j = 0; j < 4; j = j + 1) begin : BOOTH_GROUP_LOOP
                wire [2:0] booth_bits = (j == 0) ? {w[1], w[0], 1'b0} : {w[2*j+1], w[2*j], w[2*j-1]};
                assign booth_encoded[12*i + 3*j +: 3] = 
                    approx_en ? approx_booth_lut(booth_bits, w, approx_mode) : 
                               exact_booth_lut(booth_bits);
            end
        end
    endgenerate
endmodule
*/