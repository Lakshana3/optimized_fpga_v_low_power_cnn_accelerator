// Code your testbench here
// or browse Examples
`timescale 1ns/1ps

module activation_selector_tb;
    // Testbench signals
    reg clk;
    reg reset;
    reg [7:0] mask;
    reg [63:0] activations;
    wire [31:0] selected_act;
    wire done;
    
    // Instantiate DUT
    activation_selector dut (
        .clk(clk),
        .reset(reset),
        .mask(mask),
        .activations(activations),
        .selected_act(selected_act),
        .done(done)
    );
    
    // Clock generation (100MHz)
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end
    
    // Test stimulus
    initial begin
        // Initialize
        reset = 1;
        mask = 8'b0;
        activations = 64'h0;
        #100;  // Longer initial delay
        
        // Release reset
        reset = 0;
        #20;
        
        // Test Case 1: High sparsity (3 non-zero)
        $display("\nStarting Test Case 1");
        mask = 8'b00010110; // Positions 1,2,4
        activations = 64'hA1B2C3D4E5F60000;
        
        wait(done == 1);
        #10;
        $display("TC1 Output: %h", selected_act);
        if (selected_act === 32'h00D4F600)
            $display("PASS: TC1 - Correct output");
        else
            $display("FAIL: TC1 - Expected 00D4F600");
        
        // Test Case 2: Low sparsity (6 non-zero)
        $display("\nStarting Test Case 2");
        mask = 8'b11010111; // Positions 0,1,2,4,6,7
        activations = 64'h1122334455667788;
        
        // First cycle
        wait(done == 0);
        #10;
        $display("TC2-Cycle1 Output: %h", selected_act);
        if (selected_act === 32'h44667788)
            $display("PASS: TC2-Cycle1 - Correct output");
        else
            $display("FAIL: TC2-Cycle1 - Expected 44667788");
        
        // Second cycle
        wait(done == 1);
        #10;
        $display("TC2-Cycle2 Output: %h", selected_act);
        if (selected_act === 32'h00001122)
            $display("PASS: TC2-Cycle2 - Correct output");
        else
            $display("FAIL: TC2-Cycle2 - Expected 00001122");
        
        // End simulation
        #100;
        $display("\nSimulation complete");
        $finish;
    end
    
    // Waveform dumping
    initial begin
        $dumpfile("waves.vcd");
        $dumpvars(0, activation_selector_tb);
        #1000 $display("Simulation timeout");
        $finish;
    end
endmodule