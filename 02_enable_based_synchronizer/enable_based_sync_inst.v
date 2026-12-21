// ==============================================================================
// Module: enable_based_sync_inst
// Description: Second CDC Synchronizer (Enable-Based Multi-Bit Synchronizer)
//              Built structurally by instantiating 1-flip-flop modules:
//                - F0  : Transmitter multi-bit data register (clocked by clk1)
//                - FE0 : Transmitter 1-bit enable flip-flop (clocked by clk1)
//                - FE1 : 1st stage synchronizer flip-flop (clocked by clk2)
//                - FE2 : 2nd stage synchronizer flip-flop (clocked by clk2)
//                - F1  : Receiver multi-bit data register with load enable (clocked by clk2)
// ==============================================================================

module enable_based_sync_inst #(
    parameter DATA_WIDTH = 8
)(
    input  wire                  clk1,        // Transmitter clock domain (clk1)
    input  wire                  rst_n,       // Active-low asynchronous reset
    input  wire                  clk2,        // Receiver clock domain (clk2)
    input  wire [DATA_WIDTH-1:0] data_in,     // Multi-bit data input from clk1
    input  wire                  en_in,       // Control/Enable signal in clk1
    output wire [DATA_WIDTH-1:0] data_out,    // Synchronized multi-bit data in clk2
    output wire                  data_valid   // Synchronized enable flag (FE2) in clk2
);

    // Internal interconnection wires between instantiated flip-flops
    wire [DATA_WIDTH-1:0] f0_to_f1_bus;   // Bus connecting F0 output to F1 input
    wire                  fe0_q;          // Output of FE0 flip-flop
    wire                  fe1_q;          // Output of FE1 flip-flop
    wire                  fe2_q;          // Output of FE2 flip-flop (drives En of F1)

    // --------------------------------------------------------------------------
    // clk1 Domain Instances
    // --------------------------------------------------------------------------

    // Instance F0: Multi-bit data register in clk1 domain (always enabled)
    d_ff_en #(
        .WIDTH(DATA_WIDTH)
    ) inst_F0 (
        .clk   (clk1),
        .rst_n (rst_n),
        .en    (1'b1),            // Always enabled to track data_in
        .d     (data_in),
        .q     (f0_to_f1_bus)     // Stable data bus across CDC boundary
    );

    // Instance FE0: 1-bit enable flip-flop in clk1 domain
    d_ff inst_FE0 (
        .clk   (clk1),
        .rst_n (rst_n),
        .d     (en_in),
        .q     (fe0_q)
    );

    // --------------------------------------------------------------------------
    // clk2 Domain Instances (Synchronizer + Destination Register)
    // --------------------------------------------------------------------------

    // Instance FE1: 1st stage synchronizer flip-flop in clk2 domain
    d_ff inst_FE1 (
        .clk   (clk2),
        .rst_n (rst_n),
        .d     (fe0_q),
        .q     (fe1_q)
    );

    // Instance FE2: 2nd stage synchronizer flip-flop in clk2 domain (resolves metastability)
    d_ff inst_FE2 (
        .clk   (clk2),
        .rst_n (rst_n),
        .d     (fe1_q),
        .q     (fe2_q)
    );

    // Instance F1: Destination multi-bit register with clock enable (En = FE2)
    d_ff_en #(
        .WIDTH(DATA_WIDTH)
    ) inst_F1 (
        .clk   (clk2),
        .rst_n (rst_n),
        .en    (fe2_q),            // Enabled by the synchronized enable FE2
        .d     (f0_to_f1_bus),     // Captures stable data from F0
        .q     (data_out)
    );

    // Output assignment: FE2 serves as valid flag in clk2
    assign data_valid = fe2_q;

endmodule
