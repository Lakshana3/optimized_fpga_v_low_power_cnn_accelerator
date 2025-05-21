`include "accelerator_types.vh"

module BoothMultiplierWithAdderTree (
    input clk,
    input rst,
    input [7:0] multiplicand,
    input [7:0] multiplier,
    input valid_in,
    output [31:0] result,
    output valid_out
);

    // Shared encoder
    enc_data_t enc_data [0:3];
    SharedPreEncoder shared_enc (
        .clk(clk),
        .rst(rst),
        .weight(multiplier),
        .enc_data(enc_data)
    );

    // Pipeline registers
    reg [7:0] mult_reg, cand_reg;
    reg pipe1_valid;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe1_valid <= 0;
            mult_reg <= 0;
            cand_reg <= 0;
        end else begin
            pipe1_valid <= valid_in;
            if (valid_in) begin
                mult_reg <= multiplier;
                cand_reg <= multiplicand;
            end
        end
    end

    // Partial products generation
    wire [8:0] pp [0:3];
    reg [8:0] pp_reg [0:3];
    reg pipe2_valid;

    generate
        for (genvar i = 0; i < 4; i = i + 1) begin : PP_GEN
            OptimizedPProw pp_row (
                .x(cand_reg),
                .enc_data(enc_data[i]),
                .pp(pp[i])
            );
        end
    endgenerate

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe2_valid <= 0;
            for (int i = 0; i < 4; i = i + 1) begin
                pp_reg[i] <= 0;
            end
        end else begin
            pipe2_valid <= pipe1_valid;
            if (pipe1_valid) begin
                for (int i = 0; i < 4; i = i + 1) begin
                    pp_reg[i] <= pp[i];
                end
            end
        end
    end

    // First stage of adder tree (4:2 compression)
    reg [15:0] sum_stage1 [0:1];
    reg pipe3_valid;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe3_valid <= 0;
            sum_stage1[0] <= 0;
            sum_stage1[1] <= 0;
        end else begin
            pipe3_valid <= pipe2_valid;
            if (pipe2_valid) begin
                // Align partial products with proper sign extension
                sum_stage1[0] <= {{7{pp_reg[0][8]}}, pp_reg[0]} + 
                                {{5{pp_reg[1][8]}}, pp_reg[1], 2'b0};
                sum_stage1[1] <= {{3{pp_reg[2][8]}}, pp_reg[2], 4'b0} + 
                                {pp_reg[3][8], pp_reg[3], 6'b0};
            end
        end
    end

    // Final addition
    reg [31:0] final_result;
    reg pipe4_valid;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe4_valid <= 0;
            final_result <= 0;
        end else begin
            pipe4_valid <= pipe3_valid;
            if (pipe3_valid) begin
                final_result <= sum_stage1[0] + sum_stage1[1];
            end
        end
    end

    assign valid_out = pipe4_valid;
    assign result = final_result;

endmodule