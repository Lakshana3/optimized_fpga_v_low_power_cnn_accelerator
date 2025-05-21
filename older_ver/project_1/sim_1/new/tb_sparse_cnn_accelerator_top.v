`timescale 1ns / 1ps

module tb_sparse_cnn_accelerator_top;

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
        weight_mask = 640'b0;
        activations = 512'b0;
        error_count = 0;
        test_case = 0;

        wait (reset == 1'b0);
        #(CLK_PERIOD);

        // Test Case 1: Basic known values (50% sparsity)
        test_case = 1;
        $display("[%t] TEST CASE %0d: Basic known values (50%% sparsity)", $time, test_case);
        for (i = 0; i < 16; i = i + 1) begin
            for (j = 0; j < 4; j = j + 1)
                set_bits(weight_mask, (40*i + 8*j), 8, (i+1));
            set_bits(weight_mask, (40*i + 32), 8, 8'b10101010);
        end
        for (i = 0; i < 8; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                set_bits(activations, (64*i + 8*j), 8, (i+1));

        #(CLK_PERIOD * 4);
        verify_results();

        // Test Case 2: Random values (87.5% sparsity)
        test_case = 2;
        $display("[%t] TEST CASE %0d: Random values (87.5%% sparsity)", $time, test_case);
        for (i = 0; i < 16; i = i + 1) begin
            set_bits(weight_mask, 40*i, 32, $random ^ $random);
            set_bits(weight_mask, 40*i + 32, 8, 8'b00010001);
        end
        activations = $random ^ $random ^ $random ^ $random;
        #(CLK_PERIOD * 3);
        verify_results();

        // Test Case 3: All zeros
        test_case = 3;
        $display("[%t] TEST CASE %0d: All zeros", $time, test_case);
        weight_mask = 640'b0;
        activations = 512'b0;
        #(CLK_PERIOD * 3);
        verify_results();

        // Test Case 4: All ones
        test_case = 4;
        $display("[%t] TEST CASE %0d: All ones", $time, test_case);
        weight_mask = ~640'b0;
        activations = ~512'b0;
        #(CLK_PERIOD * 3);
        verify_results();

        // Test Case 5: Specific pattern test
        test_case = 5;
        $display("[%t] TEST CASE %0d: Specific pattern test", $time, test_case);
        for (i = 0; i < 16; i = i + 1) begin
            set_bits(weight_mask, 40*i, 32, 32'hA5A5A5A5);
            if (i < 8)
                set_bits(weight_mask, 40*i + 32, 8, 8'b11110000);
            else
                set_bits(weight_mask, 40*i + 32, 8, 8'b00001111);
        end
        for (i = 0; i < 8; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                set_bits(activations, 64*i + 8*j, 8, 8'hFF >> i);

        #(CLK_PERIOD * 4);
        verify_results();

        // Final report
        $display("\nTEST SUMMARY:");
        $display("Total test cases run: %0d", test_case);
        $display("Total errors detected: %0d", error_count);
        if (error_count == 0)
            $display("SUCCESS: All test cases passed!");
        else
            $display("FAILURE: %0d errors detected", error_count);

        $finish;
    end

    // Task: Verification logic
    task verify_results;
        reg [17:0] expected_result;
        reg [17:0] actual_result;
        reg [7:0] current_weight;
        reg [7:0] current_act;
        reg [7:0] mask;
        integer eng, blk, k;
        integer weight_index, act_index;
        integer non_zero_count;
    begin
        $display("[%t] Verifying results for Test Case %0d...", $time, test_case);
        for (eng = 0; eng < NUM_ENGINES; eng = eng + 1) begin
            mask = get_bits(weight_mask, 40*eng + 32, 8);
            for (blk = 0; blk < NUM_BLOCKS_PER_ENGINE; blk = blk + 1) begin
                actual_result = get_bits(results, 144*eng + 18*blk, 18);

                if ((^actual_result) === 1'bx || (^actual_result) === 1'bz) begin
                    $display("ERROR: Engine %0d Block %0d has invalid result: %h", eng, blk, actual_result);
                    error_count = error_count + 1;
                end else if (test_case != 3 && test_case != 4) begin
                    expected_result = 0;
                    non_zero_count = 0;

                    for (k = 0; k < 8; k = k + 1) begin
                        if (mask[k]) begin
                            weight_index = k / 2;
                            current_weight = get_bits(weight_mask, 40*eng + 8*weight_index, 8);
                            act_index = blk;
                            current_act = get_bits(activations, 64*act_index + 8*k, 8);
                            expected_result = expected_result + (current_weight * current_act);
                            non_zero_count = non_zero_count + 1;
                            if (non_zero_count >= 4)
                                k = 8; // exit loop manually
                        end
                    end

                    if (actual_result !== expected_result) begin
                        $display("ERROR: Engine %0d Block %0d - Expected: %h, Actual: %h",
                                 eng, blk, expected_result, actual_result);
                        error_count = error_count + 1;
                    end
                end
            end
        end
        $display("[%t] Verification complete for Test Case %0d", $time, test_case);
    end
    endtask

    // Helper task: Set bits (Verilog version of `+:`)
    task set_bits;
        output reg [639:0] vec;
        input integer start;
        input integer width;
        input [31:0] value;
        integer b;
    begin
        for (b = 0; b < width; b = b + 1)
            vec[start + b] = value[b];
    end
    endtask

    // Helper function: Get bits
    function [31:0] get_bits;
        input [2303:0] vec;
        input integer start;
        input integer width;
        integer b;
    begin
        get_bits = 0;
        for (b = 0; b < width; b = b + 1)
            get_bits[b] = vec[start + b];
    end
    endfunction

endmodule
