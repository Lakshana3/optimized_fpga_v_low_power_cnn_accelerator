`timescale 1ns/1ps
module block_mac_unit (
    input wire clk,                          // System clock
    input wire reset,                        // Active-high synchronous reset
    input wire [47:0] booth_encoded,         // 4x 12-bit weights
    input wire [31:0] selected_act,          // 4x 8-bit activations
    output reg signed [19:0] block_result    // Registered 20-bit output
);

    // Each MAC unit produces a 17-bit signed result
    wire signed [16:0] full_result [0:3];

    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : MAC_UNITS
            mac_unit mac_inst (
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
                .full_result(full_result[i])
            );
        end
    endgenerate

    // Registered output on clock edge
    always @(posedge clk) begin
        if (reset)
            block_result <= 20'sd0;
        else
            block_result <= full_result[0] +
                            full_result[1] +
                            full_result[2] +
                            full_result[3];
    end

endmodule
