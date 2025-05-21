`timescale 1ns/1ps
module mac_unit (
    input wire [11:0] booth_encoded,  // 12-bit encoded weight segment
    input wire [7:0] selected_act,    // 8-bit selected activation
	output wire [15:0] full_result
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
    wire [15:0] pp0_adj = {4'b0, ~pp0[8], {2{pp0[8]}}, pp0} + {15'b0, cor0};
    wire [15:0] pp1_adj = {3'b0, 1'b1, ~pp1[8], pp1, 2'b0} + {13'b0, cor1, 2'b0};
    wire [15:0] pp2_adj = {1'b0, 1'b1, ~pp2[8], pp2, 4'b0} + {11'b0, cor2, 4'b0};
    wire [15:0] pp3_adj = {~pp3[8], pp3, 6'b0} + {9'b0, cor3, 6'b0};
    assign full_result = (pp0_adj + pp1_adj + pp2_adj + pp3_adj);
endmodule