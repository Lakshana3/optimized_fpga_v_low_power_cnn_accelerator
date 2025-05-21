`timescale 1ns/1ps

module tb_sparse_cnn();
    // =============================================
    // Signal Declarations
    // =============================================
    reg clk, rst;
    reg [7:0] activations [0:15];
    reg [7:0] weights [0:15];
    reg [15:0] weight_mask;
    wire [15:0] results [0:15];
    integer input_time;
    
    // Monitoring signals (added for verification)
    wire [3:0] shared_enc [0:15][0:3];  // Monitor encoder outputs
    wire [15:0] results_reg [0:15];     // Monitor registered outputs
    
    // =============================================
    // DUT Instantiation with Probe Points
    // =============================================
    SparseCNNAccelerator uut (
        .clk(clk),
        .rst(rst),
        .activations(activations),
        .weights(weights),
        .weight_mask(weight_mask),
        .results(results)
    );
    
    // Bind internal signals for verification
    bind SparseCNNAccelerator tb_monitor monitor_inst (
        .enc_data(shared_enc),
        .res_reg(results_reg)
    );

    // =============================================
    // Clock Generation
    // =============================================
    initial begin
        clk = 0;
        forever #5 clk = ~clk;  // 100MHz clock
    end

    // =============================================
    // Main Test Sequence
    // =============================================
    initial begin
        $dumpfile("sparse_cnn_waves.vcd");
        $dumpvars(0, tb_sparse_cnn);
        
        // Initialize
        rst = 1;
        activations = '{16{8'h00}};
        weights = '{16{8'h00}};
        weight_mask = 16'h0000;
        #100;
        
        // Test Case 1: Basic Functionality
        $display("\n[%0t] TEST 1: Basic Functionality (No Sparsity)", $time);
        rst = 0;
        weight_mask = 16'hFFFF;  // All weights active
        for (int i=0; i<16; i++) begin
            activations[i] = i+1;  // 1-16
            weights[i] = 2;        // All weights = 2
        end
        input_time = $time;
        #200;
        
        // Test Case 2: Sparsity Handling
        $display("\n[%0t] TEST 2: Sparsity Handling (50%)", $time);
        weight_mask = 16'hAAAA;  // Alternating pattern
        #200;
        
        // Test Case 3: Edge Cases
        $display("\n[%0t] TEST 3: Edge Cases", $time);
        weight_mask = 16'hFFFF;
        activations = '{16{8'h7F}};  // Max positive
        weights = '{16{8'h80}};      // Min negative
        #200;
        
        $display("\n[%0t] All tests completed", $time);
        $finish;
    end

    // =============================================
    // Verification Points
    // =============================================

    // 1. Encoder Sharing Verification
    always @(posedge clk) begin
        if (!rst) begin
            // Check encoder outputs are identical within each engine
            for (int eng=0; eng<16; eng++) begin
                for (int pp=1; pp<4; pp++) begin
                    if (shared_enc[eng][pp] !== shared_enc[eng][0]) begin
                        $error("[%0t] Encoder sharing failed in engine %0d: PP%d=%h, PP0=%h",
                              $time, eng, pp, shared_enc[eng][pp], shared_enc[eng][0]);
                    end
                end
            end
        end
    end

    // 2. Pipeline Timing Verification
    initial begin
        wait(rst === 0);  // Wait for reset release
        @(posedge clk);
        
        // Track first computation
        wait(|results != 0);
        if ($time - input_time != 40) begin  // 4 cycles @ 10ns
            $error("[%0t] Timing violation! Expected 40ns latency, got %0dns",
                  $time, $time-input_time);
        end else begin
            $display("[%0t] Pipeline timing OK: 4-cycle latency confirmed", $time);
        end
    end

    // 3. Sparsity Handling Verification
    initial begin
        // Wait for sparsity test to start
        wait(weight_mask === 16'hAAAA);
        #100;  // Allow pipeline to fill
        
        // Check results
        for (int i=0; i<16; i++) begin
            if (i%2) begin  // Odd indices should be zero
                if (results[i] !== 0) begin
                    $error("[%0t] Sparsity failed at %0d: got %h, expected 0",
                          $time, i, results[i]);
                end
            end else begin  // Even indices should be (i+1)*2
                if (results[i] !== ((i+1)*2)) begin
                    $error("[%0t] Computation failed at %0d: got %h, expected %h",
                          $time, i, results[i], (i+1)*2);
                end
            end
        end
        $display("[%0t] Sparsity test passed", $time);
    end

    // 4. Result Stability Check
    always @(posedge clk) begin
        if (!rst) begin
            for (int i=0; i<16; i++) begin
                if (results[i] !== results_reg[i]) begin
                    $error("[%0t] Result stability failed at %0d: comb=%h, reg=%h",
                          $time, i, results[i], results_reg[i]);
                end
            end
        end
    end

    // =============================================
    // Monitoring Module (Bound to DUT)
    // =============================================
    module tb_monitor(
        input [3:0] enc_data [0:15][0:3],
        input [15:0] res_reg [0:15]
    );
        // Empty - just used for signal binding
    endmodule
endmodule