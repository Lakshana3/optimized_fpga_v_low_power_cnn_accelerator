`timescale 1ns/1ps

module sparse_cnn_accelerator_top_tb();

    // === Parameters ===
    parameter CLK_PERIOD = 10;                 // 100 MHz clock period
    parameter NUM_ENGINES = 16;                // Total engines
    parameter NUM_BLOCKS = 8;                  // Blocks per engine
    parameter RESULTS_WIDTH = 2304;            // Output width = 16×8×18

    // === Testbench signals ===
    reg clk;                                   // Clock signal
    reg reset;                                 // Reset signal
    reg [639:0] weight_mask;                   // Packed weight+mask inputs
    reg [511:0] activations;                   // Packed activations
    wire [2303:0] results;                     // Output results from DUT

    // Test control
    integer error_count;                       // Error counter
    integer test_case;                         // Current test case index
    integer start_time;                        // Timestamp for test case

    // Loop variables (all declared here)
    integer i, eng, blk, idx;

    // Instantiate DUT
    sparse_cnn_accelerator_top dut (
        .clk(clk),
        .reset(reset),
        .weight_mask(weight_mask),
        .activations(activations),
        .results(results)
    );

    // === Clock generation (100 MHz) ===
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // Reset generation
    initial begin
        reset = 1'b1;
        //#(CLK_PERIOD*2.2);
        #20;                                    // Hold reset for 2 cycles
        reset = 1'b0;
        repeat (4) @(posedge clk);              // Allow system to stabilize
    end
    
    // === Periodic debug display ===
    always @(posedge clk) begin
        $display("T=%0t Reset=%b First Result=%h", $time, reset, results[17:0]);
    end

    // Test stimulus // === Main stimulus block ===
    initial begin
        $display("Starting Testbench");
        $dumpfile("waveform.vcd");
        $dumpvars(0, sparse_cnn_accelerator_top_tb);

        // Initialize input values
        weight_mask = 640'b0;
        activations = 512'b0;
        error_count = 0;
        test_case = 0;
        
        // Wait for reset deassertion
        wait(reset === 1'b0);

        // Test Case 1: 50% sparsity pattern
        test_case = 1;
        $display("\nTest Case 1: 50%% sparsity pattern");
        for (i = 0; i < 16; i = i + 1) begin
            weight_mask[i*40 +: 32] = {4{8'd1}};        // first 32 bits → weight
            weight_mask[i*40 + 32 +: 8] = 8'b10101010;  // next 8 bits  → mask
        end
        activations = {8{64'h0101010101010101}}; // All activations = 1
        start_time = $time;

        #(CLK_PERIOD*15); // Allow extra cycles for pipeline latency

        // Check outputs: Each result should be 4
        for (eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            for (blk = 0; blk < NUM_BLOCKS; blk = blk + 1) begin
                idx = (eng*8 + blk)*18;
                if (results[idx +: 18] !== 4) begin
                    $error("Engine %0d Block %0d: Got %0d, Expected %0d",
                          eng, blk, $signed(results[idx +: 18]), 4);
                    error_count = error_count + 1;
                end
            end
        end

            // Test Case 2: Random weights with 75% sparsity
            test_case = 2;
            $display("\nTest Case 2: Random weights with 75%% sparsity");
            for (i = 0; i < 16; i = i + 1) begin
                weight_mask[i*40 +: 8] = $random & 8'b00110011; // ~75% sparse
                weight_mask[i*40 + 8 +: 32] = {$random, $random}; // Random weights
                $display("T=%0t Reset=%b mask=%h weights=%h", $time, reset, weight_mask[i*40 +: 8], weight_mask[i*40 + 8 +: 32]);
            end
            activations = {$random, $random, $random, $random, 
                          $random, $random, $random, $random}; // Random acts
            $display("T=%0t Reset=%b activations=%h", $time, reset, activations);
            #(CLK_PERIOD*15);

        // Test Case 3: Max positive values // Max positive weights and activations
        test_case = 3;
        $display("\nTest Case 3: Max positive values");
        weight_mask = {16{40'hFF_7F7F7F7F}}; // mask=FF, weights=127
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}}; // all 255
        #(CLK_PERIOD*15);

        // Test Case 4: Min negative values // Min weights, zero activations
        test_case = 4;
        $display("\nTest Case 4: Min negative values");
        weight_mask = {16{40'h00_80808080}}; // mask=00, weights=-128
        activations = {8{64'h00_00_00_00_00_00_00_00}}; // all 0
        #(CLK_PERIOD*15);

        // Test Case 5: Fully sparse // (all masks = 0)
        test_case = 5;
        $display("\nTest Case 5: Fully sparse");
        weight_mask = 640'b0;
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}};
        #(CLK_PERIOD*15);

        // Verify all results should be 0
        for (eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            for (blk = 0; blk < NUM_BLOCKS; blk = blk + 1) begin
                idx = (eng*8 + blk)*18;
                if (results[idx +: 18] !== 0) begin
                    $error("Engine %0d Block %0d should be 0, got %0d",
                          eng, blk, $signed(results[idx +: 18]));
                    error_count = error_count + 1;
                end
            end
        end

        // Test Case 6: Fully dense // (all masks = 1)
        test_case = 6;
        $display("\nTest Case 6: Fully dense");
        weight_mask = {16{40'hFF_01010101}}; // all weights=1
        activations = {8{64'h0101010101010101}}; // all activations=1
        #(CLK_PERIOD*15);

        for (eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            for (blk = 0; blk < NUM_BLOCKS; blk = blk + 1) begin
                idx = (eng*8 + blk)*18;
                if (results[idx +: 18] !== 16) begin
                    $error("Engine %0d Block %0d: Got %0d, Expected %0d",
                          eng, blk, $signed(results[idx +: 18]), 16);
                    error_count = error_count + 1;
                end
            end
        end

        // 100 Random test cases
        $display("\nRunning 100 random test cases");
        for (i = 0; i < 100; i = i + 1) begin
            test_case = 7 + i;
            weight_mask = {$random, $random};
            activations = {$random, $random, $random, $random, 
                         $random, $random, $random, $random};
            #(CLK_PERIOD*10);
        end

        // Final report
        if (error_count == 0) begin
            $display("\nTESTBENCH PASSED - All test cases completed successfully");
        end else begin
            $display("\nTESTBENCH FAILED - %0d errors detected", error_count);
        end

        $finish;
    end

    // Result consistency checks
    always @(posedge clk) begin
        if (!reset) begin
            // Check reset behavior after a few cycles // After reset, all results should be 0
            if ($time > CLK_PERIOD*3) begin
                if (results !== {RESULTS_WIDTH{1'b0}}) begin
                    $error("Results not zero after reset");
                    error_count = error_count + 1;
                end
            end

            // Check for unknown values during operation // Catch unknown ('x') values
            if (^results === 1'bx) begin
                $error("Unknown values detected in results");
                error_count = error_count + 1;
            end
        end
    end
endmodule

/*`timescale 1ns/1ps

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

    // Test control
    integer error_count = 0;
    integer test_case = 0;
    integer start_time;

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

    // Reset generation
    initial begin
        reset = 1'b1;
        #(CLK_PERIOD*2.2);
        reset = 1'b0;
    end

    // Test stimulus
    initial begin
        $display("Starting Testbench");
        $dumpfile("waveform.vcd");
        $dumpvars(0, sparse_cnn_accelerator_top_tb);
        
        // Initialize
        weight_mask = 640'b0;
        activations = 512'b0;
        wait(reset === 1'b0);
        
        // Test Case 1: 50% sparsity pattern
        test_case = 1;
        $display("\nTest Case 1: 50% sparsity pattern");
        for (int i = 0; i < 16; i++) begin
            weight_mask[i*40 +: 8] = 8'b10101010;  // 50% sparsity
            weight_mask[i*40 + 8 +: 32] = {4{8'd1}}; // All weights = 1
        end
        activations = {8{64'h0101010101010101}}; // All activations = 1
        start_time = $time;
        
        // Expected: 4 MACs × (1 act × 1 weight) = 4 per block
        #(CLK_PERIOD*15); // Allow extra cycles for pipeline
        
        for (int eng = 0; eng < NUM_ENGINES; eng++) begin
            for (int blk = 0; blk < NUM_BLOCKS; blk++) begin
                automatic int idx = (eng*8 + blk)*18;
                automatic int expected = 4;
                if (results[idx +: 18] !== expected) begin
                    $error("Engine %0d Block %0d: Got %0d, Expected %0d",
                          eng, blk, $signed(results[idx +: 18]), expected);
                    error_count++;
                end
            end
        end
        
        // Test Case 2: Random weights with 75% sparsity
        test_case = 2;
        $display("\nTest Case 2: Random weights with 75% sparsity");
        for (int i = 0; i < 16; i++) begin
            weight_mask[i*40 +: 8] = $random & 8'b00110011; // ~75% sparse
            weight_mask[i*40 + 8 +: 32] = {$random, $random}; // Random weights
        end
        activations = {$random, $random, $random, $random, 
                      $random, $random, $random, $random}; // Random acts
        #(CLK_PERIOD*15);
        
        // Test Case 3: Max positive values
        test_case = 3;
        $display("\nTest Case 3: Max positive values");
        weight_mask = {16{40'hFF_7F7F7F7F}}; // mask=FF, weights=127
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}}; // all 255
        #(CLK_PERIOD*15);
        
        // Test Case 4: Min negative values
        test_case = 4;
        $display("\nTest Case 4: Min negative values");
        weight_mask = {16{40'h00_80808080}}; // mask=00, weights=-128
        activations = {8{64'h00_00_00_00_00_00_00_00}}; // all 0
        #(CLK_PERIOD*15);
        
        // Test Case 5: Fully sparse
        test_case = 5;
        $display("\nTest Case 5: Fully sparse");
        weight_mask = 640'b0;
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}};
        #(CLK_PERIOD*15);
        
        // Verify all results should be 0
        for (int eng = 0; eng < NUM_ENGINES; eng++) begin
            for (int blk = 0; blk < NUM_BLOCKS; blk++) begin
                automatic int idx = (eng*8 + blk)*18;
                if (results[idx +: 18] !== 0) begin
                    $error("Engine %0d Block %0d should be 0, got %0d",
                          eng, blk, $signed(results[idx +: 18]));
                    error_count++;
                end
            end
        end
        
        // Test Case 6: Fully dense
        test_case = 6;
        $display("\nTest Case 6: Fully dense");
        weight_mask = {16{40'hFF_01010101}}; // all weights=1
        activations = {8{64'h0101010101010101}}; // all activations=1
        #(CLK_PERIOD*15);
        
        // Expected: 4 MACs × (1 act × 1 weight) × 4 (since all masks are 1) = 16
        for (int eng = 0; eng < NUM_ENGINES; eng++) begin
            for (int blk = 0; blk < NUM_BLOCKS; blk++) begin
                automatic int idx = (eng*8 + blk)*18;
                automatic int expected = 16;
                if (results[idx +: 18] !== expected) begin
                    $error("Engine %0d Block %0d: Got %0d, Expected %0d",
                          eng, blk, $signed(results[idx +: 18]), expected);
                    error_count++;
                end
            end
        end
        
        // Random test cases
        $display("\nRunning 100 random test cases");
        for (int i = 0; i < 100; i++) begin
            test_case = 7 + i;
            weight_mask = {$random, $random};
            activations = {$random, $random, $random, $random, 
                         $random, $random, $random, $random};
            #(CLK_PERIOD*10);
        end
        
        // Final report
        if (error_count == 0) begin
            $display("\nTESTBENCH PASSED - All test cases completed successfully");
        end else begin
            $display("\nTESTBENCH FAILED - %0d errors detected", error_count);
        end
        
        $finish;
    end

    // Automatic result checking
    always @(posedge clk) begin
        if (!reset) begin
            // Check reset behavior
            if (reset === 1'b0 && $time > CLK_PERIOD*3) begin
                assert(results === {RESULTS_WIDTH{1'b0}})
                else begin
                    $error("Results not zero after reset");
                    error_count++;
                end
            end
            
            // Check for unknown values during operation
            if ($isunknown(results)) begin
                $error("Unknown values detected in results");
                error_count++;
            end
        end
    end
endmodule*/

/*`timescale 1ns/1ps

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

endmodule*/