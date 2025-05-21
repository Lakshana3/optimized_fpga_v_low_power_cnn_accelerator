`include "accelerator_types.vh"

module SparseCNNAccelerator (
    input clk, rst,
    input [7:0] activations [0:15],  // 16 input activations
    input [7:0] weights [0:15],      // 16 weights (one per engine)
    input [15:0] weight_mask,        // Bitmask for non-zero weights
    input sparsity_ge_50,            // 1 if sparsity >= 50%
    output [15:0] results [0:15]     // 16 output channels
);
    // Shared encoder data for all engines (16 engines × 4 PP rows)
    enc_data_t shared_enc [0:15][0:3];

    // Pipeline stage 1: Input registration
    reg [7:0] act_stage1 [0:15];
    reg [7:0] weight_stage1 [0:15];
    reg [15:0] mask_stage1;
    reg stage1_valid;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            stage1_valid <= 0;
            mask_stage1 <= 0;
            for (int i=0; i<16; i++) begin
                act_stage1[i] <= 0;
                weight_stage1[i] <= 0;
            end
        end else begin
            stage1_valid <= 1;
            act_stage1 <= activations;
            weight_stage1 <= weights;
            mask_stage1 <= weight_mask;
        end
    end

    // Weight preprocessing with correction terms
    wire [7:0] processed_weights [0:15];
    generate
        for (genvar i=0; i<16; i++) begin : WEIGHT_PREPROC
            assign processed_weights[i] = weight_stage1[i] + {
                enc_data[i][3].cor, 
                enc_data[i][2].cor,
                enc_data[i][1].cor,
                enc_data[i][0].cor
            };
        end
    endgenerate

    // Engine array (16 parallel engines)
    generate
        for (genvar eng=0; eng<16; eng++) begin : ENGINES
            // Shared encoder per engine
            SharedPreEncoder enc (
                .clk(clk),
                .rst(rst),
                .weight(processed_weights[eng]),
                .enc_data(shared_enc[eng])
            );

            // Activation selector
            wire [7:0] selected_acts [0:3];
            wire act_sel_valid;
            
            ActivationSelector act_sel (
                .clk(clk),
                .rst(rst),
                .activations(act_stage1),
                .weight_mask(mask_stage1[eng*8 +: 8]), // 8-bit mask per engine
                .sparsity_ge_50(sparsity_ge_50),
                .selected_activations(selected_acts),
                .valid_out(act_sel_valid)
            );

            // Partial product generation
            wire [8:0] pp [0:3];
            reg [8:0] pp_reg [0:3];
            reg pp_valid;
            
            always @(posedge clk or posedge rst) begin
                if (rst) begin
                    pp_valid <= 0;
                    for (int i=0; i<4; i++) pp_reg[i] <= 0;
                end else begin
                    pp_valid <= act_sel_valid;
                    if (act_sel_valid) begin
                        for (int i=0; i<4; i++) begin
                            pp_reg[i] <= selected_acts[i] << (2*i); // Radix-4 shift
                        end
                    end
                end
            end

            // Adder tree
            wire [15:0] engine_result;
            wire result_valid;
            
            AdderTree adder_tree (
                .clk(clk),
                .rst(rst),
                .partial_products(pp_reg),
                .valid_in(pp_valid),
                .accumulated_result(engine_result),
                .valid_out(result_valid)
            );

            // Output registration
            reg [15:0] result_reg;
            always @(posedge clk or posedge rst) begin
                if (rst) result_reg <= 0;
                else if (result_valid) result_reg <= engine_result;
            end

            assign results[eng] = result_reg;
        end
    endgenerate
endmodule