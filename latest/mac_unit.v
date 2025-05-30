`timescale 1ns/1ps

module mac_unit (
    input wire clk,
    input wire reset,
    input wire [11:0] booth_encoded,  // 4 pprows × 3b // 4 Booth-encoded PProws (3b × 4)
    input wire [7:0] selected_act,      // Activation
    output reg [16:0] full_result     // Final MAC 17b result
);

    // Partial product generation (4 pprows)
    wire [8:0] pp [0:3];  // Four 9b partial products
    // Instantiate partial product generators
    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : pp_gen
            generate_pprow pp_inst (
                .ctrl(booth_encoded[i*3 +: 3]),
                .x(selected_act),
                .pp(pp[i])
            );
        end
    endgenerate

    // Pipeline registers TO PIPELINE partial products
    reg signed [8:0] pp_reg [0:3];
    integer j; 
    always @(posedge clk) begin
        if (reset) begin
            for (j = 0; j < 4; j = j + 1)
                pp_reg[j] <= 9'b0;
        end else begin
            for (j = 0; j < 4; j = j + 1)
                pp_reg[j] <= pp[j];
        end
    end

    // Weighted Accumulation with proper sign extension
    always @(posedge clk) begin
        if (reset) begin
            full_result <= 17'b0;
        end else begin
            full_result <= $signed({{8{pp_reg[0][8]}}, pp_reg[0]}) +
                         ($signed({{8{pp_reg[1][8]}}, pp_reg[1]}) << 2) +
                         ($signed({{8{pp_reg[2][8]}}, pp_reg[2]}) << 4) +
                         ($signed({{8{pp_reg[3][8]}}, pp_reg[3]}) << 6);
        end
    end
endmodule

/*`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module mac_unit (
    input wire clk,                  // Added clock for pipelining
    input wire reset,               // Added reset
    input wire [11:0] booth_encoded,
    input wire [7:0] selected_act,
    output reg [16:0] full_result   // Changed to reg for pipelining
);

    // Pipeline stage 1: Partial product generation
    wire [2:0] ctrl0 = booth_encoded[2:0];
    wire [2:0] ctrl1 = booth_encoded[5:3];
    wire [2:0] ctrl2 = booth_encoded[8:6];
    wire [2:0] ctrl3 = booth_encoded[11:9];

    wire signed [8:0] pp0, pp1, pp2, pp3;
    wire signed [16:0] sum0, sum1, sum2, sum3;
    
    // Instantiate partial product generators
    generate_pprow p0 (.ctrl(ctrl0), .x(selected_act), .pp(pp0));
    generate_pprow p1 (.ctrl(ctrl1), .x(selected_act), .pp(pp1));
    generate_pprow p2 (.ctrl(ctrl2), .x(selected_act), .pp(pp2));
    generate_pprow p3 (.ctrl(ctrl3), .x(selected_act), .pp(pp3));

    // Pipeline stage 2: Shift and sign extension
    reg signed [8:0] pp0_r, pp1_r, pp2_r, pp3_r;
    always @(posedge clk) begin
        if (reset) begin
            pp0_r <= 9'b0;
            pp1_r <= 9'b0;
            pp2_r <= 9'b0;
            pp3_r <= 9'b0;
        end else begin
            pp0_r <= pp0;
            pp1_r <= pp1;
            pp2_r <= pp2;
            pp3_r <= pp3;
        end
    end

    // Use DSP48E1 efficiently by packing operations
    (* use_dsp48 = "yes" *)
    always @(posedge clk) begin
        if (reset) begin
            full_result <= 17'b0;
        end else begin
            // This structure helps Vivado infer DSP slices efficiently
            full_result <= $signed({{8{pp0_r[8]}}, pp0_r}) + 
                          ($signed({{8{pp1_r[8]}}, pp1_r}) << 2) +
                          ($signed({{8{pp2_r[8]}}, pp2_r}) << 4) +
                          ($signed({{8{pp3_r[8]}}, pp3_r}) << 6);
        end
    end

endmodule*/


/*`timescale 1ns/1ps
module mac_unit (
    input wire [11:0] booth_encoded,
    input wire [7:0] selected_act,
    output wire [16:0] full_result
);

    wire [2:0] ctrl0 = booth_encoded[2:0];
    wire [2:0] ctrl1 = booth_encoded[5:3];
    wire [2:0] ctrl2 = booth_encoded[8:6];
    wire [2:0] ctrl3 = booth_encoded[11:9];

    wire signed [8:0] pp0, pp1, pp2, pp3;
    //(* use_dsp = "yes" *) wire signed [16:0] full_result [0:3];

    generate_pprow p0 (.ctrl(ctrl0), .x(selected_act), .pp(pp0));
    generate_pprow p1 (.ctrl(ctrl1), .x(selected_act), .pp(pp1));
    generate_pprow p2 (.ctrl(ctrl2), .x(selected_act), .pp(pp2));
    generate_pprow p3 (.ctrl(ctrl3), .x(selected_act), .pp(pp3));

    wire signed [16:0] sum0 = $signed({{8{pp0[8]}}, pp0});
    wire signed [16:0] sum1 = $signed({{8{pp1[8]}}, pp1}) <<< 2;
    wire signed [16:0] sum2 = $signed({{8{pp2[8]}}, pp2}) <<< 4;
    wire signed [16:0] sum3 = $signed({{8{pp3[8]}}, pp3}) <<< 6;

    assign full_result = sum0 + sum1 + sum2 + sum3;

endmodule
*/