module sparse_cnnaccelerator (
    input wire clk,
    input wire reset,
    input wire load_enable,          // Active high to load buffers
    input wire [639:0] weight_and_mask_buffer,  // 16x (32-bit weight + 8-bit mask)
    input wire [511:0] activation_buffer,      // 8x 64-bit activations
    output wire [2303:0] result_buffer         // 16 engines x 8 blocks x 18-bit = 2304 bits
);
    // Memory Buffers (Synthesizable Implementation)
    reg [31:0] weight_buffer [0:15];  // 16 engines
    reg [7:0] mask_buffer [0:15];     // 16 engines
    reg [63:0] activation_buffer_reg [0:7];  // 8 activation sets
	reg [17:0] result_buffer_reg [0:15];     // 16 engines
    // Buffer loading logic (synthesizable)
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            // Clear buffers on reset
            weight_buffer[0]  <= 32'b0; mask_buffer[0]  <= 8'b0;
            weight_buffer[1]  <= 32'b0; mask_buffer[1]  <= 8'b0;
            weight_buffer[2]  <= 32'b0; mask_buffer[2]  <= 8'b0;
            weight_buffer[3]  <= 32'b0; mask_buffer[3]  <= 8'b0;
            weight_buffer[4]  <= 32'b0; mask_buffer[4]  <= 8'b0;
            weight_buffer[5]  <= 32'b0; mask_buffer[5]  <= 8'b0;
            weight_buffer[6]  <= 32'b0; mask_buffer[6]  <= 8'b0;
            weight_buffer[7]  <= 32'b0; mask_buffer[7]  <= 8'b0;
            weight_buffer[8]  <= 32'b0; mask_buffer[8]  <= 8'b0;
            weight_buffer[9]  <= 32'b0; mask_buffer[9]  <= 8'b0;
            weight_buffer[10] <= 32'b0; mask_buffer[10] <= 8'b0;
            weight_buffer[11] <= 32'b0; mask_buffer[11] <= 8'b0;
            weight_buffer[12] <= 32'b0; mask_buffer[12] <= 8'b0;
            weight_buffer[13] <= 32'b0; mask_buffer[13] <= 8'b0;
            weight_buffer[14] <= 32'b0; mask_buffer[14] <= 8'b0;
            weight_buffer[15] <= 32'b0; mask_buffer[15] <= 8'b0;
    
            activation_buffer_reg[0] <= 64'b0;
            activation_buffer_reg[1] <= 64'b0;
            activation_buffer_reg[2] <= 64'b0;
            activation_buffer_reg[3] <= 64'b0;
            activation_buffer_reg[4] <= 64'b0;
            activation_buffer_reg[5] <= 64'b0;
            activation_buffer_reg[6] <= 64'b0;
            activation_buffer_reg[7] <= 64'b0;
        end else if (load_enable) begin
            // Load weights and masks manually
            weight_buffer[0]  <= weight_and_mask_buffer[0  +: 32]; mask_buffer[0]  <= weight_and_mask_buffer[32  +: 8];
            weight_buffer[1]  <= weight_and_mask_buffer[40 +: 32]; mask_buffer[1]  <= weight_and_mask_buffer[72  +: 8];
            weight_buffer[2]  <= weight_and_mask_buffer[80 +: 32]; mask_buffer[2]  <= weight_and_mask_buffer[112 +: 8];
            weight_buffer[3]  <= weight_and_mask_buffer[120 +: 32]; mask_buffer[3]  <= weight_and_mask_buffer[152 +: 8];
            weight_buffer[4]  <= weight_and_mask_buffer[160 +: 32]; mask_buffer[4]  <= weight_and_mask_buffer[192 +: 8];
            weight_buffer[5]  <= weight_and_mask_buffer[200 +: 32]; mask_buffer[5]  <= weight_and_mask_buffer[232 +: 8];
            weight_buffer[6]  <= weight_and_mask_buffer[240 +: 32]; mask_buffer[6]  <= weight_and_mask_buffer[272 +: 8];
            weight_buffer[7]  <= weight_and_mask_buffer[280 +: 32]; mask_buffer[7]  <= weight_and_mask_buffer[312 +: 8];
            weight_buffer[8]  <= weight_and_mask_buffer[320 +: 32]; mask_buffer[8]  <= weight_and_mask_buffer[352 +: 8];
            weight_buffer[9]  <= weight_and_mask_buffer[360 +: 32]; mask_buffer[9]  <= weight_and_mask_buffer[392 +: 8];
            weight_buffer[10] <= weight_and_mask_buffer[400 +: 32]; mask_buffer[10] <= weight_and_mask_buffer[432 +: 8];
            weight_buffer[11] <= weight_and_mask_buffer[440 +: 32]; mask_buffer[11] <= weight_and_mask_buffer[472 +: 8];
            weight_buffer[12] <= weight_and_mask_buffer[480 +: 32]; mask_buffer[12] <= weight_and_mask_buffer[512 +: 8];
            weight_buffer[13] <= weight_and_mask_buffer[520 +: 32]; mask_buffer[13] <= weight_and_mask_buffer[552 +: 8];
            weight_buffer[14] <= weight_and_mask_buffer[560 +: 32]; mask_buffer[14] <= weight_and_mask_buffer[592 +: 8];
            weight_buffer[15] <= weight_and_mask_buffer[600 +: 32]; mask_buffer[15] <= weight_and_mask_buffer[632 +: 8];
    
            // Load activations manually
            activation_buffer_reg[0] <= activation_buffer[0 +: 64];
            activation_buffer_reg[1] <= activation_buffer[64 +: 64];
            activation_buffer_reg[2] <= activation_buffer[128 +: 64];
            activation_buffer_reg[3] <= activation_buffer[192 +: 64];
            activation_buffer_reg[4] <= activation_buffer[256 +: 64];
            activation_buffer_reg[5] <= activation_buffer[320 +: 64];
            activation_buffer_reg[6] <= activation_buffer[384 +: 64];
            activation_buffer_reg[7] <= activation_buffer[448 +: 64];
        end
    end
    // 16 Engine Instances with Proper Output Mapping
    genvar eng, blk;
    generate
        for (eng=0; eng<16; eng=eng+1) begin : ENGINES
            // Each engine has 8 blocks
            wire [17:0] engine_results [0:7];  // 8 blocks x 18-bit
            // Shared Booth pre-encoder per engine
            wire [47:0] booth_encoded;
            booth_pre_encoder encoder (
                .weight(weight_buffer[eng]),
                .booth_encoded(booth_encoded)
            );
            // 8 Block Instances per engine
            for (blk=0; blk<8; blk=blk+1) begin : BLOCKS
                // Activation selector
                wire [31:0] selected_act;
                activation_selector selector (
                    .clk(clk),
                    .reset(reset),
                    .mask(mask_buffer[eng]),
                    .activations(activation_buffer_reg[blk]),  // Vertical sharing
                    .selected_act(selected_act)
                );
                // Block MAC unit
                block_mac_unit mac_block (
                    .booth_encoded(booth_encoded),
                    .selected_act(selected_act),
                    .block_result(engine_results[blk])
                );
            end
            // Output mapping
            for (blk=0; blk<8; blk=blk+1) begin
                assign result_buffer[(eng*8*18) + (blk*18) +: 18] = engine_results[blk];
            end
        end
    endgenerate
