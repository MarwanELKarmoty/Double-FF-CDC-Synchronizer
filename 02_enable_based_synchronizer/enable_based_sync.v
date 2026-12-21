// ==============================================================================
// Module: enable_based_sync
// Description: Enable-Based (Load-Enable / MUX CDC) Synchronizer for multi-bit data
// Structure:
//   - Clock 1 (clk1) domain:
//       * F0 : Multi-bit data register (holds stable data)
//       * FE0: Enable control register
//   - Clock 2 (clk2) domain:
//       * FE1: 1st stage synchronizer flip-flop for Enable
//       * FE2: 2nd stage synchronizer flip-flop for Enable
//       * F1 : Destination multi-bit data register loaded when FE2 is asserted
// ==============================================================================

module enable_based_sync #(
    parameter DATA_WIDTH = 8
)(
    input  wire                  clk1,        // Transmitter clock domain
    input  wire                  rst_n,       // Active-low asynchronous reset
    input  wire                  clk2,        // Receiver clock domain
    input  wire [DATA_WIDTH-1:0] data_in,     // Multi-bit data input from clk1
    input  wire                  en_in,       // Control/Enable signal in clk1
    output reg  [DATA_WIDTH-1:0] data_out,    // Synchronized multi-bit data in clk2
    output wire                  data_valid   // Data valid flag in clk2 (FE2)
);

    // Registers in clk1 domain
    reg [DATA_WIDTH-1:0] F0;
    reg                  FE0;

    // Synchronizer registers in clk2 domain
    reg FE1;
    reg FE2;

    // --------------------------------------------------------------------------
    // clk1 Domain: Data Register (F0) and Enable Register (FE0)
    // --------------------------------------------------------------------------
    always @(posedge clk1 or negedge rst_n) begin
        if (!rst_n) begin
            F0  <= {DATA_WIDTH{1'b0}};
            FE0 <= 1'b0;
        end else begin
            F0  <= data_in;
            FE0 <= en_in;
        end
    end

    // --------------------------------------------------------------------------
    // clk2 Domain: Double FF Synchronizer for Enable (FE1, FE2)
    // --------------------------------------------------------------------------
    always @(posedge clk2 or negedge rst_n) begin
        if (!rst_n) begin
            FE1 <= 1'b0;
            FE2 <= 1'b0;
        end else begin
            FE1 <= FE0;  // 1st stage synchronizer
            FE2 <= FE1;  // 2nd stage synchronizer (metastability resolved)
        end
    end

    // --------------------------------------------------------------------------
    // clk2 Domain: Destination Data Register (F1) with Load Enable
    // --------------------------------------------------------------------------
    // Data is safely sampled from F0 only when the synchronized enable FE2 is active.
    always @(posedge clk2 or negedge rst_n) begin
        if (!rst_n) begin
            data_out <= {DATA_WIDTH{1'b0}};
        end else if (FE2) begin
            data_out <= F0;   // Capture data across domains safely
        end
    end

    // Expose synchronized enable as valid indicator
    assign data_valid = FE2;

endmodule
