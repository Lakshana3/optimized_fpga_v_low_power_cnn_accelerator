`timescale 1ns/1ps
module block_mac_unit (
    input wire [47:0] booth_encoded,  // 4x 12-bit encoded weights
    input wire [31:0] selected_act,   // 4x 8-bit selected activations
    output wire [17:0] block_result   // 18-bit result (10 sum + 8 carry)
);
    // Instantiate 4 MAC Units
	wire [15:0] full_result [0:3];
    genvar i;
    generate
        for (i=0; i<4; i=i+1) begin : MAC_UNITS
            mac_unit mac_inst (
                .booth_encoded(booth_encoded[12*i +: 12]),
                .selected_act(selected_act[8*i +: 8]),
				.full_result(full_result[i])
            );
        end
    endgenerate
    assign block_result = full_result[0] + full_result[1] + full_result[2] + full_result[3];
endmodule
