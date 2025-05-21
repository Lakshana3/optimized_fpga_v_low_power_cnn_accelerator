these are my already created implementations of the base paper low power sparse cnn accelerator:
/*
module approx_booth_pre_encoder (
    input wire [31:0] weight,        // 4x 8-bit weights
    input wire approx_en,            // Enable approximation
    input wire [1:0] approx_mode,    // 00: Exact, 01: LSB ignore, 10: Probabilistic
    output wire [47:0] booth_encoded
);
    // Modified Booth LUT with approximation
    function automatic [2:0] approx_booth_lut;
        input [2:0] booth_bits;
        input [7:0] act;            // Activation bits for context-aware approx
        input [1:0] mode;
        begin
            case (mode)
                2'b01: begin // LSB ignore mode
                    if ((booth_bits == 3'b001 || booth_bits == 3'b010) && (act[1:0] == 2'b00))
                        approx_booth_lut = 3'b100; // Force +0X for small activations
                    else
                        approx_booth_lut = exact_booth_lut(booth_bits);
                end
                2'b10: begin // Probabilistic mode (50% chance to skip ±1X)
                    if ((booth_bits == 3'b001 || booth_bits == 3'b110) && ($random % 2))
                        approx_booth_lut = 3'b100;
                    else
                        approx_booth_lut = exact_booth_lut(booth_bits);
                end
                default: approx_booth_lut = exact_booth_lut(booth_bits);
            endcase
        end
    endfunction

    // Original exact LUT
    function automatic [2:0] exact_booth_lut;
        input [2:0] booth_bits;
        case (booth_bits)
            3'b000: exact_booth_lut = 3'b100;
            3'b001: exact_booth_lut = 3'b001;
            // ... (other cases same as original)
        endcase
    endfunction

    // Generate encoded controls with approximation
    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : WEIGHT_LOOP
            wire [7:0] w = weight[8*i +: 8];
            for (j = 0; j < 4; j = j + 1) begin : BOOTH_GROUP_LOOP
                wire [2:0] booth_bits = (j == 0) ? {w[1], w[0], 1'b0} : {w[2*j+1], w[2*j], w[2*j-1]};
                assign booth_encoded[12*i + 3*j +: 3] = 
                    approx_en ? approx_booth_lut(booth_bits, w, approx_mode) : 
                               exact_booth_lut(booth_bits);
            end
        end
    endgenerate
endmodule
*/

