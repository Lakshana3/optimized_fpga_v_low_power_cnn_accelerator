`timescale 1ns/1ps

module mac_units_tb;
    // Test parameters
    parameter NUM_TESTS = 10;
    
    // MAC Unit Test Signals
    reg [11:0] booth_encoded;
    reg [7:0] selected_act;
    wire [9:0] mac_sum;
    wire [7:0] mac_carry;
    
    // Block MAC Unit Test Signals
    reg [47:0] block_booth;
    reg [31:0] block_act;
    wire [17:0] block_res;
    
    // Testbench variables
    reg [31:0] test_vectors [0:NUM_TESTS-1];
    integer i;
    integer errors;
    
    // Instantiate DUTs
    mac_unit mac_dut (
        .booth_encoded(booth_encoded),
        .selected_act(selected_act),
        .sum_out(mac_sum),
        .carry_out(mac_carry)
    );
    
    block_mac_unit block_dut (
        .booth_encoded(block_booth),
        .selected_act(block_act),
        .block_result(block_res)
    );
    
    // Initialize test vectors
    initial begin
        // Format: {booth_encoded, selected_act, expected_sum, expected_carry}
        test_vectors[0] = {12'b000_000_000_000, 8'h00, 10'h000, 8'h00}; // All zeros
        test_vectors[1] = {12'b001_001_001_001, 8'hFF, 10'h3FC, 8'h03}; // +1 * 255
        test_vectors[2] = {12'b011_011_011_011, 8'h7F, 10'h1FE, 8'h01}; // +2 * 127
        test_vectors[3] = {12'b101_101_101_101, 8'h80, 10'h200, 8'h02}; // -1 * -128
        test_vectors[4] = {12'b111_111_111_111, 8'hFF, 10'h004, 8'h00}; // -0 * 255
        test_vectors[5] = {12'b001_010_100_110, 8'h55, 10'h0AA, 8'h00}; // Mixed
        test_vectors[6] = {12'b100_010_101_001, 8'hAA, 10'h156, 8'h01}; // Mixed
        test_vectors[7] = {12'b110_101_011_100, 8'h7F, 10'h0C1, 8'h00}; // Mixed
        test_vectors[8] = {12'b010_110_001_111, 8'hC0, 10'h140, 8'h01}; // Mixed
        test_vectors[9] = {12'b111_000_101_011, 8'h3F, 10'h0C2, 8'h00}; // Mixed
    end
    
    // MAC Unit Test
    initial begin
        $display("Starting MAC Unit Tests...");
        errors = 0;
        
        for (i = 0; i < NUM_TESTS; i = i + 1) begin
            booth_encoded = test_vectors[i][31:20];
            selected_act = test_vectors[i][19:12];
            
            #20; // Allow for propagation
            
            // Check results
            if (mac_sum !== test_vectors[i][11:2] || mac_carry !== test_vectors[i][1:0]) begin
                $display("Error in test %0d:", i);
                $display("  Input: booth=%h act=%h", booth_encoded, selected_act);
                $display("  Expected: sum=%h carry=%h", test_vectors[i][11:2], test_vectors[i][1:0]);
                $display("  Got:      sum=%h carry=%h", mac_sum, mac_carry);
                errors = errors + 1;
            end
        end
        
        $display("MAC Unit Tests completed with %0d errors", errors);
    end
    
    // Block MAC Unit Test
    initial begin
        #500; // Wait for MAC unit tests to complete
        $display("\nStarting Block MAC Unit Tests...");
        errors = 0;
        
        // Test Case 1: All zeros
        block_booth = {4{12'b000_000_000_000}};
        block_act = {4{8'h00}};
        #20;
        if (block_res !== 18'h00000) begin
            $display("Error in Block Test 1: Expected 00000, got %h", block_res);
            errors = errors + 1;
        end
        
        // Test Case 2: Simple multiplication
        block_booth = {4{12'b001_001_001_001}}; // All +1
        block_act = {4{8'h03}}; // All 3
        #20;
        if (block_res !== 18'h0000C) begin // 4 * (3*1) = 12
            $display("Error in Block Test 2: Expected 0000C, got %h", block_res);
            errors = errors + 1;
        end
        
        // Test Case 3: Mixed operations
        block_booth = {12'b001_010_100_110, 12'b100_010_101_001, 
                      12'b110_101_011_100, 12'b010_110_001_111};
        block_act = {8'h55, 8'hAA, 8'h7F, 8'hC0};
        #20;
        // Expected result needs to be calculated based on your implementation
        // This is just a placeholder - replace with actual expected value
        if (block_res !== 18'h12345) begin
            $display("Error in Block Test 3: Expected 12345, got %h", block_res);
            errors = errors + 1;
        end
        
        $display("Block MAC Unit Tests completed with %0d errors", errors);
        $display("\nAll Tests Completed");
        $finish;
    end
    
    // Waveform dumping
    initial begin
        $dumpfile("mac_units_waves.vcd");
        $dumpvars(0, mac_units_tb);
    end
endmodule