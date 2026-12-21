`timescale 1ns / 1ps

// ==============================================================================
// Testbench: tb_double_ff_sync
// Description: Testbench for the Double Flip-Flop Synchronizer
// Features:
//   - Independent clocks: clk_a (Period = 20ns) and clk_b (Period = 13ns)
//   - Asynchronous data transitions
//   - Automatic waveform dumping (VCD) and console monitoring
// ==============================================================================

module tb_double_ff_sync;

    // Signals
    reg  clk_a;
    reg  clk_b;
    reg  rst_n;
    reg  d_in;
    wire d_out;

    // Instantiate Device Under Test (DUT)
    double_ff_sync uut (
        .clk_a (clk_a),
        .rst_n (rst_n),
        .clk_b (clk_b),
        .d_in  (d_in),
        .d_out (d_out)
    );

    // Clock A Generation: 50 MHz (Period = 20 ns, toggle every 10 ns)
    initial clk_a = 0;
    always #10 clk_a = ~clk_a;

    // Clock B Generation: ~77 MHz (Period = 13 ns, toggle every 6.5 ns)
    initial clk_b = 0;
    always #6.5 clk_b = ~clk_b;

    // Test Sequence
    initial begin
        // Setup waveform dumping for viewing
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_double_ff_sync);

        // Initialize inputs
        rst_n = 1'b0;
        d_in  = 1'b0;

        // Apply reset for 25 ns
        #25;
        rst_n = 1'b1;
        #15;

        // Test Case 1: Drive d_in to 1 in Clock A domain
        @(posedge clk_a);
        d_in = 1'b1;
        $display("[Time %0t ns] Driven d_in = 1 on clk_a", $time);

        // Wait several Clock B cycles to observe synchronization
        repeat (6) @(posedge clk_b);
        $display("[Time %0t ns] Output d_out = %b in clk_b", $time, d_out);

        // Test Case 2: Drive d_in to 0 in Clock A domain
        @(posedge clk_a);
        d_in = 1'b0;
        $display("[Time %0t ns] Driven d_in = 0 on clk_a", $time);

        // Wait several Clock B cycles
        repeat (6) @(posedge clk_b);
        $display("[Time %0t ns] Output d_out = %b in clk_b", $time, d_out);

        // Test Case 3: Another pulse transition
        @(posedge clk_a);
        d_in = 1'b1;
        #40;
        @(posedge clk_a);
        d_in = 1'b0;

        repeat (8) @(posedge clk_b);
        $display("[Time %0t ns] Simulation finished successfully!", $time);
        $finish;
    end

endmodule
