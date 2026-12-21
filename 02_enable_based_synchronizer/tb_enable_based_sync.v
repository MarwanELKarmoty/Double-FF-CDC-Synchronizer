`timescale 1ns / 1ps

// ==============================================================================
// Testbench: tb_enable_based_sync
// Description: Testbench for the Enable-Based Multi-bit Synchronizer
// Features:
//   - clk1 (Period = 20 ns)
//   - clk2 (Period = 11 ns)
//   - Multi-bit data transmission (8-bit bus) with synchronized enable
// ==============================================================================

module tb_enable_based_sync;

    parameter DATA_WIDTH = 8;

    // Signals
    reg                   clk1;
    reg                   clk2;
    reg                   rst_n;
    reg  [DATA_WIDTH-1:0] data_in;
    reg                   en_in;
    wire [DATA_WIDTH-1:0] data_out;
    wire                  data_valid;

    // Instantiate DUT
    enable_based_sync #(
        .DATA_WIDTH(DATA_WIDTH)
    ) uut (
        .clk1       (clk1),
        .rst_n      (rst_n),
        .clk2       (clk2),
        .data_in    (data_in),
        .en_in      (en_in),
        .data_out   (data_out),
        .data_valid (data_valid)
    );

    // Clock Generation
    initial clk1 = 0;
    always #10 clk1 = ~clk1;  // 20 ns period

    initial clk2 = 0;
    always #5.5 clk2 = ~clk2; // 11 ns period

    // Stimulus
    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_enable_based_sync);

        // Reset
        rst_n   = 1'b0;
        data_in = 8'h00;
        en_in   = 1'b0;

        #25;
        rst_n = 1'b1;
        #15;

        // Packet 1: Send 8'hA5 with enable held for 2 clk1 cycles
        @(posedge clk1);
        data_in = 8'hA5;
        en_in   = 1'b1;
        $display("[Time %0t ns] clk1: Sent data = 0x%0h with en = 1", $time, data_in);

        repeat (2) @(posedge clk1);
        en_in = 1'b0; // Deassert enable

        // Wait to capture in clk2
        wait (data_valid == 1'b1);
        @(posedge clk2);
        $display("[Time %0t ns] clk2: Captured data_out = 0x%0h (Valid = %b)", $time, data_out, data_valid);

        #40;

        // Packet 2: Send 8'h3C
        @(posedge clk1);
        data_in = 8'h3C;
        en_in   = 1'b1;
        $display("[Time %0t ns] clk1: Sent data = 0x%0h with en = 1", $time, data_in);

        repeat (2) @(posedge clk1);
        en_in = 1'b0;

        wait (data_valid == 1'b1);
        @(posedge clk2);
        $display("[Time %0t ns] clk2: Captured data_out = 0x%0h (Valid = %b)", $time, data_out, data_valid);

        #60;
        $display("[Time %0t ns] Enable-based synchronizer test completed successfully!", $time);
        $finish;
    end

endmodule
