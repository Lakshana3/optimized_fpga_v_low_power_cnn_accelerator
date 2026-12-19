`timescale 1ns/1ps
// FPGA legacy interface: mask HIGH byte, weights LOW 32 bits.
// All engines always accept an input. Outputs correspond to inputs 7 edges earlier.
module sparse_cnn_accelerator_top(input wire clk,reset,
 input wire [639:0] weight_mask,input wire [511:0] activations,output wire [2303:0] results);
 wire [639:0] reordered;
 wire [127:0] valid_internal;
 genvar e;
 generate for(e=0;e<16;e=e+1) begin: reorder
    assign reordered[40*e+:40]={weight_mask[40*e+:32],weight_mask[40*e+32+:8]};
 end endgenerate
 sparse_cnn_accelerator_core core(.clk(clk),.reset_async(reset),.input_valid_bus(16'hffff),
   .weight_mask_buffer(reordered),.activation_buffer(activations),
   .result_buffer(results),.valid_buffer(valid_internal));
endmodule
