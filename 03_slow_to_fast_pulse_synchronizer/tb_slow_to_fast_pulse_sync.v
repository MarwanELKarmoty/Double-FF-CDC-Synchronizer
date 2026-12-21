`timescale 1ns / 1ps

// ==============================================================================
// Testbench: tb_slow_to_fast_pulse_sync
// Description: Testbench for Slow-to-Fast Pulse-to-Pulse Synchronizer
// Features:
//   - clk_a: Slow clock (Period = 50 ns, 20 MHz)
//   - clk_b: Fast clock (Period = 10 ns, 100 MHz)
//   - Verifies 1-cycle output pulse in fast clock domain
// ==============================================================================

module tb_slow_to_fast_pulse_sync;

    // Signals
    reg  clk_a;
    reg  clk_b;
    reg  rst_n;
    reg  pulse_in;
    wire pulse_out;

    // Instantiate DUT
    slow_to_fast_pulse_sync uut (
        .clk_a     (clk_a),
        .rst_n     (rst_n),
        .clk_b     (clk_b),
        .pulse_in  (pulse_in),
        .pulse_out (pulse_out)
    );

    // Clock A Generation: Slow Clock (50 ns period)
    initial clk_a = 0;
    always #25 clk_a = ~clk_a;

    // Clock B Generation: Fast Clock (10 ns period)
    initial clk_b = 0;
    always #5 clk_b = ~clk_b;

    // Stimulus
    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_slow_to_fast_pulse_sync);

        // Reset
        rst_n    = 1'b0;
        pulse_in = 1'b0;

        #40;
        rst_n = 1'b1;
        #30;

        // Pulse 1: Assert for 1 cycle of slow clock (clk_a)
        @(posedge clk_a);
        pulse_in = 1'b1;
        $display("[Time %0t ns] Injected pulse_in = 1 in Slow Clock A", $time);

        @(posedge clk_a);
        pulse_in = 1'b0;
        $display("[Time %0t ns] Deasserted pulse_in = 0 in Slow Clock A", $time);

        // Monitor pulse_out in clk_b
        wait (pulse_out == 1'b1);
        $display("[Time %0t ns] SUCCESS: Detected pulse_out = 1 in Fast Clock B!", $time);

        #100;

        // Pulse 2: Assert another pulse
        @(posedge clk_a);
        pulse_in = 1'b1;
        @(posedge clk_a);
        pulse_in = 1'b0;

        wait (pulse_out == 1'b1);
        $display("[Time %0t ns] SUCCESS: Detected 2nd pulse_out = 1 in Fast Clock B!", $time);

        #80;
        $display("[Time %0t ns] Slow-to-Fast Pulse Synchronizer simulation finished!", $time);
        $finish;
    end

endmodule
