`timescale 1ns/1ps

module tb_booth_pre_encoder;
    // Testbench parameters
    localparam CLK_PERIOD = 10; // 100 MHz clock
    
    // DUT signals
    reg clk;
    reg [31:0] weight;
    wire [47:0] booth_encoded;
    
    // Instantiate DUT
    booth_pre_encoder dut (
        .clk(clk),
        .weight(weight),
        .booth_encoded(booth_encoded)
    );
    
    // Clock generation
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    // Test cases with expected outputs
    task test_case(input [31:0] w, input [47:0] expected);
        begin
            weight = w;
            @(posedge clk); // Wait for pipeline register
            @(negedge clk); // Check result between clock edges
            
            $display("Time %0t: Weight = %h", $time, w);
            $display("  Expected: %h", expected);
            $display("  Actual:   %h", booth_encoded);
            
            if (booth_encoded === expected) begin
                $display("  PASS");
            end else begin
                $display("  FAIL");
                $display("  Mismatch at:");
                for (int i = 0; i < 4; i++) begin
                    $display("    W%0d: Exp %03h Act %03h", 
                            i, expected[12*i +:12], booth_encoded[12*i +:12]);
                end
                $finish;
            end
        end
    endtask
    
    // Main test sequence
    initial begin
        $display("=== Booth Pre-Encoder Test ===");
        
        // Initialize
        weight = 0;
        #(CLK_PERIOD*2);
        
        // Test Case 1: All zeros
        test_case(32'h00000000, 48'h924924924924); // All +0 cases
        
        // Test Case 2: All ones
        test_case(32'hFFFFFFFF, 48'hDB3DB3DB3DB3); // Mix of -0, -1, -2
        
        // Test Case 3: Alternating bits
        test_case(32'hAA55AA55, 48'h6DB2496DB249); // Pattern of +1, -1, +2, -2
        
        // Test Case 4: Specific test pattern
        test_case(32'h1278ABCD, 48'h84B19C6DB659); // From simulation
        
        // Test Case 5: Small incrementing values
        test_case(32'h01020304, 48'h92190B90B90C); // From simulation
        
        $display("=== All tests passed! ===");
        $finish;
    end
    
    // Monitor for debugging
    always @(posedge clk) begin
        $display("[%0t] Clock edge - Weight: %h, Encoded: %h", 
                $time, weight, booth_encoded);
    end
endmodule