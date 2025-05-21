`timescale 1ns/1ps

module tb_approx_mac();

    // Parameters
    localparam NUM_TESTS = 1000;
    localparam CLK_PERIOD = 10;  // 100 MHz
    
    // Signals
    reg clk, reset;
    reg [11:0] booth_encoded;
    reg [7:0] activation;
    reg approx_en;
    reg [1:0] approx_mode;
    wire [9:0] approx_sum, exact_sum;
    wire [7:0] approx_carry, exact_carry;
    
    // Error metrics
    real total_error = 0;
    real max_error = 0;
    int error_counts[0:10];  // Bins for error magnitudes
    
    // DUTs
    approx_mac_unit u_approx_mac (
        .booth_encoded(booth_encoded),
        .selected_act(activation),
        .approx_en(approx_en),
        .trunc_bits(approx_mode),
        .sum_out(approx_sum),
        .carry_out(approx_carry)
    );
    
    mac_unit u_exact_mac (
        .booth_encoded(booth_encoded),
        .selected_act(activation),
        .sum_out(exact_sum),
        .carry_out(exact_carry)
    );
    
    // Clock generation
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    
    // Test procedure
    initial begin
        // Initialize
        reset = 1;
        booth_encoded = 0;
        activation = 0;
        approx_en = 0;
        approx_mode = 0;
        #(CLK_PERIOD*2);
        reset = 0;
        
        // Test modes
        test_approximation(2'b01); // LSB ignore mode
        test_approximation(2'b10); // Probabilistic mode
        test_approximation(2'b11); // Full approximation
        
        $display("\n=== Final Error Report ===");
        $display("Average Error: %.2f LSBs", total_error/NUM_TESTS);
        $display("Max Error: %.2f LSBs", max_error);
        print_error_histogram();
        $finish;
    end
    
    // Test task for each approximation mode
    task test_approximation;
        input [1:0] mode;
    begin
        approx_en = 1;
        approx_mode = mode;
        $display("\nTesting Mode %b:", mode);
        
        for (int i = 0; i < NUM_TESTS; i++) begin
            // Random stimulus
            booth_encoded = $urandom();
            activation = $urandom();
            @(posedge clk);
            
            // Calculate error
            measure_error();
        end
    end
    endtask
    
    // Error measurement
    task measure_error;
        real exact_val, approx_val, error;
    begin
        exact_val = exact_sum + (exact_carry << 10);
        approx_val = approx_sum + (approx_carry << 10);
        error = exact_val - approx_val;
        
        // Update metrics
        total_error += error;
        if (error > max_error) max_error = error;
        
        // Bin errors
        case (int'(error))
            0: error_counts[0]++;
            1: error_counts[1]++;
            // ... up to 10
            default: error_counts[10]++;
        endcase
        
        // Debug print every 100 tests
        if ($urandom_range(0,99) == 0) begin
            $display("In: %h * %h | Exact: %d | Approx: %d | Error: %.1f",
                    booth_encoded, activation, exact_val, approx_val, error);
        end
    end
    endtask
    
    // Error histogram
    task print_error_histogram;
    begin
        $display("\nError Distribution:");
        for (int i = 0; i <= 10; i++) begin
            if (i < 10) 
                $display("%d LSBs: %d cases", i, error_counts[i]);
            else
                $display(">=10 LSBs: %d cases", error_counts[i]);
        end
    end
    endtask
    
    // VCD dump for waveform analysis
    initial begin
        $dumpfile("approx_mac.vcd");
        $dumpvars(0, tb_approx_mac);
    end
endmodule