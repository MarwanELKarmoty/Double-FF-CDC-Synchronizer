// ==============================================================================
// Module: slow_to_fast_pulse_sync
// Description: Slow-to-Fast Pulse-to-Pulse CDC Synchronizer
// Structure:
//   - Clock A domain (Slow Clock):
//       * 1 Flip-Flop capturing the input pulse/level
//   - Clock B domain (Fast Clock):
//       * 2 Flip-Flop Synchronizer resolving metastability
//       * 1 Delay Flip-Flop
//       * 2-Input AND gate with Inverter on the delayed output
//         forming a positive edge detector (generates 1-cycle pulse in Clock B)
// ==============================================================================

module slow_to_fast_pulse_sync (
    input  wire clk_a,      // Source domain clock (Slow Clock A)
    input  wire rst_n,      // Active-low asynchronous reset
    input  wire clk_b,      // Destination domain clock (Fast Clock B)
    input  wire pulse_in,   // Input pulse in Clock A domain
    output wire pulse_out   // Synchronized 1-cycle pulse in Clock B domain
);

    // Register in Clock A domain
    reg q_a;

    // Registers in Clock B domain
    reg sync_b1;
    reg sync_b2;
    reg sync_b3;

    // --------------------------------------------------------------------------
    // Clock A Domain: Input Register
    // --------------------------------------------------------------------------
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            q_a <= 1'b0;
        end else begin
            q_a <= pulse_in;
        end
    end

    // --------------------------------------------------------------------------
    // Clock B Domain: Double FF Synchronizer + Delay Register
    // --------------------------------------------------------------------------
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin
            sync_b1 <= 1'b0;
            sync_b2 <= 1'b0;
            sync_b3 <= 1'b0;
        end else begin
            sync_b1 <= q_a;      // 1st synchronizer stage
            sync_b2 <= sync_b1;  // 2nd synchronizer stage
            sync_b3 <= sync_b2;  // 3rd delay stage for edge detection
        end
    end

    // --------------------------------------------------------------------------
    // Clock B Domain: Rising-Edge Detector Logic (AND gate with inverted delayed input)
    // --------------------------------------------------------------------------
    assign pulse_out = sync_b2 & (~sync_b3);

endmodule
