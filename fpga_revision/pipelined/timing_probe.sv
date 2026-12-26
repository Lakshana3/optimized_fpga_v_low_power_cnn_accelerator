`timescale 1ns/1ps
// Measurement harness only: serial access prevents thousands of package pins.
// Not a production host interface. DUT RTL and arithmetic are unchanged.
module fpga_pipeline_probe #(
    parameter integer ENGINES=16, BLOCKS=8
)(
    input wire clk, reset, serial_in, shift_in, start, shift_out,
    output wire serial_out, ready, result_valid
);
    localparam IN_BITS=40*ENGINES+64*BLOCKS;
    localparam OUT_BITS=18*ENGINES*BLOCKS;
    reg [IN_BITS-1:0] input_shift;
    reg [OUT_BITS-1:0] output_shift;
    wire [OUT_BITS-1:0] results;
    always @(posedge clk) begin
        if(shift_in) input_shift <= {input_shift[IN_BITS-2:0], serial_in};
        if(result_valid) output_shift <= results;
        else if(shift_out) output_shift <= {1'b0,output_shift[OUT_BITS-1:1]};
    end
    assign serial_out=output_shift[0];
    fpga_pipelined_top #(.ENGINES(ENGINES),.BLOCKS(BLOCKS)) dut(
        .clk(clk),.reset(reset),.in_valid(start),.in_ready(ready),
        .weight_mask(input_shift[40*ENGINES-1:0]),
        .activations(input_shift[IN_BITS-1:40*ENGINES]),
        .out_valid(result_valid),.out_ready(1'b1),.results(results)
    );
endmodule
