`timescale 1ns/1ps
// Four signed Booth lanes per block, reused across two groups of active bytes.
module fpga_shared_top #(
    parameter integer ENGINES=16, BLOCKS=8
)(
    input wire clk, reset,
    input wire in_valid,
    output wire in_ready,
    input wire [40*ENGINES-1:0] weight_mask,
    input wire [64*BLOCKS-1:0] activations,
    output wire out_valid,
    input wire out_ready,
    output wire [18*ENGINES*BLOCKS-1:0] results
);
    localparam [1:0] IDLE=0, FIRST=1, SECOND=2, OUTPUT=3;
    reg [1:0] state;
    reg [40*ENGINES-1:0] wm;
    reg [64*BLOCKS-1:0] acts;
    wire [ENGINES-1:0] dense;
    wire accept = in_valid && in_ready;
    assign in_ready = !reset && state==IDLE;
    assign out_valid = !reset && state==OUTPUT;

    // Compact set bits in ascending order; each entry is {valid,index}.
    function [31:0] compact(input [7:0] mask);
        integer i, rank;
        begin
            compact=0;
            rank=0;
            for(i=0;i<8;i=i+1) begin
                if(mask[i]) begin
                    compact[4*rank+:4]={1'b1,i[2:0]};
                    rank=rank+1;
                end
            end
        end
    endfunction

    always @(posedge clk or posedge reset) begin
        if(reset) begin
            state<=IDLE;
            wm<=0;
            acts<=0;
        end else begin
            case(state)
                IDLE: if(accept) begin
                    wm<=weight_mask;
                    acts<=activations;
                    state<=FIRST;
                end
                FIRST: state<= (|dense) ? SECOND : OUTPUT;
                SECOND: state<=OUTPUT;
                OUTPUT: if(out_ready) state<=IDLE;
                default: state<=IDLE;
            endcase
        end
    end

    genvar e,b,k;
    generate for(e=0;e<ENGINES;e=e+1) begin: engine
        wire [31:0] selections=compact(wm[40*e+32+:8]);
        wire [15:0] group_select=state==SECOND ? selections[31:16] : selections[15:0];
        wire [47:0] encoded;
        assign dense[e]=selections[19]; // valid fifth entry
        for(k=0;k<4;k=k+1) begin: encode
            booth_encode8 enc(.weight(wm[40*e+8*k+:8]),.encoded(encoded[12*k+:12]));
        end
        for(b=0;b<BLOCKS;b=b+1) begin: block
            wire signed [18:0] extended[0:3];
            for(k=0;k<4;k=k+1) begin: lane
                wire [3:0] selection=group_select[4*k+:4];
                wire signed [7:0] a=selection[3] ? acts[64*b+8*selection[2:0]+:8] : 8'd0;
                wire signed [15:0] product;
                booth_mul8 mul(.encoded(encoded[12*k+:12]),.activation(a),.product(product));
                assign extended[k]={{3{product[15]}},product};
            end
            wire signed [18:0] sum=(extended[0]+extended[1])+(extended[2]+extended[3]);
            reg signed [18:0] partial;
            wire signed [18:0] total=partial+sum;
            reg [17:0] result;
            always @(posedge clk or posedge reset) begin
                if(reset) begin
                    partial<=0;
                    result<=0;
                end else if(state==FIRST) begin
                    if(|dense) partial<=sum;
                    else result<=sum[17:0];
                end else if(state==SECOND) begin
                    result<=total[17:0];
                end
            end
            assign results[18*(e*BLOCKS+b)+:18]=result;
        end
    end endgenerate
endmodule
