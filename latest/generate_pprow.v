`timescale 1ns/1ps

module generate_pprow (
    input wire [2:0] ctrl,   // Booth control: {zero, neg, ot}
    input wire [7:0] x,      // 8b multiplicand // Input multiplicand (activation)
    output wire [8:0] pp     // 9b signed partial product
);

    wire signed [8:0] multiplicand = {x[7], x};  // // Sign-extend 8b → 9b
    wire cor = ctrl[1] & ~ctrl[0];              // Correction bit for -1/-2
    
    // Booth multiplexer
    assign pp = (ctrl == 3'b100 || ctrl == 3'b110) ? 9'sd0 :      // 0
                (ctrl == 3'b001) ? multiplicand :                  // +1X
                (ctrl == 3'b000) ? (multiplicand << 1) :           // +2X
                (ctrl == 3'b011) ? (-multiplicand + cor) :         // -1X
                (ctrl == 3'b010) ? (-(multiplicand << 1) + cor) :  // -2X
                9'sd0;
endmodule

/*`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module generate_pprow (
    input wire [2:0] ctrl,   // {zero, neg, ot}
    input wire [7:0] x,      // 8-bit multiplicand
    output wire [8:0] pp     // Final 9-bit signed partial product (with correction)
);

    wire signed [8:0] multiplicand = {x[7], x};  // Sign-extend x to 9 bits
    wire cor = ctrl[1] & ~ctrl[0];               // cor = neg & ~ot (Booth correction)

    wire signed [8:0] pp_temp;
    assign pp_temp = (ctrl == 3'b100 || ctrl == 3'b110) ? 9'sd0 :
                     (ctrl == 3'b001) ? multiplicand :
                     (ctrl == 3'b000) ? (multiplicand <<< 1) :
                     (ctrl == 3'b011) ? (-multiplicand + cor) :
                     (ctrl == 3'b010) ? (-(multiplicand <<< 1) + cor) :
                     9'sd0;

    assign pp = pp_temp;

endmodule*/
