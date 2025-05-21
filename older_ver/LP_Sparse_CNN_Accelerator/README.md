includes sim, src, constrs

booth_pre_encoder.v
generate_pprow.v
activation_selector.v
mac_unit.v
block_mac_unit.v
sparse_cnn_accelerator_top.v





This is my base paper - A Low-Power Sparse Convolutional Neural Network Accelerator With Pre-Encoding Radix-4 Booth Multiplier
I'm going to implement the design in  the base paper on an fpga
first understand this: According to the base paper
there are 16 engines
each engine has 8 blocks
each block has 1 activation selector and 4 MAC units and accumulation unit
the activation selector gets in 64bits (8 * 8bits) activation signal and 8 bit mask signal and gives out 32 bit Act signal
each MAC unit gets 12 bits preencoded weight(3 signals for each of the 4 pprows) and 8 bit act
the 32 bit weight gets preencoded - each 8 bit is preenocded into signals zero,neg,ot for each pprow so 3 signals * 4pprow/MAC * 4 MACs = 48bits gets into the block MAC unit(4 MACs) 
the output of the 4 MACs are added together in the accumulation unit which is then stored as result 
Since we are not implementing the entire neural network we can remove this for now - Bias Offset Handling
 The paper's activation selector supports full-range sparsity (0-100%) with a more sophisticated two-cycle mode for <50% sparsity
 I havee already created the sub modules - booth_pre_encoder, generate_pprow , activation_selector , mac_unit , block_mac_unit 
now create a top module which includes all of these modules according tot he base paper
there are 16 engines
each engine has 8 blocks
each block has 1 activation selector and 4 MAC units and accumulation unit
the final result frrom the addition of 4 MAC unit results will be stored in result buffer
Make sure this is optimized for FPGA
there is a weight and mask buffer (32+8)*16=640bits
and activation buffer (64*8)=512bits
the top module shld have 
i/p: clk, reset, weight and mask buffer, activation buffer and output results
inside the top module, the 16 (32b weight and 8b mask) shld be separeted and given to 16 engines. each engine shld have a booth_pre_encoder module separately
the activations froma activation buffer shld be separated into 8 64 bit activations and be given to each block in an engine. (each engine has 8 blocks(block0 to block7) and the same 64b activation shld be given to block0 of all engines)
each block shld have an activation selector, generate_pprow, mac_unit and block_mac_unit module
each block shld receive i/p - 8b mask, 48b booth_encoded weight and 64b activation and o/p- result 18b
note: each block in an engine shld receive the same 8b mask and same 48b encoded weight 
the entire code must be properly pipelined 
ALSO clk and reset shld be running thro at all necessary modules
please change wherever necessary:
