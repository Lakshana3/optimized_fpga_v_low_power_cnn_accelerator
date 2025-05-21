module mask_generator (
    input wire [31:0] weight,       // 4x 8-bit weights
    output wire [7:0] mask          // 8-bit mask (1=non-zero, 0=zero)
);
    // Check each weight byte for non-zero values
    assign mask[0] = |weight[7:0];    // W0 non-zero?
    assign mask[1] = |weight[15:8];   // W1 non-zero?
    assign mask[2] = |weight[23:16];  // W2 non-zero?
    assign mask[3] = |weight[31:24];  // W3 non-zero?
    
    // For blocks with more weights, we would continue:
    // assign mask[4] = |weight[39:32];
    // etc. up to mask[7]
    
    // For this implementation, we'll set upper bits to 0
    // since the paper mentions 4 MACs per block
    assign mask[7:4] = 4'b0;
endmodule