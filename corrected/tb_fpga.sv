`timescale 1ns/1ps
module tb_fpga;
 reg clk=0,reset=0;
 reg [639:0] weight_mask=0;
 reg [511:0] activations=0;
 wire [2303:0] results;
 sparse_cnn_accelerator_top dut(.*);
 always #5 clk=~clk;
 reg [2303:0] queue[0:7];
 reg [7:0] valid=0;
 integer checks=0,i,e,b,seed=42;
 function [17:0] expected(input [39:0] wm,input [63:0] act);
   integer k,rank,total,w,a;
   begin rank=0;total=0;
   for(k=0;k<8;k=k+1) if(wm[32+k]) begin
     w=$signed(wm[8*(rank%4)+:8]);a=$signed(act[8*k+:8]);
     total=total+w*a;rank=rank+1;
   end
   expected=total[17:0];end
 endfunction
 task cycle(input [639:0] wm,input [511:0] acts);
   integer k,e,b;
   begin
     @(negedge clk);weight_mask=wm;activations=acts;
     @(posedge clk);
     for(k=7;k>0;k=k-1) queue[k]=queue[k-1];
     for(e=0;e<16;e=e+1) for(b=0;b<8;b=b+1)
       queue[0][18*(e*8+b)+:18]=expected(wm[e*40+:40],acts[b*64+:64]);
     valid={valid[6:0],1'b1};
     #1;
     if(valid[7]) begin
       if(results!==queue[7]) $fatal(1,"FPGA wrapper data mismatch, check %0d",checks);
       checks=checks+128;
     end
   end
 endtask
 reg [639:0] wm;
 reg [511:0] act;
 initial begin
   #2 reset=1; #1; if(results!==0) $fatal(1,"reset failed");
   @(negedge clk);reset=0;
   for(i=0;i<256;i=i+1) begin
     for(e=0;e<16;e=e+1) begin wm[e*40+:32]=$random(seed);wm[e*40+32+:8]=i+e;end
     for(b=0;b<16;b=b+1) act[b*32+:32]=$random(seed);
     cycle(wm,act);
   end
   cycle({16{40'hff80808080}},{64{8'h80}});
   repeat(8) cycle(0,0);
   if(checks!=33024) $fatal(1,"incorrect check count %0d",checks);
   $display("FPGA WRAPPER PASS: %0d block checks",checks);$finish;
 end
 initial begin #100000;$fatal(1,"timeout");end
endmodule