endmodule


/*module sparse_cnnaccelerator (
    input wire clk,
    input wire reset,
    input wire [639:0] weight_and_mask_buffer,  // 16x (32-bit weight + 8-bit mask)
    input wire [511:0] activation_buffer,      // 8x 64-bit activations
    output wire [2303:0] result_buffer          // 16x18-bit results
);
    // =============================================
    // Memory Buffers (BRAM Implementation)
    // =============================================
    // Weight and mask buffer (640 bits = 16 engines x (32+8)) 
    reg [31:0] weight_buffer [0:15];  // 16 engines
    reg [7:0] mask_buffer [0:15];     // 16 engines
    // Activation buffer (512 bits = 8x64)
    reg [63:0] activation_buffer_reg [0:7];  // 8 activation sets
    // Result buffer (288 bits = 16x18)
    reg [17:0] result_buffer_reg [0:15];     // 16 engines
    // Initialize buffers
    integer i;
    initial begin //The initial block won’t synthesize in hardware (FPGA/ASIC). You must replace this with logic that loads the data.
        for (i=0; i<16; i=i+1) begin
            weight_buffer[i] = weight_and_mask_buffer[40*i +: 32];
            mask_buffer[i] = weight_and_mask_buffer[40*i+32 +: 8];
        end
        
        for (i=0; i<8; i=i+1) begin
            activation_buffer_reg[i] = activation_buffer[64*i +: 64];
        end
    end
    // =============================================
    // 16 Engine Instances
    // =============================================
    genvar eng;
    generate
        for (eng=0; eng<16; eng=eng+1) begin : ENGINES
            // Each engine has 8 blocks
            wire [17:0] engine_results [0:7];  // 8 blocks x 18-bit
            
            // Booth pre-encoder (shared across all blocks in engine)
            wire [47:0] booth_encoded;
            booth_pre_encoder encoder (
                .weight(weight_buffer[eng]),
                .booth_encoded(booth_encoded)
            );
            // 8 Block Instances
            genvar blk;
            for (blk=0; blk<8; blk=blk+1) begin : BLOCKS
                // Each block gets:
                // - Same 48-bit encoded weight (shared in engine)
                // - Same 8-bit mask (shared in engine)
                // - Different 64-bit activation (shared across engines)
                // Activation selector
                wire [31:0] selected_act;
                activation_selector selector (
                    .clk(clk),
                    .reset(reset),
                    .mask(mask_buffer[eng]),
                    .activations(activation_buffer_reg[blk]),  // Vertical sharing
                    .selected_act(selected_act)
                );
                // Block MAC unit
                block_mac_unit mac_block (
                    .booth_encoded(booth_encoded),
                    .selected_act(selected_act),
                    .block_result(engine_results[blk])
                );
            end
            // Engine output
            // Assign each block's result to output buffer (8 results per engine)
			assign result_buffer[18*eng +: 18] = engine_results[0]; // First block -> first output
			// Note: You'll need to expand result_buffer to 16x8x18 = 2304 bits
        end
    endgenerate
    // =============================================
    // Output Assignment
    // =============================================
    genvar out;
    generate
        for (out=0; out<16; out=out+1) begin : OUTPUT
            assign result_buffer[18*out +: 18] = result_buffer_reg[out];
        end
    endgenerate
endmodule*/