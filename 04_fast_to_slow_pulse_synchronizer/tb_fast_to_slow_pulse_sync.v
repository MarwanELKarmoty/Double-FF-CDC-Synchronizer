`timescale 1ns / 1ps

// ==============================================================================
// Testbench: tb_fast_to_slow_pulse_sync
// Description: Testbench for Fast-to-Slow Pulse-to-Pulse Synchronizer
// Features:
//   - clk_a: Fast clock (Period = 10 ns, 100 MHz)
//   - clk_b: Slow clock (Period = 45 ns, ~22.2 MHz)
//   - Generates narrow 1-cycle fast pulse (10 ns) in clk_a
//   - Verifies that request is stretched, captured across CDC, edge-detected into
//     a 1-cycle slow pulse in clk_b, and automatically cleared via Ack feedback.
// ==============================================================================

module tb_fast_to_slow_pulse_sync;

    // Signals
    reg  clk_a;
    reg  clk_b;
    reg  rst_n;
    reg  pulse_in;
    wire pulse_out;

    // Instantiate DUT
    fast_to_slow_pulse_sync uut (
        .clk_a     (clk_a),
        .rst_n     (rst_n),
        .clk_b     (clk_b),
        .pulse_in  (pulse_in),
        .pulse_out (pulse_out)
    );

    // Fast Clock A: 10 ns period (100 MHz)
    initial clk_a = 0;
    always #5 clk_a = ~clk_a;

    // Slow Clock B: 45 ns period (~22.2 MHz)
    initial clk_b = 0;
    always #22.5 clk_b = ~clk_b;

    // Stimulus
    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_fast_to_slow_pulse_sync);

        // Reset
        rst_n    = 1'b0;
        pulse_in = 1'b0;

        #40;
        rst_n = 1'b1;
        #25;

        // Pulse 1: Single cycle of fast clock (only 10 ns wide!)
        @(posedge clk_a);
        pulse_in = 1'b1;
        $display("[Time %0t ns] Injected fast 10ns pulse_in = 1 in Fast Clock A", $time);

        @(posedge clk_a);
        pulse_in = 1'b0;
        $display("[Time %0t ns] Deasserted pulse_in = 0 in Fast Clock A", $time);

        // Wait to observe synchronized pulse in Slow Clock B
        wait (pulse_out == 1'b1);
        $display("[Time %0t ns] SUCCESS: Slow Clock B detected synchronized pulse_out = 1!", $time);

        // Wait for closed-loop handshake to complete and clear req_q
        wait (uut.req_q == 1'b0);
        $display("[Time %0t ns] Handshake completed: req_q successfully cleared via Ack feedback!", $time);

        #150;

        // Pulse 2: Second pulse to confirm readiness for next transaction
        @(posedge clk_a);
        pulse_in = 1'b1;
        $display("[Time %0t ns] Injected 2nd fast pulse_in = 1", $time);

        @(posedge clk_a);
        pulse_in = 1'b0;

        wait (pulse_out == 1'b1);
        $display("[Time %0t ns] SUCCESS: 2nd pulse_out detected in Slow Clock B!", $time);

        wait (uut.req_q == 1'b0);
        $display("[Time %0t ns] 2nd Handshake completed!", $time);

        #120;
        $display("[Time %0t ns] Fast-to-Slow Pulse Synchronizer test passed completely!", $time);
        $finish;
    end

endmodule
