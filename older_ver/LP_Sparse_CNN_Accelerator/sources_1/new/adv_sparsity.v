module block_sparsity_encoder (
    input wire [31:0] weight_block,  // 4x8-bit weights
    output wire [3:0] block_mask,    // 1-bit per 8x8 block
    output wire [47:0] sparse_encoded // Booth encoded non-zero blocks only
);
    // Detect non-zero 8x8 blocks
    wire block0_nonzero = |weight_block[31:24];
    wire block1_nonzero = |weight_block[23:16];
    wire block2_nonzero = |weight_block[15:8];
    wire block3_nonzero = |weight_block[7:0];
    
    assign block_mask = {block3_nonzero, block2_nonzero, block1_nonzero, block0_nonzero};

    // Selective Booth encoding (only non-zero blocks)
    booth_pre_encoder encoder0 (
        .weight(block0_nonzero ? weight_block[31:24] : 8'b0),
        .booth_encoded(sparse_encoded[47:36])
    );
    // ... Instantiate for other 3 blocks
endmodule

module dynamic_sparsity_controller (
    input wire clk,
    input wire [7:0] activation_energy, // L1 norm of current input patch
    input wire [2:0] sparsity_target,   // Runtime config (0-7)
    output reg [7:0] dynamic_mask       // Updated per input
);
    // Activation energy thresholds (programmable)
    reg [7:0] threshold_lut [0:7];
    initial begin
        threshold_lut[0] = 8'hFF;  // No pruning
        threshold_lut[1] = 8'h80;  // 50% pruning
        // ... Set other thresholds
    end

    always @(posedge clk) begin
        dynamic_mask <= (activation_energy > threshold_lut[sparsity_target]) ? 
                        8'hFF : 8'h0F; // Example: prune 50% when energy low
    end
endmodule

module sparse_cnnaccelerator (
    // Existing ports
    ...
    input wire [2:0] sparsity_mode, // 000:channel, 001:block4x4, 010:dynamic
    input wire [7:0] input_energy    // For dynamic sparsity
);
    // New sparse control signals
    wire [3:0] block_masks [0:15];  // Per-engine block sparsity
    wire [7:0] dynamic_masks [0:15]; // Per-engine dynamic masks

    // Structural sparsity encoder array
    generate
        for (genvar eng = 0; eng < 16; eng++) begin
            block_sparsity_encoder enc (
                .weight_buffer[eng],
                .block_mask(block_masks[eng]),
                .sparse_encoded(engine_booth_encoded[eng])
            );
        end
    endgenerate

    // Dynamic sparsity controller
    dynamic_sparsity_controller dyn_ctrl (
        .clk(clk),
        .activation_energy(input_energy),
        .sparsity_target(sparsity_mode[2:0]),
        .dynamic_mask(global_dynamic_mask)
    );

    // Modified activation selector
    activation_selector #(
        .SUPPORT_BLOCK_SPARTSY(1),
        .SUPPORT_DYNAMIC(1)
    ) sel (
        .mask(block_masks[eng] | dynamic_masks[eng]), // Combined masks
        // ... other ports
    );
endmodule