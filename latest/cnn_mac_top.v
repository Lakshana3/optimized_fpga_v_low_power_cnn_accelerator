`timescale 1ns/1ps
module cnn_mac_top (
    input wire clk,
    input wire reset,

    // Inputs
    input wire [31:0] weights,         // 4 weights (8 bits each)
    input wire [7:0] activation_mask,  // 1-bit per activation (1 = active)
    input wire [63:0] activations,     // 8 activations (8 bits each)

    // Output
    output wire [19:0] result_out,     // Final accumulated result
    output wire done                   // High when output is valid
);

    // Booth-encoded output: 48 bits (4 x 12-bit)
    wire [47:0] booth_encoded;

    // Selected activations: 4 x 8 bits = 32 bits
    wire [31:0] selected_act;
    wire selector_done;

    // Instantiate Booth Pre-Encoder
    booth_pre_encoder u_booth_enc (
        .clk(clk),
        .reset(reset),
        .weight(weights),
        .booth_encoded(booth_encoded)
    );

    // Instantiate Activation Selector
    activation_selector u_act_selector (
        .clk(clk),
        .reset(reset),
        .mask(activation_mask),
        .activations(activations),
        .selected_act(selected_act),
        .done(selector_done)
    );

    // Instantiate Block MAC Unit
    block_mac_unit u_block_mac (
        .clk(clk),
        .reset(reset),
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .block_result(result_out)
    );

    // Output 'done' flag only when selector signals it is done
    assign done = selector_done;

endmodule
