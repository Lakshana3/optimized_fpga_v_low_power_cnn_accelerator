// Top-level module for sparse CNN accelerator
// Implements 16 engines with 8 blocks each, following the paper's architecture
module Sparse_CNN_Accelerator (
    input clk,                   // System clock
    input rst,                   // Active-high reset
    // Memory interface
    input [639:0] weight_mask_buffer, // Packed 16x32b weights + 16x8b masks (640 bits total)
    input [511:0] activation_buffer,  // Packed 8x64b activations (512 bits total)
    input load_weights,          // Pulse to load new weights/masks
    input load_activations,      // Pulse to load new activations
    input start,                 // Starts computation
    // Output interface
    output [15:0][31:0] output_channel, // 16 output channels (32b each)
    output done                  // Asserted when computation complete
);

    // =============================================
    // Memory Storage Registers
    // =============================================
    
    // Weight storage (16 engines, 32b each)
    reg [31:0] weights [0:15];
    // Mask storage (16 engines, 8b each)
    reg [7:0] masks [0:15]; 
    // Activation storage (8 blocks, 64b each)
    reg [63:0] activations [0:7];
    // Current masks being processed (updated during 2nd cycle if needed)
    reg [15:0][7:0] current_masks;

    // =============================================
    // Finite State Machine (FSM) Control
    // =============================================
    
    // FSM states
    typedef enum logic [1:0] {
        IDLE,        // Waiting for start signal
        FIRST_CYCLE, // Processing first set of activations
        SECOND_CYCLE,// Processing remaining activations (<50% sparsity)
        DONE         // Computation complete
    } state_t;
    
    // Current and next state registers
    state_t current_state, next_state;

    // =============================================
    // Engine Control Signals
    // =============================================
    
    // Which engines are currently active
    reg [15:0] engine_active;
    // Which engines need second cycle processing
    reg [15:0] needs_second_cycle;
    // Which engines have completed processing
    reg [15:0] processing_done;
    // Global sparsity setting (1 for >=50%, 0 for <50%)
    reg global_sparsity_ge_50;

    // =============================================
    // Activation Selector Interfaces
    // =============================================
    
    // Selected activations and updated masks (packed)
    // Format: {updated_mask[7:0], selected_act[31:0]}
    wire [39:0] selected_act [0:15][0:7];
    // Valid signals from each selector
    wire [15:0][0:7] sel_valid_out;
    // Second cycle request signals
    wire [15:0][0:7] sel_needs_second_cycle;
    // Control for using updated masks (second cycle)
    reg [15:0] use_second_mask;

    // =============================================
    // Result Accumulation
    // =============================================
    
    // Partial results from each cycle (16 engines, 2 cycles max)
    reg [31:0] partial_results [0:15][0:1];
    // Final accumulated results per engine
    reg [31:0] final_results [0:15];

    // =============================================
    // Weight and Activation Loading
    // =============================================
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            // Reset all storage registers
            for (int i = 0; i < 16; i = i + 1) begin
                weights[i] <= 0;
                masks[i] <= 0;
                current_masks[i] <= 0;
            end
            for (int i = 0; i < 8; i = i + 1) activations[i] <= 0;
        end 
        // Load new weights and masks
        else if (load_weights) begin
            for (int i = 0; i < 16; i = i + 1) begin
                // Each engine gets 40 bits: 32b weight + 8b mask
                weights[i] <= weight_mask_buffer[(i*40)+31:(i*40)];
                masks[i] <= weight_mask_buffer[(i*40)+39:(i*40)+32];
                current_masks[i] <= weight_mask_buffer[(i*40)+39:(i*40)+32];
            end
        end 
        // Load new activations
        else if (load_activations) begin
            for (int i = 0; i < 8; i = i + 1) begin
                // Each block gets 64 bits (8x8b activations)
                activations[i] <= activation_buffer[(i*64)+63:(i*64)];
            end
        end
    end

    // =============================================
    // FSM State Transition Logic
    // =============================================
    
    // State register update
    always @(posedge clk or posedge rst) begin
        if (rst) current_state <= IDLE;
        else current_state <= next_state;
    end

    // Next state logic
    always @(*) begin
        // Default to staying in current state
        next_state = current_state;
        
        case (current_state)
            IDLE: 
                // Transition to FIRST_CYCLE when started
                if (start) next_state = FIRST_CYCLE;
                
            FIRST_CYCLE: 
                // If any engine needs second cycle, go to SECOND_CYCLE
                // Otherwise go straight to DONE
                if (|needs_second_cycle) next_state = SECOND_CYCLE;
                else next_state = DONE;
                
            SECOND_CYCLE: 
                // After second cycle, computation is done
                next_state = DONE;
                
            DONE: 
                // Return to IDLE after completion
                next_state = IDLE;
        endcase
    end

    // =============================================
    // Engine Activation Control
    // =============================================
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            engine_active <= 0;
            use_second_mask <= 0;
        end else begin
            case (current_state)
                IDLE: 
                    // Activate all engines when starting
                    engine_active <= start ? 16'hFFFF : 0;
                    
                FIRST_CYCLE: begin
                    // Mark which engines need second cycle
                    use_second_mask <= needs_second_cycle;
                    // Only keep engines active that need second cycle
                    engine_active <= needs_second_cycle;
                end
                
                SECOND_CYCLE: 
                    // Deactivate all engines after second cycle
                    engine_active <= 0;
                    
                default: 
                    engine_active <= 0;
            endcase
        end
    end

    // =============================================
    // Engine and Block Instantiation
    // =============================================
    
    genvar eng, blk;
    generate
        // Create 16 processing engines
        for (eng = 0; eng < 16; eng = eng + 1) begin : ENGINE_GEN
            // Each engine has 8 processing blocks
            for (blk = 0; blk < 8; blk = blk + 1) begin : BLOCK_GEN
                // =================================
                // Activation Selector Instance
                // =================================
                ActivationSelector act_sel (
                    .clk(clk),
                    .rst(rst),
                    // Use updated mask if in second cycle, else use original mask
                    .mask(use_second_mask[eng] ? selected_act[eng][blk][39:32] : current_masks[eng]),
                    // Input activations for this block
                    .activations(activations[blk]),
                    // Global sparsity setting
                    .sparsity_ge_50(global_sparsity_ge_50),
                    // Output packed: {updated_mask, selected_activations}
                    .selected_act(selected_act[eng][blk]),
                    // Valid output signal
                    .valid_out(sel_valid_out[eng][blk]),
                    // Request for second cycle
                    .needs_second_cycle(sel_needs_second_cycle[eng][blk])
                );

                // =================================
                // MAC Processing (Booth Multiplier)
                // =================================
                // ... Instantiate your Booth multiplier here ...
                // Takes selected activation and weight, produces mac_result
                
                // =================================
                // Result Accumulation
                // =================================
                always @(posedge clk or posedge rst) begin
                    if (rst) begin
                        partial_results[eng][0] <= 0;
                        partial_results[eng][1] <= 0;
                        processing_done[eng] <= 0;
                    end else begin
                        // First cycle accumulation
                        if (current_state == FIRST_CYCLE && sel_valid_out[eng][blk]) begin
                            partial_results[eng][0] <= partial_results[eng][0] + mac_result;
                        end
                        // Second cycle accumulation (if needed)
                        if (current_state == SECOND_CYCLE && sel_valid_out[eng][blk]) begin
                            partial_results[eng][1] <= partial_results[eng][1] + mac_result;
                        end
                        // Mark engine as done when reaching DONE state
                        processing_done[eng] <= (current_state == DONE);
                    end
                end
            end

            // =================================
            // Final Result Accumulation per Engine
            // =================================
            always @(posedge clk) begin
                if (processing_done[eng]) begin
                    // Combine results from both cycles
                    final_results[eng] <= partial_results[eng][0] + partial_results[eng][1];
                end
            end
        end
    endgenerate

    // =============================================
    // Needs Second Cycle Detection
    // =============================================
    
    always @(*) begin
        needs_second_cycle = 0;
        // Check all blocks in each engine
        for (int eng = 0; eng < 16; eng = eng + 1) begin
            // If any block in engine needs second cycle, mark entire engine
            needs_second_cycle[eng] = |sel_needs_second_cycle[eng];
        end
    end

    // =============================================
    // Output Assignment
    // =============================================
    
    assign output_channel = final_results;
    assign done = (current_state == DONE);

endmodule