`timescale 1ns/1ps

module booth_pre_encoder (
    input wire clk,
    input wire reset,
    input wire [31:0] weight,       // 4×8b weights // 4 weights, each 8 bits
    output reg [47:0] booth_encoded // 4×12b encoded (4 pprows × 3b) // 4 weights(MACs) × 4 partial products/mac × 3b(z,n,o) = 48 bits
);

    // Booth encoding function // Lookup table: converts 3 bits into Booth-encoded 3-bit control signals
    function automatic [2:0] booth_lut;
        input [2:0] booth_bits;
        begin
            case (booth_bits)
                3'b000: booth_lut = 3'b100; // +0
                3'b001: booth_lut = 3'b001; // +1
                3'b010: booth_lut = 3'b001; // +1
                3'b011: booth_lut = 3'b000; // +2
                3'b100: booth_lut = 3'b010; // -2
                3'b101: booth_lut = 3'b011; // -1
                3'b110: booth_lut = 3'b011; // -1
                3'b111: booth_lut = 3'b110; // -0
            endcase
        end
    endfunction

    // Pipeline register
    reg [31:0] weight_reg; // Registered input to improve timing
    
    always @(posedge clk) begin
        if (reset) begin
            weight_reg <= 32'b0;
            booth_encoded <= 48'b0;
        end else begin
            weight_reg <= weight; // Register the input weights
            
            // Encode each 8b weight into 12b (4 pprows × 3b) // Each 8b weight creates 4 partial products (3b each) Total 12b per weight
            booth_encoded[11:0]  <= {
                booth_lut({weight_reg[7], weight_reg[6], weight_reg[5]}),
                booth_lut({weight_reg[5], weight_reg[4], weight_reg[3]}),
                booth_lut({weight_reg[3], weight_reg[2], weight_reg[1]}),
                booth_lut({weight_reg[1], weight_reg[0], 1'b0})
            };
            
            booth_encoded[23:12] <= {
                booth_lut({weight_reg[15], weight_reg[14], weight_reg[13]}),
                booth_lut({weight_reg[13], weight_reg[12], weight_reg[11]}),
                booth_lut({weight_reg[11], weight_reg[10], weight_reg[9]}),
                booth_lut({weight_reg[9], weight_reg[8], 1'b0})
            };
            
            booth_encoded[35:24] <= {
                booth_lut({weight_reg[23], weight_reg[22], weight_reg[21]}),
                booth_lut({weight_reg[21], weight_reg[20], weight_reg[19]}),
                booth_lut({weight_reg[19], weight_reg[18], weight_reg[17]}),
                booth_lut({weight_reg[17], weight_reg[16], 1'b0})
            };
            
            booth_encoded[47:36] <= {
                booth_lut({weight_reg[31], weight_reg[30], weight_reg[29]}),
                booth_lut({weight_reg[29], weight_reg[28], weight_reg[27]}),
                booth_lut({weight_reg[27], weight_reg[26], weight_reg[25]}),
                booth_lut({weight_reg[25], weight_reg[24], 1'b0})
            };
        end
    end
endmodule

/*`timescale 1ns/1ps
(* keep_hierarchy = "soft" *)
module booth_pre_encoder (
    input wire clk,
    input wire reset,
    input wire [31:0] weight,       // 4x 8-bit weights
    output reg [47:0] booth_encoded // 4x 12-bit encoded controls
);

    // Use LUT6-based encoding for better FPGA utilization
    function automatic [2:0] booth_lut;
        input [2:0] booth_bits;
        begin
            case (booth_bits)
                3'b000: booth_lut = 3'b100; // +0
                3'b001: booth_lut = 3'b001; // +1
                3'b010: booth_lut = 3'b001; // +1
                3'b011: booth_lut = 3'b000; // +2
                3'b100: booth_lut = 3'b010; // -2
                3'b101: booth_lut = 3'b011; // -1
                3'b110: booth_lut = 3'b011; // -1
                3'b111: booth_lut = 3'b110; // -0
            endcase
        end
    endfunction

    // Pipeline registers for better timing
    reg [31:0] weight_reg;
    always @(posedge clk) begin
        if (reset) begin
            weight_reg <= 32'b0;
            booth_encoded <= 48'b0;
        end else begin
            weight_reg <= weight;
            
            // Unrolled for better performance
            booth_encoded[11:0]  <= {booth_lut({weight_reg[7], weight_reg[6], weight_reg[5]}),
                                    booth_lut({weight_reg[5], weight_reg[4], weight_reg[3]}),
                                    booth_lut({weight_reg[3], weight_reg[2], weight_reg[1]}),
                                    booth_lut({weight_reg[1], weight_reg[0], 1'b0})};
                                    
            booth_encoded[23:12] <= {booth_lut({weight_reg[15], weight_reg[14], weight_reg[13]}),
                                    booth_lut({weight_reg[13], weight_reg[12], weight_reg[11]}),
                                    booth_lut({weight_reg[11], weight_reg[10], weight_reg[9]}),
                                    booth_lut({weight_reg[9], weight_reg[8], 1'b0})};
                                    
            booth_encoded[35:24] <= {booth_lut({weight_reg[23], weight_reg[22], weight_reg[21]}),
                                    booth_lut({weight_reg[21], weight_reg[20], weight_reg[19]}),
                                    booth_lut({weight_reg[19], weight_reg[18], weight_reg[17]}),
                                    booth_lut({weight_reg[17], weight_reg[16], 1'b0})};
                                    
            booth_encoded[47:36] <= {booth_lut({weight_reg[31], weight_reg[30], weight_reg[29]}),
                                    booth_lut({weight_reg[29], weight_reg[28], weight_reg[27]}),
                                    booth_lut({weight_reg[27], weight_reg[26], weight_reg[25]}),
                                    booth_lut({weight_reg[25], weight_reg[24], 1'b0})};
        end
    end
endmodule*/