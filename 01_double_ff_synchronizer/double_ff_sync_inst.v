// ==============================================================================
// Module: double_ff_sync_inst
// Description: Double Flip-Flop Synchronizer built by instantiating 4 individual
//              1-flip-flop (d_ff) modules:
//                - inst_qa    : Transmitter Flip-Flop in Clock A domain
//                - inst_sync1 : 1st Stage Synchronizer Flip-Flop in Clock B domain
//                - inst_sync2 : 2nd Stage Synchronizer Flip-Flop in Clock B domain
//                - inst_rx    : Output Receiver Flip-Flop in Clock B domain
// ==============================================================================

module double_ff_sync_inst (
    input  wire clk_a,     // Source domain clock (Clock A)
    input  wire rst_n,     // Active-low asynchronous reset
    input  wire clk_b,     // Destination domain clock (Clock B)
    input  wire d_in,      // Asynchronous data input from source domain
    output wire d_out      // Synchronized data output in destination domain
);

    // Internal wires connecting the flip-flop instances
    wire qa_to_sync1;      // Wire from Clock A FF output to 1st Clock B FF input
    wire sync1_to_sync2;   // Wire from 1st sync FF to 2nd sync FF
    wire sync2_to_rx;      // Wire from 2nd sync FF to output register

    // --------------------------------------------------------------------------
    // Clock A Domain Instance: Transmitter Flip-Flop
    // --------------------------------------------------------------------------
    d_ff inst_qa (
        .clk   (clk_a),
        .rst_n (rst_n),
        .d     (d_in),
        .q     (qa_to_sync1)
    );

    // --------------------------------------------------------------------------
    // Clock B Domain Instances: Double FF Synchronizer + Output Register
    // --------------------------------------------------------------------------

    // Stage 1: Captures asynchronous signal (may experience metastability)
    d_ff inst_sync1 (
        .clk   (clk_b),
        .rst_n (rst_n),
        .d     (qa_to_sync1),
        .q     (sync1_to_sync2)
    );

    // Stage 2: Resolves metastability
    d_ff inst_sync2 (
        .clk   (clk_b),
        .rst_n (rst_n),
        .d     (sync1_to_sync2),
        .q     (sync2_to_rx)
    );

    // Destination Output Register: Drives synchronized output
    d_ff inst_rx (
        .clk   (clk_b),
        .rst_n (rst_n),
        .d     (sync2_to_rx),
        .q     (d_out)
    );

endmodule
