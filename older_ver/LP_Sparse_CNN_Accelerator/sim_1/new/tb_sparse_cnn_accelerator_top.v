`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07.04.2025 13:57:19
// Design Name: 
// Module Name: tb_sparse_cnn_accelerator_top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module tb_sparse_cnn_accelerator_top();

    // Parameters
    parameter CLK_PERIOD = 10; // 100 MHz clock
    parameter NUM_ENGINES = 16;
    parameter NUM_BLOCKS_PER_ENGINE = 8;
    parameter RESULT_WIDTH = 18;

    // Signals
    reg clk;
    reg reset;
    reg [639:0] weight_mask;
    reg [511:0] activations;
    wire [2303:0] results;
    
    // Test control variables
    integer test_case;
    integer error_count;
    integer i, j;
    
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
        #(CLK_PERIOD * 2) reset = 1'b0;
    end

    // Main test sequence
    initial begin
        // Initialize
        weight_mask = 640'b0;
        activations = 512'b0;
        error_count = 0;
        test_case = 0;
        
        // Wait for reset
        wait(reset === 1'b0);
        #(CLK_PERIOD);
        
        // Test Case 1: Basic known values (50% sparsity)
        test_case = 1;
        $display("[%0t] TEST CASE %0d: Basic known values (50%% sparsity)", $time, test_case);
        
        // Set weights and masks
        for (i = 0; i < 16; i = i + 1) begin
            weight_mask[40*i +: 32] = {4{8'h01 * (i+1)}};
            weight_mask[40*i + 32 +: 8] = 8'b10101010;
        end
        
        // Set activations
        for (i = 0; i < 8; i = i + 1) begin
            activations[64*i +: 64] = {8{8'h01 * (i+1)}};
        end
        
        // Wait and verify
        #(CLK_PERIOD * 4);
        verify_results();
        
        // Test Case 2: Random values (87.5% sparsity)
        test_case = 2;
        $display("[%0t] TEST CASE %0d: Random values (87.5%% sparsity)", $time, test_case);
        
        // Random weights and sparse masks
        for (i = 0; i < 16; i = i + 1) begin
            weight_mask[40*i +: 32] = {$random, $random};
            weight_mask[40*i + 32 +: 8] = 8'b00010001;
        end
        
        // Random activations
        activations = {$random, $random, $random, $random};
        
        #(CLK_PERIOD * 3);
        verify_results();
        
        // Test Case 3: All zeros
        test_case = 3;
        $display("[%0t] TEST CASE %0d: All zeros", $time, test_case);
        
        weight_mask = 640'b0;
        activations = 512'b0;
        
        #(CLK_PERIOD * 3);
        verify_results();
        
        // Test Case 4: All ones
        test_case = 4;
        $display("[%0t] TEST CASE %0d: All ones", $time, test_case);
        
        weight_mask = {640{1'b1}};
        activations = {512{1'b1}};
        
        #(CLK_PERIOD * 3);
        verify_results();
        
        // Test Case 5: Specific pattern test
        test_case = 5;
        $display("[%0t] TEST CASE %0d: Specific pattern test", $time, test_case);
        
        // Configure specific weights/activations
        for (i = 0; i < 16; i = i + 1) begin
            weight_mask[40*i +: 32] = 32'hA5A5A5A5;
            weight_mask[40*i + 32 +: 8] = (i < 8) ? 8'b11110000 : 8'b00001111;
        end
        
        for (i = 0; i < 8; i = i + 1) begin
            activations[64*i +: 64] = {8{8'hFF >> i}};
        end
        
        #(CLK_PERIOD * 4);
        verify_results();
        
        // Final report
        $display("\nTEST SUMMARY:");
        $display("Total test cases run: %0d", test_case);
        $display("Total errors detected: %0d", error_count);
        
        if (error_count == 0) begin
            $display("SUCCESS: All test cases passed!");
        end else begin
            $display("FAILURE: %0d errors detected", error_count);
        end
        
        $finish;
    end

    // Verification task with expected result calculation
    task verify_results;
        reg [17:0] expected_result;
        reg [17:0] actual_result;
        integer eng, blk, k;
        reg [7:0] current_weight;
        reg [7:0] current_act;
        reg [7:0] mask;
        integer weight_index;
        integer act_index;
        integer non_zero_count;
    begin
        $display("[%0t] Verifying results for Test Case %0d...", $time, test_case);
        
        for (eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            // Get mask for this engine
            mask = weight_mask[40*eng + 32 +: 8];
            
            for (blk = 0; blk < NUM_BLOCKS_PER_ENGINE; blk = blk + 1) begin
                actual_result = results[144*eng + 18*blk +: 18];
                
                // Basic validity check
                if (actual_result === 18'bx || actual_result === 18'bz) begin
                    $display("ERROR: Engine %0d Block %0d has invalid result: %h", eng, blk, actual_result);
                    error_count = error_count + 1;
                    continue;
                end
                
                // Calculate expected result for non-trivial test cases
                if (test_case != 3 && test_case != 4) begin
                    expected_result = 0;
                    non_zero_count = 0;
                    
                    // Check each weight position
                    for (k = 0; k < 8; k = k + 1) begin
                        if (mask[k]) begin
                            // Get corresponding weight (4 weights per engine)
                            weight_index = k / 2; // 2 activations per weight
                            current_weight = weight_mask[40*eng + 8*weight_index +: 8];
                            
                            // Get corresponding activation
                            act_index = blk; // Same block position across engines
                            current_act = activations[64*act_index + 8*k +: 8];
                            
                            // Multiply and accumulate
                            expected_result = expected_result + (current_weight * current_act);
                            non_zero_count = non_zero_count + 1;
                            
                            // Only process 4 activations per block (as per design)
                            if (non_zero_count >= 4) break;
                        end
                    end
                    
                    // Compare with actual result
                    if (actual_result !== expected_result) begin
                        $display("ERROR: Engine %0d Block %0d - Expected: %h, Actual: %h", 
                                 eng, blk, expected_result, actual_result);
                        error_count = error_count + 1;
                    end
                end
            end
        end
        
        $display("[%0t] Verification complete for Test Case %0d", $time, test_case);
    end
    endtask

    // Coverage collection
    covergroup sparsity_cg @(posedge clk);
        coverpoint test_case {
            bins test_cases[] = {[1:5]};
        }
        
        coverpoint weight_mask[32 +: 8] { // Sample one mask
            bins low_sparsity = {[8'h00:8'h0F]};
            bins medium_sparsity = {[8'h10:8'h3F]};
            bins high_sparsity = {[8'h40:8'hFF]};
        }
    endgroup
    
    sparsity_cg cg = new;

    // Waveform dumping
    initial begin
        if ($test$plusargs("dump")) begin
            $dumpfile("waves/tb_sparse_cnn_accelerator_top.vcd");
            $dumpvars(0, tb_sparse_cnn_accelerator_top);
        end
    end

    // Timeout
    initial begin
        #1000000;
        $display("Error: Simulation timed out");
        $finish;
    end

endmodule