module booth_pre_encoder (
    input wire [31:0] weight,       // 4x 8-bit weights (W3, W2, W1, W0)
    output wire [47:0] booth_encoded // 4x 12-bit encoded controls
);
	//| Ctrl_W3 (12-bit) | Ctrl_W2 (12-bit) | Ctrl_W1 (12-bit) | Ctrl_W0 (12-bit) |
	// Ctrl_W3 = {ctrl3, ctrl2, ctrl1, ctrl0}  // Concatenated 3-bit control values
	/*
	ctrl3 = booth_lut({W3[7], W3[6], W3[5]})
	ctrl2 = booth_lut({W3[5], W3[4], W3[3]})
	ctrl1 = booth_lut({W3[3], W3[2], W3[1]})
	ctrl0 = booth_lut({W3[1], W3[0], 0})
	*/
    // Booth LUT for a single 3-bit group (outputs 3 control bits)
    function automatic [2:0] booth_lut;
        input [2:0] booth_bits;
        case (booth_bits)
            3'b000: booth_lut = 3'b100; // +0 (zero=1, neg=0, ot=x)
            3'b001: booth_lut = 3'b001; // +1 (zero=0, neg=0, ot=1)
            3'b010: booth_lut = 3'b001; // +1
            3'b011: booth_lut = 3'b000; // +2 (zero=0, neg=0, ot=0)
            3'b100: booth_lut = 3'b011; // -2 (zero=0, neg=1, ot=1)
            3'b101: booth_lut = 3'b011; // -1 (zero=0, neg=1, ot=1)
            3'b110: booth_lut = 3'b011; // -1
            3'b111: booth_lut = 3'b110; // -0 (zero=1, neg=1, ot=x)
        endcase
    endfunction
    // Process each 8-bit weight into 12-bit encoded controls (4 groups × 3 bits)
    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : WEIGHT_LOOP
            wire [7:0] w = weight[8*i +: 8];  // Extract 8-bit weight (W0 to W3)
            for (j = 0; j < 4; j = j + 1) begin : BOOTH_GROUP_LOOP
                // Get 3-bit Booth group (y2j+1, y2j, y2j-1)
                wire [2:0] booth_bits;
                assign booth_bits = (j == 0) ? {w[1], w[0], 1'b0} : {w[2*j+1], w[2*j], w[2*j-1]};  

                // Get Booth controls (zero, neg, ot, cor)
                wire [2:0] ctrl = booth_lut(booth_bits);

                // Store all 4 bits (now includes cori)
                assign booth_encoded[12*i + 3*j +: 3] = ctrl;
            end
        end
    endgenerate
endmodule
//wire cori = neg & ~ot;  // cori=1 for -1X and -2X cases

/*
module approx_booth_pre_encoder (
    input wire [31:0] weight,        // 4x 8-bit weights
    input wire approx_en,            // Enable approximation
    input wire [1:0] approx_mode,    // 00: Exact, 01: LSB ignore, 10: Probabilistic
    output wire [47:0] booth_encoded
);
    // Modified Booth LUT with approximation
    function automatic [2:0] approx_booth_lut;
        input [2:0] booth_bits;
        input [7:0] act;            // Activation bits for context-aware approx
        input [1:0] mode;
        begin
            case (mode)
                2'b01: begin // LSB ignore mode
                    if ((booth_bits == 3'b001 || booth_bits == 3'b010) && (act[1:0] == 2'b00))
                        approx_booth_lut = 3'b100; // Force +0X for small activations
                    else
                        approx_booth_lut = exact_booth_lut(booth_bits);
                end
                2'b10: begin // Probabilistic mode (50% chance to skip ±1X)
                    if ((booth_bits == 3'b001 || booth_bits == 3'b110) && ($random % 2))
                        approx_booth_lut = 3'b100;
                    else
                        approx_booth_lut = exact_booth_lut(booth_bits);
                end
                default: approx_booth_lut = exact_booth_lut(booth_bits);
            endcase
        end
    endfunction

    // Original exact LUT
    function automatic [2:0] exact_booth_lut;
        input [2:0] booth_bits;
        case (booth_bits)
            3'b000: exact_booth_lut = 3'b100;
            3'b001: exact_booth_lut = 3'b001;
            // ... (other cases same as original)
        endcase
    endfunction

    // Generate encoded controls with approximation
    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : WEIGHT_LOOP
            wire [7:0] w = weight[8*i +: 8];
            for (j = 0; j < 4; j = j + 1) begin : BOOTH_GROUP_LOOP
                wire [2:0] booth_bits = (j == 0) ? {w[1], w[0], 1'b0} : {w[2*j+1], w[2*j], w[2*j-1]};
                assign booth_encoded[12*i + 3*j +: 3] = 
                    approx_en ? approx_booth_lut(booth_bits, w, approx_mode) : 
                               exact_booth_lut(booth_bits);
            end
        end
    endgenerate
endmodule
*/

module booth_pre_encoder (
    input wire [31:0] weight,       // 4x 8-bit weights (W3, W2, W1, W0)
    output wire [47:0] booth_encoded // 4x 12-bit encoded controls
);
	//| Ctrl_W3 (12-bit) | Ctrl_W2 (12-bit) | Ctrl_W1 (12-bit) | Ctrl_W0 (12-bit) |
	// Ctrl_W3 = {ctrl3, ctrl2, ctrl1, ctrl0}  // Concatenated 3-bit control values
	/*
	ctrl3 = booth_lut({W3[7], W3[6], W3[5]})
	ctrl2 = booth_lut({W3[5], W3[4], W3[3]})
	ctrl1 = booth_lut({W3[3], W3[2], W3[1]})
	ctrl0 = booth_lut({W3[1], W3[0], 0})
	*/
    // Booth LUT for a single 3-bit group (outputs 3 control bits)
    function automatic [2:0] booth_lut;
        input [2:0] booth_bits;
        case (booth_bits)
            3'b000: booth_lut = 3'b100; // +0 (zero=1, neg=0, ot=x)
            3'b001: booth_lut = 3'b001; // +1 (zero=0, neg=0, ot=1)
            3'b010: booth_lut = 3'b001; // +1
            3'b011: booth_lut = 3'b000; // +2 (zero=0, neg=0, ot=0)
            3'b100: booth_lut = 3'b011; // -2 (zero=0, neg=1, ot=1)
            3'b101: booth_lut = 3'b011; // -1 (zero=0, neg=1, ot=1)
            3'b110: booth_lut = 3'b011; // -1
            3'b111: booth_lut = 3'b110; // -0 (zero=1, neg=1, ot=x)
        endcase
    endfunction
    // Process each 8-bit weight into 12-bit encoded controls (4 groups × 3 bits)
    genvar i, j;
    generate
        for (i = 0; i < 4; i = i + 1) begin : WEIGHT_LOOP
            wire [7:0] w = weight[8*i +: 8];  // Extract 8-bit weight (W0 to W3)
            for (j = 0; j < 4; j = j + 1) begin : BOOTH_GROUP_LOOP
                // Get 3-bit Booth group (y2j+1, y2j, y2j-1)
                wire [2:0] booth_bits;
                assign booth_bits = (j == 0) ? {w[1], w[0], 1'b0} : {w[2*j+1], w[2*j], w[2*j-1]};  

                // Get Booth controls (zero, neg, ot, cor)
                wire [2:0] ctrl = booth_lut(booth_bits);

                // Store all 4 bits (now includes cori)
                assign booth_encoded[12*i + 3*j +: 3] = ctrl;
            end
        end
    endgenerate
endmodule
//wire cori = neg & ~ot;  // cori=1 for -1X and -2X cases

module activation_selector (
    input wire clk,
    input wire reset,
    input wire [7:0] mask,          // 8-bit mask (1=non-zero weight)
    input wire [63:0] activations,   // 8x 8-bit activations
    //input wire sparsity_ge_50,       // 1=sparsity≥50%, 0=sparsity<50%
    output reg [31:0] selected_act,  // 4x 8-bit selected activations
    output reg done                  // Selection complete
);
    reg [7:0] remaining_mask;
    reg [1:0] cycle_count;
	// Calculate sparsity level internally
    wire sparsity_ge_50;
    function integer count_ones;
        input [7:0] mask;  // Assuming mask is 8-bit
        integer i, count;
        begin
            count = 0;
            for (i = 0; i < 8; i = i + 1) begin
                count = count + mask[i];
            end
            count_ones = count;
        end
    endfunction
    assign sparsity_ge_50 = (count_ones(mask) <= 4); // ≥50% sparsity when ≤4 non-zero weights
    wire [7:0] current_mask = (sparsity_ge_50 || cycle_count == 0) ? mask : remaining_mask;
    // Priority encoder with dynamic masking
    function [2:0] get_next_index;
        input [7:0] active_mask;
        integer i;
        begin
            get_next_index = 3'b0;
            begin: find_first_set_bit // Named block
                for (i=0; i<8; i=i+1) begin
                    if (active_mask[i]) begin
                        get_next_index = i[2:0];
                        disable find_first_set_bit; // Equivalent to break
                    end
                end
            end
        end
    endfunction
    wire [2:0] sel[0:3];
    assign sel[0] = get_next_index(current_mask);
    assign sel[1] = get_next_index(current_mask & ~(8'b1 << sel[0]));
    assign sel[2] = get_next_index(current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]));
    assign sel[3] = get_next_index(current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]) & ~(8'b1 << sel[2]));
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            cycle_count <= 0;
            done <= 0;
            remaining_mask <= 0;
        end else begin
            if (sparsity_ge_50) begin
                // Single cycle processing
                selected_act <= {activations[8*sel[3] +: 8], activations[8*sel[2] +: 8],
                               activations[8*sel[1] +: 8], activations[8*sel[0] +: 8]};
                done <= 1;
                cycle_count <= 0;
            end else begin
                if (cycle_count == 0) begin
                    // First cycle - process first 4 non-zero weights
                    selected_act[15:0] <= {activations[8*sel[1] +: 8], activations[8*sel[0] +: 8]};
                    remaining_mask <= current_mask & ~(8'b1 << sel[0]) & ~(8'b1 << sel[1]);
                    done <= 0;
                    cycle_count <= 1;
                end else begin
                    // Second cycle - process remaining weights
                    selected_act[31:16] <= {activations[8*sel[3] +: 8], activations[8*sel[2] +: 8]};
                    done <= 1;
                    cycle_count <= 0;
                end
            end
        end
    end
endmodule


module approx_mac_unit (
    input wire [11:0] booth_encoded,
    input wire [7:0] selected_act,
    input wire approx_en,
    input wire [1:0] trunc_bits,    // Number of LSBs to truncate (0-3)
    output wire [9:0] sum_out,
    output wire [7:0] carry_out
);
    // Original PP generation (unchanged)
    wire [8:0] pp0, pp1, pp2, pp3;
    // ... (same as original mac_unit)

    // Approximate correction application
    wire [10:0] pp0_c, pp1_c, pp2_c, pp3_c;
    assign pp0_c = approx_en ? 
        {{7{pp0[8]}}, pp0[8:trunc_bits], {trunc_bits{1'b0}} + {10'b0, cor0} :
        {{7{pp0[8]}}, pp0} + {10'b0, cor0};
    
    // ... (similar for pp1_c, pp2_c, pp3_c)

    // Modified Wallace Tree with LSB masking
    wire [10:0] s2_sum, s2_carry;
    // ... (compression stages same as original)

    assign sum_out = approx_en ? 
        {s2_sum[9:trunc_bits], {trunc_bits{1'b0}} : 
        s2_sum[9:0];
    
    assign carry_out = s2_carry[9:2]; // Unchanged
endmodule
*/

module mac_unit (
    input wire [11:0] booth_encoded,  // 12-bit encoded weight segment
    input wire [7:0] selected_act,    // 8-bit selected activation
    output wire [9:0] sum_out,        // 10-bit sum output
    output wire [7:0] carry_out       // 8-bit carry output
);
    // Extract Control Signals and Generate PPs
    wire [2:0] ctrl0 = booth_encoded[2:0];   // {zero, neg, ot}
    wire [2:0] ctrl1 = booth_encoded[5:3];
    wire [2:0] ctrl2 = booth_encoded[8:6];
    wire [2:0] ctrl3 = booth_encoded[11:9];
    // Generate correction bits (cori = neg & ~ot)
    wire cor0 = ctrl0[1] & ~ctrl0[0];
    wire cor1 = ctrl1[1] & ~ctrl1[0];
    wire cor2 = ctrl2[1] & ~ctrl2[0];
    wire cor3 = ctrl3[1] & ~ctrl3[0];
    // Generate Partial Product Rows
    wire [8:0] pp0, pp1, pp2, pp3;
    generate_pprow pprow0 (.ctrl(ctrl0), .cor(cor0), .x(selected_act), .pp(pp0));
    generate_pprow pprow1 (.ctrl(ctrl1), .cor(cor1), .x(selected_act), .pp(pp1));
    generate_pprow pprow2 (.ctrl(ctrl2), .cor(cor2), .x(selected_act), .pp(pp2));
    generate_pprow pprow3 (.ctrl(ctrl3), .cor(cor3), .x(selected_act), .pp(pp3));
    // Apply Corrections and Shifts (Optimized)
    wire [10:0] pp0_c = {{7{pp0[8]}}, pp0} + {10'b0, cor0};
    wire [10:0] pp1_c = {{5{pp1[8]}}, pp1, 2'b0} + {8'b0, cor1, 1'b0};
    wire [10:0] pp2_c = {{3{pp2[8]}}, pp2, 4'b0} + {6'b0, cor2, 3'b0};
    wire [10:0] pp3_c = {pp3[8], pp3, 6'b0} + {4'b0, cor3, 5'b0};
    // Optimized Wallace Tree with 4:2 Compressors
    // Stage 1: First 4:2 compression (pp0_c, pp1_c, pp2_c, pp3_c)
    wire [10:0] s1_sum, s1_carry;
    wire [10:0] s1_carry_shifted = {s1_carry[9:0], 1'b0}; // Carry shift
    compressor_4to2 stage1 (
        .a(pp0_c),
        .b(pp1_c),
        .c(pp2_c),
        .d(pp3_c),
        .sum(s1_sum),
        .carry(s1_carry),
        .cout() // Unused in first stage
    );
    // Stage 2: Final 3:2 compression (s1_sum, s1_carry_shifted, accumulated carry)
    wire [10:0] s2_sum, s2_carry;
    csa_3to2 stage2 (
        .a(s1_sum),
        .b(s1_carry_shifted),
        .c(11'b0), // No additional inputs in final stage
        .sum(s2_sum),
        .carry(s2_carry)
    );
    // Final output assignment
    assign sum_out = s2_sum[9:0];
    assign carry_out = s2_carry[9:2]; // Properly aligned carry bits
endmodule
// 4:2 Compressor Module
module compressor_4to2 (
    input wire [10:0] a, b, c, d,
    output wire [10:0] sum, carry,
    output wire cout
);
    // First level full adders
    wire [10:0] s1, c1;
    assign s1 = a ^ b ^ c;
    assign c1 = {(a[9:0] & b[9:0]) | (a[9:0] & c[9:0]) | (b[9:0] & c[9:0]), 1'b0};
    // Second level full adder
    assign sum = s1 ^ d ^ {c1[10:1], 1'b0};
    assign carry = {(s1[9:0] & d[9:0]) | (s1[9:0] & {c1[10:1], 1'b0}) | (d[9:0] & {c1[10:1], 1'b0}), 1'b0};
    assign cout = c1[10]; // Propagate final carry
endmodule
// 3:2 Compressor (CSA) Module (Optimized)
module csa_3to2 (
    input wire [10:0] a, b, c,
    output wire [10:0] sum, carry
);
    assign sum = a ^ b ^ c;
    assign carry = {(a[9:0] & b[9:0]) | (a[9:0] & c[9:0]) | (b[9:0] & c[9:0]), 1'b0};
endmodule

/*
module approx_block_mac (
    input wire [47:0] booth_encoded,
    input wire [31:0] selected_act,
    input wire [1:0] approx_level,   // 00: Exact, 01: Low, 10: Medium, 11: High
    output wire [17:0] block_result
);
    // Configuration based on approximation level
    wire approx_en = |approx_level;
    wire [1:0] trunc_bits = approx_level;
    wire [1:0] approx_mode = approx_level;

    // Instantiate approximate MACs
    wire [9:0] mac_sums [0:3];
    wire [7:0] mac_carries [0:3];
    
    genvar i;
    generate
        for (i=0; i<4; i=i+1) begin : MAC_UNITS
            approx_mac_unit mac (
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
                .approx_en(approx_en),
                .trunc_bits(trunc_bits),
                .sum_out(mac_sums[i]),
                .carry_out(mac_carries[i])
            );
        end
    endgenerate

    // Exact accumulation (critical path remains precise)
    assign block_result[9:0] = mac_sums[0] + mac_sums[1] + mac_sums[2] + mac_sums[3];
    assign block_result[17:10] = mac_carries[0] + mac_carries[1] + mac_carries[2] + mac_carries[3];
endmodule
*/

module block_mac_unit (
    input wire [47:0] booth_encoded,  // 4x 12-bit encoded weights
    input wire [31:0] selected_act,   // 4x 8-bit selected activations
    output wire [17:0] block_result   // 18-bit result (10 sum + 8 carry)
);
    // Instantiate 4 MAC Units
    wire [9:0] mac_sums [0:3];
    wire [7:0] mac_carries [0:3];
    genvar i;
    generate
        for (i=0; i<4; i=i+1) begin : MAC_UNITS
            mac_unit mac_inst (
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
                .sum_out(mac_sums[i]),
                .carry_out(mac_carries[i])
            );
        end
    endgenerate
    // Combine Results with CSA Tree
    // First level CSA (4:2 compression)
    wire [9:0] sum1, sum2;
    wire [7:0] carry1, carry2;
    csa_3to2 #(.WIDTH(10)) csa_sum1 (
        .a(mac_sums[0]),
        .b(mac_sums[1]),
        .c(mac_sums[2]),
        .sum(sum1),
        .carry(carry1)
    );
    csa_3to2 #(.WIDTH(8)) csa_carry1 (
        .a(mac_carries[0]),
        .b(mac_carries[1]),
        .c(mac_carries[2]),
        .sum(sum2),
        .carry(carry2)
    );
    // Final adder (2:1 compression)
    assign block_result[9:0] = sum1 + sum2 + mac_sums[3];
    assign block_result[17:10] = carry1 + carry2 + mac_carries[3];
endmodule

// Parameterized 3:2 Compressor
module csa_3to2 #(
    parameter WIDTH = 10
)(
    input wire [WIDTH-1:0] a, b, c,
    output wire [WIDTH-1:0] sum,
    output wire [WIDTH-1:0] carry
);
    assign sum = a ^ b ^ c;
    assign carry = {{a[WIDTH-2:0] & b[WIDTH-2:0]} | 
                  {a[WIDTH-2:0] & c[WIDTH-2:0]} | 
                  {b[WIDTH-2:0] & c[WIDTH-2:0]}, 1'b0};
endmodule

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

module sparse_cnnaccelerator (
    input wire clk,
    input wire reset,
    input wire load_enable,          // Active high to load buffers
    input wire [639:0] weight_and_mask_buffer,  // 16x (32-bit weight + 8-bit mask)
    input wire [511:0] activation_buffer,      // 8x 64-bit activations
    output wire [2303:0] result_buffer         // 16 engines x 8 blocks x 18-bit = 2304 bits
);
    // Memory Buffers (Synthesizable Implementation)
    reg [31:0] weight_buffer [0:15];  // 16 engines
    reg [7:0] mask_buffer [0:15];     // 16 engines
    reg [63:0] activation_buffer_reg [0:7];  // 8 activation sets
	reg [17:0] result_buffer_reg [0:15];     // 16 engines
    // Buffer loading logic (synthesizable)
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            // Clear buffers on reset
            weight_buffer[0]  <= 32'b0; mask_buffer[0]  <= 8'b0;
            weight_buffer[1]  <= 32'b0; mask_buffer[1]  <= 8'b0;
            weight_buffer[2]  <= 32'b0; mask_buffer[2]  <= 8'b0;
            weight_buffer[3]  <= 32'b0; mask_buffer[3]  <= 8'b0;
            weight_buffer[4]  <= 32'b0; mask_buffer[4]  <= 8'b0;
            weight_buffer[5]  <= 32'b0; mask_buffer[5]  <= 8'b0;
            weight_buffer[6]  <= 32'b0; mask_buffer[6]  <= 8'b0;
            weight_buffer[7]  <= 32'b0; mask_buffer[7]  <= 8'b0;
            weight_buffer[8]  <= 32'b0; mask_buffer[8]  <= 8'b0;
            weight_buffer[9]  <= 32'b0; mask_buffer[9]  <= 8'b0;
            weight_buffer[10] <= 32'b0; mask_buffer[10] <= 8'b0;
            weight_buffer[11] <= 32'b0; mask_buffer[11] <= 8'b0;
            weight_buffer[12] <= 32'b0; mask_buffer[12] <= 8'b0;
            weight_buffer[13] <= 32'b0; mask_buffer[13] <= 8'b0;
            weight_buffer[14] <= 32'b0; mask_buffer[14] <= 8'b0;
            weight_buffer[15] <= 32'b0; mask_buffer[15] <= 8'b0;
    
            activation_buffer_reg[0] <= 64'b0;
            activation_buffer_reg[1] <= 64'b0;
            activation_buffer_reg[2] <= 64'b0;
            activation_buffer_reg[3] <= 64'b0;
            activation_buffer_reg[4] <= 64'b0;
            activation_buffer_reg[5] <= 64'b0;
            activation_buffer_reg[6] <= 64'b0;
            activation_buffer_reg[7] <= 64'b0;
        end else if (load_enable) begin
            // Load weights and masks manually
            weight_buffer[0]  <= weight_and_mask_buffer[0  +: 32]; mask_buffer[0]  <= weight_and_mask_buffer[32  +: 8];
            weight_buffer[1]  <= weight_and_mask_buffer[40 +: 32]; mask_buffer[1]  <= weight_and_mask_buffer[72  +: 8];
            weight_buffer[2]  <= weight_and_mask_buffer[80 +: 32]; mask_buffer[2]  <= weight_and_mask_buffer[112 +: 8];
            weight_buffer[3]  <= weight_and_mask_buffer[120 +: 32]; mask_buffer[3]  <= weight_and_mask_buffer[152 +: 8];
            weight_buffer[4]  <= weight_and_mask_buffer[160 +: 32]; mask_buffer[4]  <= weight_and_mask_buffer[192 +: 8];
            weight_buffer[5]  <= weight_and_mask_buffer[200 +: 32]; mask_buffer[5]  <= weight_and_mask_buffer[232 +: 8];
            weight_buffer[6]  <= weight_and_mask_buffer[240 +: 32]; mask_buffer[6]  <= weight_and_mask_buffer[272 +: 8];
            weight_buffer[7]  <= weight_and_mask_buffer[280 +: 32]; mask_buffer[7]  <= weight_and_mask_buffer[312 +: 8];
            weight_buffer[8]  <= weight_and_mask_buffer[320 +: 32]; mask_buffer[8]  <= weight_and_mask_buffer[352 +: 8];
            weight_buffer[9]  <= weight_and_mask_buffer[360 +: 32]; mask_buffer[9]  <= weight_and_mask_buffer[392 +: 8];
            weight_buffer[10] <= weight_and_mask_buffer[400 +: 32]; mask_buffer[10] <= weight_and_mask_buffer[432 +: 8];
            weight_buffer[11] <= weight_and_mask_buffer[440 +: 32]; mask_buffer[11] <= weight_and_mask_buffer[472 +: 8];
            weight_buffer[12] <= weight_and_mask_buffer[480 +: 32]; mask_buffer[12] <= weight_and_mask_buffer[512 +: 8];
            weight_buffer[13] <= weight_and_mask_buffer[520 +: 32]; mask_buffer[13] <= weight_and_mask_buffer[552 +: 8];
            weight_buffer[14] <= weight_and_mask_buffer[560 +: 32]; mask_buffer[14] <= weight_and_mask_buffer[592 +: 8];
            weight_buffer[15] <= weight_and_mask_buffer[600 +: 32]; mask_buffer[15] <= weight_and_mask_buffer[632 +: 8];
    
            // Load activations manually
            activation_buffer_reg[0] <= activation_buffer[0 +: 64];
            activation_buffer_reg[1] <= activation_buffer[64 +: 64];
            activation_buffer_reg[2] <= activation_buffer[128 +: 64];
            activation_buffer_reg[3] <= activation_buffer[192 +: 64];
            activation_buffer_reg[4] <= activation_buffer[256 +: 64];
            activation_buffer_reg[5] <= activation_buffer[320 +: 64];
            activation_buffer_reg[6] <= activation_buffer[384 +: 64];
            activation_buffer_reg[7] <= activation_buffer[448 +: 64];
        end
    end
    // 16 Engine Instances with Proper Output Mapping
    genvar eng, blk;
    generate
        for (eng=0; eng<16; eng=eng+1) begin : ENGINES
            // Each engine has 8 blocks
            wire [17:0] engine_results [0:7];  // 8 blocks x 18-bit
            // Shared Booth pre-encoder per engine
            wire [47:0] booth_encoded;
            booth_pre_encoder encoder (
                .weight(weight_buffer[eng]),
                .booth_encoded(booth_encoded)
            );
            // 8 Block Instances per engine
            for (blk=0; blk<8; blk=blk+1) begin : BLOCKS
                // Activation selector
                wire [31:0] selected_act;
                activation_selector selector (
                    .clk(clk),
                    .reset(reset),
                    .mask(mask_buffer[eng]),
                    .activations(activation_buffer_reg[blk]),  // Vertical sharing
                    .selected_act(selected_act)
                );
                // Block MAC unit
                block_mac_unit mac_block (
                    .booth_encoded(booth_encoded),
                    .selected_act(selected_act),
                    .block_result(engine_results[blk])
                );
            end
            // Output mapping
            for (blk=0; blk<8; blk=blk+1) begin
                assign result_buffer[(eng*8*18) + (blk*18) +: 18] = engine_results[blk];
            end
        end
    endgenerate
endmodule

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
        $display("\nTest Case 2: 50% Sparsity");
        load_test_data(0.5);  // 50% sparsity
        verify_results(0.5);
        // Test Case 3: 75% sparsity
        $display("\nTest Case 3: 75% Sparsity");
        load_test_data(0.75); // 75% sparsity
        verify_results(0.75);
        // Test Case 4: 87.5% sparsity (paper's max case)
        $display("\nTest Case 4: 87.5% Sparsity");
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