`timescale 1ns/1ps
// Signed 8x8 radix-4 Booth: one's-complement rows and a shared correction sum.
// All intermediate arithmetic is modulo 2^16, which preserves the full signed product.
module booth_mul8_lut(input wire [11:0] encoded,
    input wire signed [7:0] activation, output wire signed [15:0] product);
    function [8:0] row(input [2:0] digit, input [7:0] a);
        reg [8:0] m;
        begin
            m=({9{digit[0]}} & {a[7],a}) |
              ({9{digit[1] & ~digit[0]}} & {a,1'b0});
            row=m ^ {9{digit[2]}};
        end
    endfunction
    wire [8:0] p0=row(encoded[2:0],activation);
    wire [8:0] p1=row(encoded[5:3],activation);
    wire [8:0] p2=row(encoded[8:6],activation);
    wire [8:0] p3=row(encoded[11:9],activation);
`ifdef AREA_HEAP
    // Column-wise compression of sign-corrected Booth rows.
    // The sum of the four leading-sign offsets is compensated modulo 2^16.
    // Each column starts with only its real partial-product bits.
    wire hs0 = p0[6] ^ p1[4];
    wire hc0 = (p0[6]) & (p1[4]);
    wire hs1 = p0[7] ^ p1[5];
    wire hc1 = (p0[7]) & (p1[5]);
    wire hs2 = ~p0[8] ^ p1[6] ^ p2[4];
    wire hc2 = ((~p0[8]) & (p1[6])) | ((~p0[8]) & (p2[4])) | ((p1[6]) & (p2[4]));
    wire hs3 = p1[7] ^ p2[5];
    wire hc3 = (p1[7]) & (p2[5]);
    wire hs4 = p0[4] ^ p1[2];
    wire hc4 = (p0[4]) & (p1[2]);
    wire hs5 = p0[5] ^ p1[3];
    wire hc5 = (p0[5]) & (p1[3]);
    wire hs6 = hs0 ^ p2[2] ^ p3[0];
    wire hc6 = ((hs0) & (p2[2])) | ((hs0) & (p3[0])) | ((p2[2]) & (p3[0]));
    wire hs7 = hc0 ^ hs1 ^ p2[3];
    wire hc7 = ((hc0) & (hs1)) | ((hc0) & (p2[3])) | ((hs1) & (p2[3]));
    wire hs8 = hc1 ^ hs2 ^ p3[2];
    wire hc8 = ((hc1) & (hs2)) | ((hc1) & (p3[2])) | ((hs2) & (p3[2]));
    wire hs9 = hc2 ^ hs3 ^ p3[3];
    wire hc9 = ((hc2) & (hs3)) | ((hc2) & (p3[3])) | ((hs3) & (p3[3]));
    wire hs10 = hc3 ^ ~p1[8] ^ p2[6];
    wire hc10 = ((hc3) & (~p1[8])) | ((hc3) & (p2[6])) | ((~p1[8]) & (p2[6]));
    wire hs11 = p2[7] ^ p3[5];
    wire hc11 = (p2[7]) & (p3[5]);
    wire hs12 = p0[2] ^ p1[0];
    wire hc12 = (p0[2]) & (p1[0]);
    wire hs13 = p0[3] ^ p1[1];
    wire hc13 = (p0[3]) & (p1[1]);
    wire hs14 = hs4 ^ p2[0] ^ encoded[8];
    wire hc14 = ((hs4) & (p2[0])) | ((hs4) & (encoded[8])) | ((p2[0]) & (encoded[8]));
    wire hs15 = hc4 ^ hs5 ^ p2[1];
    wire hc15 = ((hc4) & (hs5)) | ((hc4) & (p2[1])) | ((hs5) & (p2[1]));
    wire hs16 = hc5 ^ hs6 ^ encoded[11];
    wire hc16 = ((hc5) & (hs6)) | ((hc5) & (encoded[11])) | ((hs6) & (encoded[11]));
    wire hs17 = hc6 ^ hs7 ^ p3[1];
    wire hc17 = ((hc6) & (hs7)) | ((hc6) & (p3[1])) | ((hs7) & (p3[1]));
    wire hs18 = hc7 ^ hs8 ^ 1'b1;
    wire hc18 = ((hc7) & (hs8)) | ((hc7) & (1'b1)) | ((hs8) & (1'b1));
    wire hs19 = hc8 ^ hs9 ^ 1'b1;
    wire hc19 = ((hc8) & (hs9)) | ((hc8) & (1'b1)) | ((hs9) & (1'b1));
    wire hs20 = hc9 ^ hs10 ^ p3[4];
    wire hc20 = ((hc9) & (hs10)) | ((hc9) & (p3[4])) | ((hs10) & (p3[4]));
    wire hs21 = hc10 ^ hs11 ^ 1'b1;
    wire hc21 = ((hc10) & (hs11)) | ((hc10) & (1'b1)) | ((hs11) & (1'b1));
    wire hs22 = hc11 ^ ~p2[8] ^ p3[6];
    wire hc22 = ((hc11) & (~p2[8])) | ((hc11) & (p3[6])) | ((~p2[8]) & (p3[6]));
    wire hs23 = p3[7] ^ 1'b1;
    wire hc23 = (p3[7]) & (1'b1);
    wire [15:0] heap_a = {1'b1,hc23,hc22,hc21,hc20,hc19,hc18,hc17,hc16,hc15,hc14,hc13,hc12,hs12,p0[1],p0[0]};
    wire [15:0] heap_b = {1'b0,~p3[8],hs23,hs22,hs21,hs20,hs19,hs18,hs17,hs16,hs15,hs14,hs13,encoded[5],1'b0,encoded[2]};
    assign product = heap_a + heap_b;
`else
    // Constant shifts, with sign extension. Corrections occupy unused low bits
    // in the following rows; the last correction is a separate one-hot term.
    wire [15:0] r0={{7{p0[8]}},p0};
    wire [15:0] r1={{5{p1[8]}},p1,1'b0,encoded[2]};
    wire [15:0] r2={{3{p2[8]}},p2,1'b0,encoded[5],2'b0};
    wire [15:0] r3={p3[8],p3,1'b0,encoded[8],4'b0};
    wire [15:0] correction={9'b0,encoded[11],6'b0};
    // Explicit carry-save reduction, followed by one carry-propagating adder.
    wire [15:0] s0=r0^r1^r2;
    wire [15:0] c0=((r0&r1)|(r0&r2)|(r1&r2))<<1;
    wire [15:0] s1=s0^c0^r3;
    wire [15:0] c1=((s0&c0)|(s0&r3)|(c0&r3))<<1;
    wire [15:0] s2=s1^c1^correction;
    wire [15:0] c2=((s1&c1)|(s1&correction)|(c1&correction))<<1;
    assign product=s2+c2;
`endif
endmodule

// Same packed data contract as fpga_shared_top. Four physical lanes per block.
// One outstanding array transaction; dense groups issue on consecutive edges.
module fpga_pipelined_top #(parameter integer ENGINES=16, BLOCKS=8)(
    input wire clk, reset, in_valid,
    output wire in_ready,
    input wire [40*ENGINES-1:0] weight_mask,
    input wire [64*BLOCKS-1:0] activations,
    output wire out_valid, input wire out_ready,
    output wire [18*ENGINES*BLOCKS-1:0] results
);
    localparam [2:0] IDLE=0, PREP=1, ISSUE0=2, ISSUE1=3, DRAIN=4, OUTPUT=5;
    reg [2:0] state;
    reg [40*ENGINES-1:0] wm;
    reg [64*BLOCKS-1:0] acts;
    wire [ENGINES-1:0] dense;
    wire issue=state==ISSUE0 || state==ISSUE1;
    wire second=state==ISSUE1;
    wire last=second || !(|dense);
    reg [3:0] v, last_tag, second_tag;
    assign in_ready=!reset && state==IDLE;
    assign out_valid=!reset && state==OUTPUT;
    // Valid and group tags move with the selected activations, products,
    // pair sums and group sum. Reset flushes all in-flight groups.
    always @(posedge clk or posedge reset) begin
        if(reset) begin
            state<=IDLE; v<=0; last_tag<=0; second_tag<=0;
        end else begin
            v<={v[2:0],issue};
            last_tag<={last_tag[2:0],last};
            second_tag<={second_tag[2:0],second};
            case(state)
                IDLE: if(in_valid) state<=PREP;
                PREP: state<=ISSUE0;
                ISSUE0: state<=(|dense) ? ISSUE1 : DRAIN;
                ISSUE1: state<=DRAIN;
                DRAIN: if(v[3] && last_tag[3]) state<=OUTPUT;
                OUTPUT: if(out_ready) state<=IDLE;
                default: state<=IDLE;
            endcase
        end
    end
    // Data registers need no reset: only an accepted transaction and its valid
    // tags can reach the externally visible, resettable result registers.
    always @(posedge clk) if(in_ready && in_valid) begin
        wm<=weight_mask; acts<=activations;
    end
    genvar e,b,k,i,r;
    generate for(e=0;e<ENGINES;e=e+1) begin: engine
        wire [7:0] mask=wm[40*e+32+:8];
        wire [2:0] prefix[0:8];
        assign prefix[0]=0;
        for(i=0;i<8;i=i+1) begin: ranks
            assign prefix[i+1]=prefix[i]+{2'b0,mask[i]};
        end
        // Fixed one-hot rank selectors, shared across the eight blocks.
        // No variable-index barrel shifter or integer-wide rank accumulator.
        wire [63:0] decoded;
        for(r=0;r<8;r=r+1) begin: rank
            for(i=0;i<8;i=i+1) begin: bit_sel
                if(i<r) assign decoded[8*r+i]=1'b0;
                else assign decoded[8*r+i]=mask[i] && prefix[i]==r;
            end
        end
`ifdef AREA_SELECT
        wire [31:0] compact_indices;
        for(r=0;r<8;r=r+1) begin: compact_rank
            wire [7:0] oh=decoded[8*r+:8];
            assign compact_indices[4*r+:4]={|oh, |(oh & 8'hf0), |(oh & 8'hcc), |(oh & 8'haa)};
        end
`endif
        wire [47:0] enc;
        reg [47:0] enc_reg;
`ifdef AREA_SELECT
        reg [31:0] sel_reg;
`else
        reg [63:0] sel_reg;
`endif
        for(k=0;k<4;k=k+1) begin: encode
            booth_encode8 enc0(.weight(wm[40*e+8*k+:8]),.encoded(enc[12*k+:12]));
        end
        always @(posedge clk) if(state==PREP) begin
            enc_reg<=enc;
`ifdef AREA_SELECT
            sel_reg<=compact_indices;
`else
            sel_reg<=decoded;
`endif
        end
`ifdef AREA_LOCAL_ISSUE
        (* DONT_TOUCH = "true", keep = "true" *) reg issue_local, select_second_local;
        always @(posedge clk or posedge reset) begin
            if(reset) begin issue_local<=0; select_second_local<=0; end
            else begin
                issue_local<=state==PREP || (state==ISSUE0 && (|dense));
                select_second_local<=state==ISSUE0 && (|dense);
            end
        end
`else
        wire issue_local=issue;
        wire select_second_local=second;
`endif
`ifdef AREA_SELECT
        assign dense[e]=sel_reg[19];
        wire [15:0] select_group=select_second_local ? sel_reg[31:16] : sel_reg[15:0];
`else
        assign dense[e]=|sel_reg[39:32];
        wire [31:0] select_group=select_second_local ? sel_reg[63:32] : sel_reg[31:0];
`endif
`ifdef AREA_CTRL
        // Register local final write enables one cycle ahead, preserving tag latency.
        // Intermediate data is free-running; valid tags alone govern visible results.
        (* DONT_TOUCH = "true", keep = "true" *) reg commit_local, partial_local, second_local;
        always @(posedge clk or posedge reset) begin
            if(reset) begin commit_local<=0; partial_local<=0; second_local<=0; end
            else begin
                commit_local<=v[2] && last_tag[2];
                partial_local<=v[2] && !last_tag[2];
                second_local<=second_tag[2];
            end
        end
`else
        wire commit_local=v[3] && last_tag[3];
        wire partial_local=v[3] && !last_tag[3];
        wire second_local=second_tag[3];
`endif
        for(b=0;b<BLOCKS;b=b+1) begin: block
            wire [63:0] bank=acts[64*b+:64];
            reg signed [15:0] products[0:3];
            for(k=0;k<4;k=k+1) begin: lane
`ifdef AREA_SELECT
                wire [3:0] selection=select_group[4*k+:4];
                wire [7:0] selected=selection[3] ? bank[8*selection[2:0]+:8] : 8'b0;
`else
                wire [7:0] onehot=select_group[8*k+:8];
                wire [7:0] selected;
                for(i=0;i<8;i=i+1) begin: data_bit
                    wire [7:0] bit_column;
                    for(r=0;r<8;r=r+1) begin: source_byte
                        assign bit_column[r]=bank[8*r+i]&onehot[r];
                    end
                    assign selected[i]=|bit_column;
                end
`endif
                reg signed [7:0] a;
                wire signed [15:0] product;
                booth_mul8_lut mul(.encoded(enc_reg[12*k+:12]),.activation(a),.product(product));
                always @(posedge clk) begin
                    if(issue_local) a<=selected;
`ifdef AREA_CTRL
                    products[k]<=product;
`else
                    if(v[0]) products[k]<=product;
`endif
                end
            end
            reg signed [16:0] pair0,pair1;
            reg signed [17:0] group_sum,partial;
            reg [17:0] result;
`ifdef AREA_ACC
            // Gate the second-group operand before the carry chain instead of
            // muxing between two 18-bit output buses after addition.
            wire signed [17:0] partial_operand=second_local ? partial : 18'b0;
            wire signed [17:0] total=$signed(partial_operand)+$signed(group_sum);
`else
            wire signed [18:0] total=$signed(partial)+$signed(group_sum);
`endif
            always @(posedge clk) begin
`ifdef AREA_CTRL
                pair0<=$signed(products[0])+$signed(products[1]);
                pair1<=$signed(products[2])+$signed(products[3]);
                group_sum<=$signed(pair0)+$signed(pair1);
`else
                if(v[1]) begin
                    pair0<=$signed(products[0])+$signed(products[1]);
                    pair1<=$signed(products[2])+$signed(products[3]);
                end
                if(v[2]) group_sum<=$signed(pair0)+$signed(pair1);
`endif
                if(partial_local) partial<=group_sum;
            end
            always @(posedge clk or posedge reset) begin
                if(reset) result<=0;
                else if(commit_local)
`ifdef AREA_ACC
                    result<=total;
`else
                    result<=second_local ? total[17:0] : group_sum;
`endif
            end
            assign results[18*(e*BLOCKS+b)+:18]=result;
        end
    end endgenerate
endmodule
