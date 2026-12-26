`timescale 1ns/1ps
module tb_pipelined;
    reg clk=0, reset=0, in_valid=0, out_ready=0;
    reg [639:0] weight_mask=0, ref_wm=0;
    reg [511:0] activations=0, ref_acts=0;
    wire in_ready, out_valid;
    wire [2303:0] results, ref_results;
    fpga_pipelined_top dut(.*);
    sparse_cnn_accelerator_top reference_dut(.clk(clk),.reset(reset),
        .weight_mask(ref_wm),.activations(ref_acts),.results(ref_results));
    always #5 clk=~clk;
    integer checks=0, reference_checks=0, transactions=0;
    integer sparse_count=0, dense_count=0, stalled_cycles=0, reset_checks=0;
    integer seed=451, mask_value, e, b, trial;
    reg [639:0] wm;
    reg [511:0] aa;
    function [17:0] golden(input [39:0] ww,input [63:0] a);
        integer k, rank, s, w, x;
        begin
            rank=0; s=0;
            for(k=0;k<8;k=k+1) if(ww[32+k]) begin
                w=$signed(ww[8*(rank%4)+:8]);
                x=$signed(a[8*k+:8]);
                s=s+w*x;
                rank=rank+1;
            end
            golden=s[17:0];
        end
    endfunction
    task transact(input [639:0] wms,input [511:0] as,
                  input integer stalls,input integer compare_ref);
        integer i,j,k,n,d,elapsed;
        reg [2303:0] wanted;
        begin
            d=0;
            for(i=0;i<16;i=i+1) begin
                n=0;
                for(k=0;k<8;k=k+1) if(wms[40*i+32+k]) n=n+1;
                if(n>4) d=1;
                for(j=0;j<8;j=j+1)
                    wanted[18*(8*i+j)+:18]=golden(wms[40*i+:40],as[64*j+:64]);
            end
            @(negedge clk);
            if(in_ready!==1 || out_valid!==0) $fatal(1,"not idle before accept");
            weight_mask=wms; activations=as; ref_wm=wms; ref_acts=as;
            in_valid=1; out_ready=0;
            @(posedge clk); #1;
            if(in_ready!==0 || out_valid!==0) $fatal(1,"invalid after acceptance");
            // Poison live inputs while busy; accepted values must be retained.
            @(negedge clk); weight_mask=~wms; activations=~as;
            for(elapsed=1;elapsed<(d ? 7 : 6);elapsed=elapsed+1) begin
                @(posedge clk); #1;
                if(out_valid!==0 || in_ready!==0) $fatal(1,"result too early");
            end
            @(posedge clk); #1;
            if(d) dense_count=dense_count+1; else sparse_count=sparse_count+1;
            if(out_valid!==1 || in_ready!==0 || results!==wanted)
                $fatal(1,"result/latency mismatch transaction %0d (dense=%0d)",transactions,d);
            checks=checks+128;
            repeat(stalls) begin
                @(posedge clk); #1; elapsed=elapsed+1;
                if(out_valid!==1 || in_ready!==0 || results!==wanted)
                    $fatal(1,"unstable result under backpressure");
                stalled_cycles=stalled_cycles+1;
            end
            @(negedge clk); in_valid=0; out_ready=1;
            @(posedge clk); #1; elapsed=elapsed+1;
            if(in_ready!==1 || out_valid!==0) $fatal(1,"output not retired");
            if(compare_ref) begin
                while(elapsed<7) begin @(posedge clk); #1; elapsed=elapsed+1; end
                if(ref_results!==wanted) $fatal(1,"reference mismatch transaction %0d",transactions);
                reference_checks=reference_checks+128;
            end
            transactions=transactions+1;
        end
    endtask
    task abort_transaction(input integer wait_cycles);
        begin
            @(negedge clk); out_ready=0; in_valid=1;
            weight_mask={16{40'hff80808080}}; activations={64{8'h80}};
            @(posedge clk); #1;
            repeat(wait_cycles) begin @(posedge clk); #1; end
            if(in_ready!==0 || out_valid!==(wait_cycles==7)) $fatal(1,"bad state before reset");
            @(negedge clk); reset=1; in_valid=0;
            #1; if(out_valid!==0 || results!==0 || in_ready!==0) $fatal(1,"async reset failed");
            @(negedge clk); reset=0;
            #1; if(in_ready!==1 || out_valid!==0) $fatal(1,"reset recovery failed");
            repeat(3) begin @(posedge clk); #1;
                if(out_valid!==0) $fatal(1,"aborted transaction leaked");
            end
            reset_checks=reset_checks+1;
        end
    endtask
    initial begin
        #2 reset=1; #1;
        if(results!==0 || out_valid!==0) $fatal(1,"initial reset failed");
        @(negedge clk); reset=0;
        // Uniform mask sweep exercises both exact latency classes for every mask.
        for(mask_value=0;mask_value<256;mask_value=mask_value+1) begin
            for(e=0;e<16;e=e+1) begin
                wm[40*e+:32]=$random(seed);
                wm[40*e+32+:8]=mask_value;
            end
            for(b=0;b<16;b=b+1) aa[32*b+:32]=$random(seed);
            transact(wm,aa,mask_value%4,1);
        end
        // Different masks/weights per engine, including sparse/dense mixtures.
        for(mask_value=0;mask_value<256;mask_value=mask_value+1) begin
            for(e=0;e<16;e=e+1) begin
                wm[40*e+:32]=$random(seed);
                wm[40*e+32+:8]=mask_value+e;
            end
            for(b=0;b<16;b=b+1) aa[32*b+:32]=$random(seed);
            transact(wm,aa,mask_value%3,1);
        end
        transact({16{40'hff80808080}},{64{8'h80}},5,1); // positive overflow
        transact({16{40'hff80808080}},{64{8'h7f}},0,1); // negative near limit
        transact({16{40'h0001020304}},{64{8'h80}},0,1); // empty mask
        // Next input on earliest available edge; independent scoreboard.
        for(trial=0;trial<64;trial=trial+1) begin
            for(e=0;e<16;e=e+1) begin
                wm[40*e+:32]=$random(seed);
                wm[40*e+32+:8]=trial%2 ? 8'hff : 8'h0f;
            end
            for(b=0;b<16;b=b+1) aa[32*b+:32]=$random(seed);
            transact(wm,aa,0,0);
        end
        for(trial=0;trial<=7;trial=trial+1) abort_transaction(trial);
        transact({16{40'h0f7f80ff01}},{64{8'h81}},2,1);
        if(checks!=74240 || reference_checks!=66048 || reset_checks!=8)
            $fatal(1,"unexpected check count");
        $display("PIPELINED PASS: transactions=%0d block_checks=%0d reference_checks=%0d sparse=%0d dense=%0d stalled_cycles=%0d reset_cases=%0d",
            transactions,checks,reference_checks,sparse_count,dense_count,stalled_cycles,reset_checks);
        $finish;
    end
    initial begin #200000; $fatal(1,"timeout"); end
endmodule

module tb_booth_lut_exhaustive;
    reg [7:0] w,a;
    wire [11:0] encoded;
    wire signed [15:0] p;
    booth_encode8 enc(.weight(w),.encoded(encoded));
    booth_mul8_lut mul(.encoded(encoded),.activation(a),.product(p));
    integer i,j;
    reg signed [15:0] expected;
    initial begin
        for(i=0;i<256;i=i+1) for(j=0;j<256;j=j+1) begin
            w=i; a=j; #1;
            expected=$signed(w)*$signed(a);
            if(p!==expected) $fatal(1,"Booth mismatch w=%d a=%d",$signed(w),$signed(a));
        end
        $display("BOOTH LUT PASS: 65536 signed products");
        $finish;
    end
endmodule
