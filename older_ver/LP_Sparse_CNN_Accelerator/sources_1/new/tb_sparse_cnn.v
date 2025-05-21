`timescale 1ns/1ps
`include "accelerator_types.vh"

module tb_Sparse_CNN_Accelerator();

    // =============================================
    // Parameters and Signal Declarations
    // =============================================
    parameter NUM_ENGINES = 16;
    parameter NUM_BLOCKS = 8;
    parameter WEIGHT_WIDTH = 32;
    parameter MASK_WIDTH = 8;
    parameter ACT_WIDTH = 64;
    
    // Clock and reset
    reg clk;
    reg rst;
    
    // DUT Inputs
    reg [639:0] weight_mask_buffer;  // 16x(32b weight + 8b mask)
    reg [511:0] activation_buffer;   // 8x64b activations
    reg load_weights;
    reg load_activations;
    reg start;
    
    // DUT Outputs
    wire [15:0][31:0] output_channel;
    wire done;
    
    // Test Control
    integer test_num;
    integer error_count;
    integer cycle_count;
    integer start_time;
    
    // Expected results storage
    reg [31:0] expected_results [0:15];

    // =============================================
    // DUT Instantiation
    // =============================================
    Sparse_CNN_Accelerator dut (
        .clk(clk),
        .rst(rst),
        .weight_mask_buffer(weight_mask_buffer),
        .activation_buffer(activation_buffer),
        .load_weights(load_weights),
        .load_activations(load_activations),
        .start(start),
        .output_channel(output_channel),
        .done(done)
    );

    // =============================================
    // Clock Generation (100MHz)
    // =============================================
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // =============================================
    // Main Test Sequence
    // =============================================
    initial begin
        $dumpfile("sparse_cnn.vcd");
        $dumpvars(0, tb_Sparse_CNN_Accelerator);
        
        // Initialize
        initialize_test();
        
        // Test Case 1: High Sparsity (>=50%)
        test_num = 1;
        $display("\n[%0t] TEST CASE %0d: High Sparsity (75%)", $time, test_num);
        run_test(
            .mask_pattern(8'b01010101),  // 75% sparsity
            .weight_val(32'h03030303),   // All weights = 3
            .act_val(64'h0102030405060708),
            .expected(32'h00000012)      // Sum of 4 multiplications (1+3+5+7)*3
        );
        
        // Test Case 2: Low Sparsity (<50%)
        test_num = 2;
        $display("\n[%0t] TEST CASE %0d: Low Sparsity (25%)", $time, test_num);
        run_test(
            .mask_pattern(8'b00010001),  // 25% sparsity
            .weight_val(32'h02020202),
            .act_val(64'h0200000002000000),
            .expected(32'h00000008)      // (2*2 + 2*2)
        );
        
        // Test Case 3: Mixed Sparsity
        test_num = 3;
        $display("\n[%0t] TEST CASE %0d: Mixed Sparsity", $time, test_num);
        test_mixed_sparsity();
        
        // Test Case 4: Full Utilization
        test_num = 4;
        $display("\n[%0t] TEST CASE %0d: Full Utilization", $time, test_num);
        run_test(
            .mask_pattern(8'b11111111),
            .weight_val(32'h01010101),
            .act_val(64'h0101010101010101),
            .expected(32'h00000004)      // 1*1 × 4
        );
        
        // Final Report
        $display("\n[%0t] TESTBENCH COMPLETE", $time);
        $display("Total Errors: %0d", error_count);
        $finish;
    end

    // =============================================
    // Test Tasks
    // =============================================
    
    task initialize_test();
        rst = 1;
        weight_mask_buffer = 0;
        activation_buffer = 0;
        load_weights = 0;
        load_activations = 0;
        start = 0;
        error_count = 0;
        cycle_count = 0;
        #100;
        rst = 0;
        #20;
    endtask
    
    task run_test(
        input [7:0] mask_pattern,
        input [31:0] weight_val,
        input [63:0] act_val,
        input [31:0] expected
    );
        // Load weights (same for all engines in this test)
        for (int eng=0; eng<NUM_ENGINES; eng++) begin
            weight_mask_buffer[eng*40 +: 40] = {mask_pattern, weight_val};
        end
        
        // Load activations (same for all blocks in this test)
        for (int blk=0; blk<NUM_BLOCKS; blk++) begin
            activation_buffer[blk*64 +: 64] = act_val;
        end
        
        // Set expected results
        for (int eng=0; eng<NUM_ENGINES; eng++) begin
            expected_results[eng] = expected;
        end
        
        // Execute load and start
        load_weights = 1;
        load_activations = 1;
        @(posedge clk);
        load_weights = 0;
        load_activations = 0;
        
        start_time = $time;
        start = 1;
        @(posedge clk);
        start = 0;
        
        // Wait for completion
        wait(done);
        $display("[%0t] Computation completed in %0d cycles", $time, ($time-start_time)/10);
        
        // Verify results
        verify_results();
    endtask
    
    task test_mixed_sparsity();
        // Engine 0: 75% sparsity
        weight_mask_buffer[39:0] = {8'b01010101, 32'h11111111};
        // Engine 1: 25% sparsity
        weight_mask_buffer[79:40] = {8'b00010001, 32'h22222222};
        // Remaining engines: 50% sparsity
        for (int eng=2; eng<NUM_ENGINES; eng++) begin
            weight_mask_buffer[eng*40 +: 40] = {8'b00110011, 32'h33333333};
        end
        
        // Load activations (pattern: 1,2,3,...)
        for (int blk=0; blk<NUM_BLOCKS; blk++) begin
            activation_buffer[blk*64 +: 64] = 64'h0102030405060708 + blk;
        end
        
        // Calculate expected results
        expected_results[0] = 32'h0000000C;  // (1+3+5+7)*1
        expected_results[1] = 32'h00000010;  // (2+6)*2
        for (int eng=2; eng<NUM_ENGINES; eng++) begin
            expected_results[eng] = 32'h00000014;  // (2+3+6+7)*1
        end
        
        // Execute
        load_weights = 1;
        load_activations = 1;
        @(posedge clk);
        load_weights = 0;
        load_activations = 0;
        
        start = 1;
        @(posedge clk);
        start = 0;
        
        wait(done);
        verify_results();
    endtask
    
    task verify_results();
        for (int eng=0; eng<NUM_ENGINES; eng++) begin
            if (output_channel[eng] !== expected_results[eng]) begin
                $error("Engine %0d mismatch: Got %h, Expected %h",
                      eng, output_channel[eng], expected_results[eng]);
                error_count++;
            end
            else begin
                $display("Engine %0d PASS: Result = %h", eng, output_channel[eng]);
            end
        end
    endtask

    // =============================================
    // Cycle Counter
    // =============================================
    always @(posedge clk) begin
        if (rst) cycle_count <= 0;
        else cycle_count <= cycle_count + 1;
    end

    // =============================================
    // Monitoring and Assertions
    // =============================================
    
    // Check FSM state transitions
    always @(dut.current_state) begin
        $display("[%0t] FSM State: %s", $time, dut.current_state.name());
    end
    
    // Verify two-cycle processing for low sparsity
    property check_two_cycle;
        @(posedge clk) disable iff (rst)
        (dut.current_state == dut.FIRST_CYCLE && |dut.needs_second_cycle) |=> 
        (dut.current_state == dut.SECOND_CYCLE);
    endproperty
    assert property (check_two_cycle) else 
        $error("Failed to enter SECOND_CYCLE when needed");
    
    // Verify weight sharing
    always @(posedge clk) begin
        if (dut.load_weights) begin
            for (int eng=0; eng<NUM_ENGINES; eng++) begin
                if (dut.weights[eng] !== weight_mask_buffer[eng*40 +: 32]) begin
                    $error("Weight loading error in engine %0d", eng);
                end
                if (dut.masks[eng] !== weight_mask_buffer[eng*40+32 +: 8]) begin
                    $error("Mask loading error in engine %0d", eng);
                end
            end
        end
    end
endmodule