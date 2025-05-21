`include "accelerator_types.vh"

module nonBlockingPipelinedMultiplier (
    input clk, rst,
    input validIn,
    input weight_valid,      // New: Sparsity control
    input [7:0] multiplicand,
    input [7:0] multiplier,
    input outAllow,
    output validOut,
    output [15:0] result
);
    // Shared encoder data
    enc_data_t enc_data [0:3];
    
    SharedPreEncoder shared_enc (
        .clk(clk),
        .rst(rst),
        .weight(multiplier),
        .enc_data(enc_data)
    );

    // Pipeline stage 1: Input registration
    reg [7:0] mult_reg, cand_reg;
    reg weight_valid_reg;
    reg pipe1_valid;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe1_valid <= 0;
            mult_reg <= 0;
            cand_reg <= 0;
            weight_valid_reg <= 0;
        end else begin
            pipe1_valid <= validIn;
            if (validIn) begin
                mult_reg <= multiplier;
                cand_reg <= multiplicand;
                weight_valid_reg <= weight_valid;
            end
        end
    end

    // Pipeline stage 2: Partial products with cori addition
    wire [8:0] pp [0:3];
    reg [8:0] pp_reg [0:3];
    reg pipe2_valid;
    
    generate
        for (genvar i=0; i<4; i++) begin : PP_GEN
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
            for (int i=0; i<4; i++) pp_reg[i] <= 0;
        end else begin
            pipe2_valid <= pipe1_valid && weight_valid_reg;
            if (pipe1_valid && weight_valid_reg) begin
                // Add cori to each PP row (bit 0 of enc_data.cor)
                pp_reg[0] <= pp[0]; //+ {7'b0, enc_data[0].cor};
                pp_reg[1] <= pp[1]; //+ {7'b0, enc_data[1].cor};
                pp_reg[2] <= pp[2]; //+ {7'b0, enc_data[2].cor};
                pp_reg[3] <= pp[3]; //+ {7'b0, enc_data[3].cor};
            end
        end
    end

    // Pipeline stage 3: CSA Tree
    // First level of CSA (4:2 compression)
    wire [15:0] csa1_sum, csa1_carry;
    CarrySaveAdder csa_stage1 (
        .in1({{7{pp_reg[0][8]}}, pp_reg[0]}),
        .in2({{5{pp_reg[1][8]}}, pp_reg[1], 2'b0}),
        .in3({{3{pp_reg[2][8]}}, pp_reg[2], 4'b0}),
        .in4({pp_reg[3][8], pp_reg[3], 6'b0}),
        .sum(csa1_sum),
        .carry(csa1_carry)
    );
    reg [15:0] csa1_sum_reg, csa1_carry_reg;
    reg pipe3_valid;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe3_valid <= 0;
            csa1_sum_reg <= 0;
            csa1_carry_reg <= 0;
        end else begin
            pipe3_valid <= pipe2_valid;
            if (pipe2_valid) begin
                csa1_sum_reg <= csa1_sum;
                csa1_carry_reg <= csa1_carry;
            end
        end
    end

    // Pipeline stage 4: Final CPA
    reg [15:0] final_result;
    reg pipe4_valid;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pipe4_valid <= 0;
            final_result <= 0;
        end else begin
            pipe4_valid <= pipe3_valid;
            if (pipe3_valid) begin
                final_result <= csa1_sum_reg + csa1_carry_reg;
            end
        end
    end
    
    assign validOut = pipe4_valid && outAllow;
    assign result = weight_valid_reg ? final_result : 16'b0;
endmodule

module CarrySaveAdder (
    input [15:0] in1, in2, in3, in4,
    output [15:0] sum, carry
);
    // First level CSA (4:2 compression)
    wire [15:0] s1, c1;
    assign s1 = in1 ^ in2 ^ in3;
    assign c1 = ((in1 & in2) | (in1 & in3) | (in2 & in3)) << 1;
    
    // Second level CSA
    assign sum = s1 ^ c1 ^ in4;
    assign carry = ((s1 & c1) | (s1 & in4) | (c1 & in4)) << 1;
endmodule