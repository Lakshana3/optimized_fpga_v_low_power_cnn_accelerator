`timescale 1ns/1ps

module sparse_cnn_accelerator_top_tb();

    // Parameters
    parameter CLK_PERIOD = 10; // 100 MHz clock
    parameter NUM_ENGINES = 16;
    parameter NUM_BLOCKS = 8;
    parameter RESULTS_WIDTH = 2304;

    // Signals
    reg clk;
    reg reset;
    reg [639:0] weight_mask;
    reg [511:0] activations;
    wire [2303:0] results;

    // Instantiate DUT
    sparse_cnn_accelerator_top dut (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask),
        .activations(activations),
        .results(results)
    );

    // Clock generation
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // Test stimulus
    integer i, eng, blk;
    initial begin
        // Initialize inputs
        reset = 1'b1;
        weight_mask = 640'b0;
        activations = 512'b0;
        
        // Reset sequence
        #(CLK_PERIOD*2);
        reset = 1'b0;
        #(CLK_PERIOD);
        
        // Test Case 1: Simple test with 50% sparsity
        $display("Test Case 1: 50% sparsity pattern");
        for (i = 0; i < 16; i = i + 1) begin
            // Alternate 1s and 0s in mask (50% sparsity)
            weight_mask[i*40 +: 8] = 8'b10101010;
            // Simple weight pattern (incrementing values)
            weight_mask[i*40 + 8 +: 32] = {4{8'd1}};
        end
        // Simple activation pattern (all 1s)
        activations = {8{64'h0101010101010101}};
        
        #(CLK_PERIOD*10); // Allow 10 cycles for processing
        
        // Check results
        for (eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            for (blk = 0; blk < NUM_BLOCKS; blk = blk + 1) begin
                automatic int result_idx = eng*144 + blk*18;
                $display("Engine %0d Block %0d: Result = %0d (0x%04x)", 
                         eng, blk, 
                         $signed(results[result_idx +: 18]),
                         results[result_idx +: 18]);
            end
        end
        
        // Test Case 2: Random weights with 75% sparsity
        $display("\nTest Case 2: Random weights with 75% sparsity");
        for (i = 0; i < 16; i = i + 1) begin
            // Random 75% sparsity mask (average 2 non-zeros per 8)
            weight_mask[i*40 +: 8] = $random & 8'b00110011;
            // Random weights between -128 and 127
            weight_mask[i*40 + 8 +: 32] = {$random, $random};
        end
        // Random activations between 0 and 255
        activations = {$random, $random, $random, $random, 
                      $random, $random, $random, $random};
        
        #(CLK_PERIOD*10);
        
        // Test Case 3: Edge cases
        $display("\nTest Case 3: Edge cases");
        // Maximum positive values
        weight_mask = {16{40'hFF_7F7F7F7F}}; // mask=FF, weights=127
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}}; // all 255
        
        #(CLK_PERIOD*10);
        
        // Minimum negative values
        weight_mask = {16{40'h00_80808080}}; // mask=00, weights=-128
        activations = {8{64'h00_00_00_00_00_00_00_00}}; // all 0
        
        #(CLK_PERIOD*10);
        
        // Test Case 4: Fully sparse (all zeros)
        $display("\nTest Case 4: Fully sparse");
        weight_mask = 640'b0;
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}};
        
        #(CLK_PERIOD*10);
        
        // Test Case 5: Fully dense (no sparsity)
        $display("\nTest Case 5: Fully dense");
        weight_mask = {16{40'hFF_01010101}}; // all weights=1
        activations = {8{64'h0101010101010101}}; // all activations=1
        
        #(CLK_PERIOD*10);
        
        // End simulation
        $display("\nAll test cases completed");
        $finish;
    end

    // Waveform dumping (for debugging)
    initial begin
        $dumpfile("sparse_cnn_accelerator_top_tb.vcd");
        $dumpvars(0, sparse_cnn_accelerator_top_tb);
    end

    // Automatic checking of results (optional)
    // This can be expanded based on expected results
    always @(posedge clk) begin
        if (!reset) begin
            // Add checks here for specific test cases
            // Example:
            // if (weight_mask == ...) begin
            //     assert(results[18:0] === expected_value);
            // end
        end
    end

endmodule