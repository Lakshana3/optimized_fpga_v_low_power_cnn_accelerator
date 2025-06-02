`timescale 1ns/1ps

module sparse_cnn_accelerator_top_tb();

    // === Parameters ===
    parameter CLK_PERIOD = 10;                 // 100 MHz clock period
    parameter PIPELINE_DEPTH = 8;
    parameter NUM_ENGINES = 16;                // Total engines
    parameter NUM_BLOCKS = 8;                  // Blocks per engine

    // === Testbench signals ===
    reg clk;                                   // Clock signal
    reg reset;                                 // Reset signal
    reg [639:0] weight_mask;                   // Packed weight+mask inputs
    reg [511:0] activations;                   // Packed activations
    wire [2303:0] results;                     // Output results from DUT

    // Test control
    integer error_count = 0;                   // Error counter
    integer test_case = 0;
    integer cycle_count = 0;
    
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
        #100;
        //#(CLK_PERIOD*2.2);
        //#20;                                    // Hold reset for 2 cycles
        reset = 1'b0;
        $display("[T=%0t] Reset released", $time);
        //repeat (4) @(posedge clk);              // Allow system to stabilize
    end
    
    // Cycle counter
    always @(posedge clk) begin
        if (reset) cycle_count <= 0;
        else cycle_count <= cycle_count + 1;
    end

    // Test stimulus // === Main stimulus block ===
    initial begin
        
        $display("\nStarting Testbench");
        $dumpfile("waveform.vcd");
        $dumpvars(0, sparse_cnn_accelerator_top_tb);

        // Initialize input values
        weight_mask = 640'b0;
        activations = 512'b0;
        #200; // Wait for reset

        // Test Case 1: Basic 50% Sparsity
        test_case = 1;
        $display("\nTest Case 1: Basic 50%% Sparsity Pattern");
        weight_mask = {16{40'hAA_01010101}}; // Alternate sparsity
        activations = {8{64'h0101010101010101}}; // All 1's
        #(CLK_PERIOD * (PIPELINE_DEPTH + 2));
        verify_results(4); // Expected value: 4
        
        // Test Case 2: Maximum Positive Values
        test_case = 2;
        $display("\nTest Case 2: Maximum Positive Values");
        weight_mask = {16{40'hFF_7F7F7F7F}}; // All weights = 127
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}}; // All 255's
        #(CLK_PERIOD * (PIPELINE_DEPTH + 2));
        verify_results(-1532); // Expected truncated value
        
        // Test Case 3: Minimum Negative Values
        test_case = 3;
        $display("\nTest Case 3: Minimum Negative Values");
        weight_mask = {16{40'h00_80808080}}; // All weights = -128
        activations = {8{64'h00_00_00_00_00_00_00_00}}; // All 0's
        #(CLK_PERIOD * (PIPELINE_DEPTH + 2));
        verify_results(0);
        
        // Test Case 4: Fully Sparse
        test_case = 4;
        $display("\nTest Case 4: Fully Sparse");
        weight_mask = 640'b0; // All masks = 0
        activations = {8{64'hFF_FF_FF_FF_FF_FF_FF_FF}};
        #(CLK_PERIOD * (PIPELINE_DEPTH + 2));
        verify_results(0);
        
        // Test Case 5: Fully Dense
        test_case = 5;
        $display("\nTest Case 5: Fully Dense");
        weight_mask = {16{40'hFF_01010101}}; // All weights = 1
        activations = {8{64'h0101010101010101}}; // All 1's
        #(CLK_PERIOD * (PIPELINE_DEPTH + 2));
        verify_results(16);
        
        // Final Report
        #100;
        if (error_count == 0) 
            $display("\nTEST PASSED - All test cases completed successfully");
        else
            $display("\nTEST FAILED - %0d errors detected", error_count);
        
        $finish;
    end
    
    // Verification Task
    task verify_results;
        input integer expected_value;
        integer idx;
        integer actual_value;
    begin
        for (integer eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            for (integer blk = 0; blk < NUM_BLOCKS; blk = blk + 1) begin
                idx = (eng * 8 + blk) * 18;
                actual_value = $signed(results[idx +: 18]);
                
                if (actual_value !== expected_value) begin
                    $error("Engine %0d Block %0d: Got %0d, Expected %0d",
                          eng, blk, actual_value, expected_value);
                    error_count = error_count + 1;
                end
            end
        end
        $display("Verified all blocks - Expected value: %0d", expected_value);
    end
    endtask
    
    // Monitoring
    always @(posedge clk) begin
        if (!reset) begin
            // Check for unknown values
            if (^results === 1'bx) begin
                $error("Unknown values detected in results!");
                error_count = error_count + 1;
            end
            
            // Pipeline fill check
            if (cycle_count == PIPELINE_DEPTH) begin
                if (results !== 2304'b0) begin
                    $error("Results not cleared after reset");
                    error_count = error_count + 1;
                end
            end
        end
    end
    
    // Debug output
    initial begin
        forever begin
            @(posedge clk);
            $display("[%0t] Cycle %0d: First result = %0d", 
                    $time, cycle_count, $signed(results[17:0]));
        end
    end
    
endmodule