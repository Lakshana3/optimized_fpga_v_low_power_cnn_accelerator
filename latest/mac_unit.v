`timescale 1ns/1ps
module mac_unit (
    input wire [11:0] booth_encoded,
    input wire [7:0] selected_act,
    output wire [16:0] full_result
);

    wire [2:0] ctrl0 = booth_encoded[2:0];
    wire [2:0] ctrl1 = booth_encoded[5:3];
    wire [2:0] ctrl2 = booth_encoded[8:6];
    wire [2:0] ctrl3 = booth_encoded[11:9];

    wire signed [8:0] pp0, pp1, pp2, pp3;

    generate_pprow p0 (.ctrl(ctrl0), .x(selected_act), .pp(pp0));
    generate_pprow p1 (.ctrl(ctrl1), .x(selected_act), .pp(pp1));
    generate_pprow p2 (.ctrl(ctrl2), .x(selected_act), .pp(pp2));
    generate_pprow p3 (.ctrl(ctrl3), .x(selected_act), .pp(pp3));

    wire signed [16:0] sum0 = $signed({{8{pp0[8]}}, pp0});
    wire signed [16:0] sum1 = $signed({{8{pp1[8]}}, pp1}) <<< 2;
    wire signed [16:0] sum2 = $signed({{8{pp2[8]}}, pp2}) <<< 4;
    wire signed [16:0] sum3 = $signed({{8{pp3[8]}}, pp3}) <<< 6;

    assign full_result = sum0 + sum1 + sum2 + sum3;

endmodule
