`timescale 1ns/1ps
module tb_power;
    localparam integer ENGINES=16, BLOCKS=8, SLOT_CYCLES=12;
    localparam integer WARMUP=8, MEASURED=64;
    reg clk=0, reset=1, in_valid=0, out_ready=1;
    reg [40*ENGINES-1:0] weight_mask=0;
    reg [64*BLOCKS-1:0] activations=0;
    wire in_ready, out_valid;
    wire [18*ENGINES*BLOCKS-1:0] results;
    reg [18*ENGINES*BLOCKS-1:0] expected;
    reg [31:0] rng=32'h31415926;
    reg [7:0] mask, base_mask;
    integer tx,e,b,k,j,rank,sum,w,a,cycle,received,fd;
    integer density_count[0:3];

    fpga_pipelined_top dut(.clk(clk), .reset(reset),
        .in_valid(in_valid), .in_ready(in_ready), .weight_mask(weight_mask),
        .activations(activations), .out_valid(out_valid),
        .out_ready(out_ready), .results(results));
    always #5 clk=~clk;

    // Deterministic signed 8-bit values; identical stimuli for both netlists.
    function automatic [31:0] next_rng(input [31:0] x);
        reg [31:0] y;
        begin
            y=x^(x<<13); y=y^(y>>17); next_rng=y^(y<<5);
        end
    endfunction

    initial begin
        for (j=0;j<4;j=j+1) density_count[j]=0;
        // Wait for the simulation global reset (glbl) and reset the core.
        #210;
        reset=0;
        for (tx=0;tx<WARMUP+MEASURED;tx=tx+1) begin
            case (tx%4)
                0: base_mask=8'h00;
                1: base_mask=8'h03;
                2: base_mask=8'h0f;
                3: base_mask=8'hff;
            endcase
            if (tx>=WARMUP) density_count[tx%4]=density_count[tx%4]+1;
            for(e=0;e<ENGINES;e=e+1) begin
                for(k=0;k<4;k=k+1) begin
                    rng=next_rng(rng);
                    weight_mask[40*e+8*k+:8]=rng[7:0];
                end
                j=(tx+e)%8;
                weight_mask[40*e+32+:8]=(base_mask<<j)|(base_mask>>(8-j));
            end
            for(b=0;b<BLOCKS;b=b+1)
                for(k=0;k<8;k=k+1) begin
                    rng=next_rng(rng);
                    activations[64*b+8*k+:8]=rng[7:0];
                end

            // Independent signed MAC, selected activations in ascending order.
            // Weight index wraps after four lanes; result is modulo 2^18.
            for(e=0;e<ENGINES;e=e+1) begin
                mask=weight_mask[40*e+32+:8];
                for(b=0;b<BLOCKS;b=b+1) begin
                    sum=0; rank=0;
                    for(k=0;k<8;k=k+1) if(mask[k]) begin
                        w=$signed(weight_mask[40*e+8*(rank%4)+:8]);
                        a=$signed(activations[64*b+8*k+:8]);
                        sum=sum+w*a;
                        rank=rank+1;
                    end
                    expected[18*(e*BLOCKS+b)+:18]=sum[17:0];
                end
            end

            // One input every 12 clocks regardless of mask density.
            // Sample pre-NBA ready/valid at each rising edge.
            in_valid=1;
            received=0;
            for(cycle=0;cycle<SLOT_CYCLES;cycle=cycle+1) begin
                @(posedge clk);
                if(cycle==0 && in_ready!==1'b1)
                    $fatal(1,"Input not accepted at tx=%0d",tx);
                if(out_valid===1'b1) begin
                    if(received!=0 || results!==expected)
                        $fatal(1,"Unexpected output at tx=%0d cycle=%0d",tx,cycle);
                    received=received+1;
                end
                @(negedge clk);
                in_valid=0;
            end
            if(received!=1) $fatal(1,"Missing output tx=%0d",tx);
        end
        // SAIF closes at 8849 ns; all 64 measured transactions complete by 8850 ns.
        fd=$fopen("workload_summary.txt","w");
        if(fd==0) $fatal(1,"Cannot create workload summary");
        $fdisplay(fd,"PASS: 72 total transactions, 64 measured, 9216 block comparisons");
        $fdisplay(fd,"100 MHz; 12 clocks/transaction; active mask bits 0/2/4/8: %0d/%0d/%0d/%0d",
            density_count[0],density_count[1],density_count[2],density_count[3]);
        $fdisplay(fd,"Seed=31415926; measurement start=1169 ns; duration=7680 ns; completed=8850 ns");
        $fclose(fd);
        $display("POWER WORKLOAD PASS");
        $finish;
    end
    initial begin
        #9000;
        $fatal(1,"Workload timeout");
    end
endmodule
