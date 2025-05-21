`timescale 1ns/1ps
module tb_sparse_cnnaccelerator();
    // Parameters
    localparam CLK_PERIOD = 10;  // 100 MHz clock
    localparam NUM_ENGINES = 16;
    localparam BLOCKS_PER_ENGINE = 8;
    // Signals
    reg clk;
    reg reset;
    reg load_enable;
    reg [639:0] weight_and_mask_buffer;
    reg [511:0] activation_buffer;
    wire [2303:0] result_buffer;
    // Instantiate DUT
    sparse_cnnaccelerator dut (
        .clk(clk),
        .reset(reset),
        .load_enable(load_enable),
        .weight_and_mask_buffer(weight_and_mask_buffer),
        .activation_buffer(activation_buffer),
        .result_buffer(result_buffer)
    );
    // Clock generation
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    // Test stimulus
    initial begin
        // Initialize
        reset = 1;
        load_enable = 0;
        weight_and_mask_buffer = 0;
        activation_buffer = 0;
        // Reset sequence
        #(CLK_PERIOD*2);
        reset = 0;
        // Test Case 1: Dense computation (0% sparsity)
        $display("\nTest Case 1: Dense Computation");
        load_test_data(1.0);  // 0% sparsity
        verify_results(1.0);
        // Test Case 2: 50% sparsity
        $display("\nTest Case 2: 50 percent Sparsity");
        load_test_data(0.5);  // 50% sparsity
        verify_results(0.5);
        // Test Case 3: 75% sparsity
        $display("\nTest Case 3: 75 percent Sparsity");
        load_test_data(0.75); // 75% sparsity
        verify_results(0.75);
        // Test Case 4: 87.5% sparsity (paper's max case)
        $display("\nTest Case 4: 87.5 percent Sparsity");
        load_test_data(0.875); // 87.5% sparsity
        verify_results(0.875);
        $display("\nAll tests completed!");
        $finish;
    end
    // Task to load test data with configurable sparsity
    task load_test_data;
        input real sparsity;  // 0.0 to 1.0
        integer i, j;
        reg [31:0] weight;
        reg [7:0] mask;
    begin
        // Generate weights and masks with specified sparsity
        for (i = 0; i < NUM_ENGINES; i = i + 1) begin
            // Create a weight pattern (alternating 0xAA and 0x55)
            weight = {8'hAA, 8'h55, 8'hAA, 8'h55};
            // Create mask with specified sparsity
            mask = 8'b0;
            for (j = 0; j < 8; j = j + 1) begin
                if ($urandom_range(0, 999) >= (sparsity * 1000.0)) begin
                    mask[j] = 1'b1;  // Active weight
                end
            end
            // Special case for dense (all active)
            if (sparsity == 1.0) mask = 8'b11111111;
            weight_and_mask_buffer[40*i +: 32] = weight;
            weight_and_mask_buffer[40*i+32 +: 8] = mask;
        end
        // Generate activation pattern (incrementing values)
		for (i = 0; i < 8; i = i + 1) begin
			activation_buffer[64*i +: 64] = {8{(i+1) & 8'hFF}};  // 8 copies of (i+1)
		end
        // Load the data
        load_enable = 1;
        @(posedge clk);
        load_enable = 0;
        // Wait for computation (2 cycles for <50% sparsity)
        if (sparsity >= 0.5)
            #(CLK_PERIOD*2);
        else
            #(CLK_PERIOD*4);
    end
    endtask
    // Task to verify results
    task verify_results;
        input real expected_sparsity;
        integer i, j, active_count;
        reg [17:0] expected_result;
        reg [7:0] current_mask;
    begin
        for (i = 0; i < NUM_ENGINES; i = i + 1) begin
            current_mask = weight_and_mask_buffer[40*i+32 +: 8];
            for (j = 0; j < BLOCKS_PER_ENGINE; j = j + 1) begin
                // Calculate expected result based on mask and activations
                active_count = $countones(current_mask);
                expected_result = calculate_expected(
                    weight_and_mask_buffer[40*i +: 32],
                    activation_buffer[64*j +: 64],
                    current_mask
                );
                // Verify
                if (result_buffer[(i*8 + j)*18 +: 18] !== expected_result) begin
                    $display("ERROR: Engine %0d Block %0d - Expected %h, Got %h",
                             i, j, expected_result, result_buffer[(i*8 + j)*18 +: 18]);
                    $display("  Weight: %h", weight_and_mask_buffer[40*i +: 32]);
                    $display("  Activation: %h", activation_buffer[64*j +: 64]);
                    $display("  Mask: %b", current_mask);
                end
                else begin
                    $display("PASS: Engine %0d Block %0d - Result %h (Sparsity: %0d%%)",
                             i, j, expected_result, (1.0 - (active_count/8.0))*100.0);
                end
            end
        end
    end
    endtask
    // Function to calculate expected result
    function [17:0] calculate_expected;
        input [31:0] weight;
        input [63:0] activation;
        input [7:0] mask;
        integer i;
        reg [17:0] sum;
        reg [15:0] partial;
    begin
        sum = 0;
        for (i = 0; i < 8; i = i + 1) begin
            if (mask[i]) begin
                partial = weight[8*i +: 8] * activation[8*i +: 8];
                sum = sum + partial;
            end
        end
        calculate_expected = sum;
    end
    endfunction
    // Waveform dumping
    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, tb_sparse_cnnaccelerator);
    end	
endmodule