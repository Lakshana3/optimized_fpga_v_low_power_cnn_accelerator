// accelerator_types.vh
`ifndef ACCELERATOR_TYPES
`define ACCELERATOR_TYPES

typedef struct packed {
    logic neg;  // Negation signal
    logic ot;   // One/two selection 
    logic zero; // Zero detection
    logic cor;  // Correction term
} enc_data_t;

`endif