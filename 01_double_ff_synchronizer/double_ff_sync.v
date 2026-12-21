// ==============================================================================
// Module: double_ff_sync
// Description: Double Flip-Flop Synchronizer for CDC (Clock Domain Crossing)
// Structure:
//   - 1 Flip-Flop in Source Domain (Clock A)
//   - 2 Flip-Flops in Destination Domain (Clock B) for Metastability Resolution
//   - 1 Output Flip-Flop in Destination Domain (Clock B)
// ==============================================================================

module double_ff_sync (
    input  wire clk_a,     // Source domain clock (Clock A)
    input  wire rst_n,     // Active-low asynchronous reset
    input  wire clk_b,     // Destination domain clock (Clock B)
    input  wire d_in,      // Asynchronous data input from source domain
    output reg  d_out      // Synchronized data output in destination domain
);

    // Flip-flop output in Clock A domain
    reg q_a;

    // Synchronizer flip-flops in Clock B domain
    reg sync_ff1;
    reg sync_ff2;

    // --------------------------------------------------------------------------
    // Source Domain Register (Clock A)
    // --------------------------------------------------------------------------
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            q_a <= 1'b0;
        end else begin
            q_a <= d_in;
        end
    end

    // --------------------------------------------------------------------------
    // Destination Domain: Double FF Synchronizer + Output Register (Clock B)
    // --------------------------------------------------------------------------
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin
            sync_ff1 <= 1'b0;
            sync_ff2 <= 1'b0;
            d_out    <= 1'b0;
        end else begin
            sync_ff1 <= q_a;       // 1st synchronizer stage (captures async signal)
            sync_ff2 <= sync_ff1;   // 2nd synchronizer stage (resolves metastability)
            d_out    <= sync_ff2;   // Final registered output in Clock B domain
        end
    end

endmodule
