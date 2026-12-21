// ==============================================================================
// Module: fast_to_slow_pulse_sync
// Description: Fast-to-Slow Pulse-to-Pulse CDC Synchronizer with Handshake (Closed-Loop)
// Structure (Exactly matches circuit diagram):
//   - Clock A domain (Fast Clock):
//       * Left MUX : Clears request when Ack is received, else retains state (0: req_q, 1: 0)
//       * Right MUX: Sets request when input pulse arrives, else passes Left MUX output (0: mux_left, 1: 1)
//       * Clock A Register (Req FF): Stores request state (req_q)
//       * Double FF Synchronizer: 2 FFs synchronizing Ack from Clock B back to Clock A
//   - Clock B domain (Slow Clock):
//       * Double FF Synchronizer: 2 FFs synchronizing Req from Clock A to Clock B
//       * 3rd Delay FF: Produces delayed version of synchronized request (Ack)
//       * 2-Input AND Gate + Inverter: Generates single-cycle pulse_out in Clock B domain
// ==============================================================================

module fast_to_slow_pulse_sync (
    input  wire clk_a,      // Source domain clock (Fast Clock A)
    input  wire rst_n,      // Active-low asynchronous reset
    input  wire clk_b,      // Destination domain clock (Slow Clock B)
    input  wire pulse_in,   // Input fast pulse in Clock A domain
    output wire pulse_out   // Synchronized 1-cycle pulse in Slow Clock B domain
);

    // Clock A domain signals
    wire mux_left_out;
    wire mux_right_out;
    reg  req_q;
    reg  ack_sync_a1;
    reg  ack_sync_a2;

    // Clock B domain signals
    reg  req_sync_b1;
    reg  req_sync_b2;
    reg  req_sync_b3;
    wire ack_b;

    // --------------------------------------------------------------------------
    // Clock A Domain: MUX Logic (Closed-loop Latch / Clear)
    // --------------------------------------------------------------------------
    // Left MUX: When ack_sync_a2 is 1 (Ack arrived), select 0 to clear request.
    //           When ack_sync_a2 is 0, select req_q to hold state.
    assign mux_left_out = (ack_sync_a2) ? 1'b0 : req_q;

    // Right MUX: When pulse_in is 1, select 1 to assert request.
    //            When pulse_in is 0, pass output from Left MUX.
    assign mux_right_out = (pulse_in) ? 1'b1 : mux_left_out;

    // Clock A Register (Req Flip-Flop)
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            req_q <= 1'b0;
        end else begin
            req_q <= mux_right_out;
        end
    end

    // --------------------------------------------------------------------------
    // Clock B Domain: Double FF Synchronizer + Delay FF + Pulse Generator
    // --------------------------------------------------------------------------
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin
            req_sync_b1 <= 1'b0;
            req_sync_b2 <= 1'b0;
            req_sync_b3 <= 1'b0;
        end else begin
            req_sync_b1 <= req_q;        // 1st synchronizer stage in clk_b
            req_sync_b2 <= req_sync_b1;  // 2nd synchronizer stage in clk_b
            req_sync_b3 <= req_sync_b2;  // 3rd delay stage in clk_b
        end
    end

    // Rising edge detector in Clock B: AND gate with inverted delay
    assign pulse_out = req_sync_b2 & (~req_sync_b3);

    // Acknowledge signal is taken from the 3rd flip-flop in clk_b
    assign ack_b = req_sync_b3;

    // --------------------------------------------------------------------------
    // Clock A Domain: Double FF Synchronizer for Acknowledge Feedback
    // --------------------------------------------------------------------------
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            ack_sync_a1 <= 1'b0;
            ack_sync_a2 <= 1'b0;
        end else begin
            ack_sync_a1 <= ack_b;        // 1st synchronizer stage in clk_a
            ack_sync_a2 <= ack_sync_a1;  // 2nd synchronizer stage in clk_a (controls Left MUX)
        end
    end

endmodule
