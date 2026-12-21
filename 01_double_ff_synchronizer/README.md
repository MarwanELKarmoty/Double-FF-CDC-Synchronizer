# Circuit 1: Double Flip-Flop Synchronizer

## 1. Circuit Schematic & Overview

```
                      +------------------ Clock Domain Crossing Boundary ------------------+
                      |                                                                    |
  d_in       +-----+  |        +-------------- Double FF Synchronizer -------------+       |  d_out
---------->  |  D  |  |  q_a   | +---------+   sync_ff1   +---------+   sync_ff2   | +-----+ |------>
             |     |--+------->| |    D    |------------->|    D    |------------->| |  D  | |
clk_a ------>|>    |           | |         |              |         |              | |     | |
             +-----+           | |>        |              |>        |              | |>    | |
          Source FF            | +---------+              +---------+              | +-----+ |
          (Clock A)            |   Stage 1                  Stage 2                | Destination
                               +---------------------------------------------------+    FF
clk_b ------------------------>----------------------------------------------------+  (Clock B)
```

The **Double Flip-Flop Synchronizer** safely passes a 1-bit asynchronous signal from **Clock A** domain to **Clock B** domain:
- **Source Flip-Flop (`q_a`)**: Samples and cleans the input signal in Clock A domain.
- **Synchronizer Stage 1 (`sync_ff1`)**: Directly captures the asynchronous signal on the rising edge of `clk_b`. Because setup/hold times may be violated, this flip-flop may go **metastable**.
- **Synchronizer Stage 2 (`sync_ff2`)**: Samples the output of Stage 1 after one full `clk_b` period. This full clock period gives the metastable voltage sufficient time to settle to a valid logic `'0'` or `'1'`.
- **Destination Register (`d_out`)**: Clean output register providing the synchronized signal in `clk_b` domain.

---

## 2. In-File Verilog RTL Code & Line-by-Line Explanation

### A. Behavioral Implementation (`double_ff_sync.v`)

```verilog
// Line 1: Define module name and port list
module double_ff_sync (
    input  wire clk_a,     // Line 2: Source domain clock (Clock A)
    input  wire rst_n,     // Line 3: Active-low asynchronous reset input
    input  wire clk_b,     // Line 4: Destination domain clock (Clock B)
    input  wire d_in,      // Line 5: Asynchronous data input signal
    output reg  d_out      // Line 6: Synchronized data output registered in Clock B
);

    // Line 8: Internal register storing transmitter flip-flop output in Clock A
    reg q_a;

    // Line 10: 1st stage synchronizer register in Clock B (absorbs metastability)
    reg sync_ff1;

    // Line 12: 2nd stage synchronizer register in Clock B (settles metastability)
    reg sync_ff2;

    // Line 14: Sequential block for Clock A domain
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin       // Line 16: Check if reset is asserted active-low
            q_a <= 1'b0;        // Line 17: Reset transmitter register to 0
        end else begin          // Line 18: Normal clocked operation
            q_a <= d_in;        // Line 19: Latch data input d_in synchronously on clk_a edge
        end                     // Line 20: End of reset check
    end                         // Line 21: End of Clock A always block

    // Line 23: Sequential block for Clock B domain (synchronizer + output register)
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin       // Line 25: Check asynchronous reset
            sync_ff1 <= 1'b0;   // Line 26: Reset 1st synchronizer stage
            sync_ff2 <= 1'b0;   // Line 27: Reset 2nd synchronizer stage
            d_out    <= 1'b0;   // Line 28: Reset destination output register
        end else begin          // Line 29: Normal clocked operation on clk_b
            sync_ff1 <= q_a;       // Line 30: Sample asynchronous q_a into 1st stage
            sync_ff2 <= sync_ff1;   // Line 31: Transfer to 2nd stage (metastability resolved)
            d_out    <= sync_ff2;   // Line 32: Latch clean resolved value to output
        end                     // Line 33: End of reset check
    end                         // Line 34: End of Clock B always block

endmodule                       // Line 36: End of module definition
```

---

### B. Structural Implementation using 1-FF Primitive (`double_ff_sync_inst.v`)

Here, a single 1-bit D Flip-Flop (`d_ff`) is defined and instantiated 4 times matching each flip-flop box in the schematic:

```verilog
// Line 1: Define structural module
module double_ff_sync_inst (
    input  wire clk_a,     // Line 2: Source clock
    input  wire rst_n,     // Line 3: Active-low reset
    input  wire clk_b,     // Line 4: Destination clock
    input  wire d_in,      // Line 5: Data input
    output wire d_out      // Line 6: Synchronized output
);

    // Line 8: Internal wires connecting flip-flop instances
    wire qa_to_sync1;      // Line 9: Connects transmitter FF output to 1st sync FF input
    wire sync1_to_sync2;   // Line 10: Connects 1st sync FF output to 2nd sync FF input
    wire sync2_to_rx;      // Line 11: Connects 2nd sync FF output to destination FF input

    // Line 13: Instance 1 - Transmitter Flip-Flop in Clock A domain
    d_ff inst_qa (
        .clk   (clk_a),        // Line 15: Connected to Clock A
        .rst_n (rst_n),        // Line 16: Asynchronous reset
        .d     (d_in),         // Line 17: Input data
        .q     (qa_to_sync1)   // Line 18: Output crossing CDC boundary
    );

    // Line 20: Instance 2 - 1st Stage Synchronizer Flip-Flop in Clock B
    d_ff inst_sync1 (
        .clk   (clk_b),        // Line 22: Connected to Clock B
        .rst_n (rst_n),        // Line 23: Asynchronous reset
        .d     (qa_to_sync1),  // Line 24: Asynchronous input from Clock A
        .q     (sync1_to_sync2)// Line 25: Intermediate output (metastable stage)
    );

    // Line 27: Instance 3 - 2nd Stage Synchronizer Flip-Flop in Clock B
    d_ff inst_sync2 (
        .clk   (clk_b),        // Line 29: Connected to Clock B
        .rst_n (rst_n),        // Line 30: Asynchronous reset
        .d     (sync1_to_sync2),// Line 31: Captures output of stage 1
        .q     (sync2_to_rx)   // Line 32: Fully settled output
    );

    // Line 34: Instance 4 - Destination Output Flip-Flop in Clock B
    d_ff inst_rx (
        .clk   (clk_b),        // Line 36: Connected to Clock B
        .rst_n (rst_n),        // Line 37: Asynchronous reset
        .d     (sync2_to_rx),  // Line 38: Settled data
        .q     (d_out)         // Line 39: Final synchronized output
    );

endmodule                      // Line 41: End of structural module
```

---

## 3. Testbench Code & Line-by-Line Explanation (`tb_double_ff_sync.v`)

```verilog
// Line 1: Define simulation timescale (unit 1ns, precision 1ps)
`timescale 1ns / 1ps

// Line 3: Declare testbench module
module tb_double_ff_sync;

    // Line 5: Declare registers to drive DUT inputs
    reg  clk_a;    // Line 6: Clock A generator
    reg  clk_b;    // Line 7: Clock B generator
    reg  rst_n;    // Line 8: Active-low reset
    reg  d_in;     // Line 9: Stimulus input

    // Line 11: Declare wire to monitor DUT output
    wire d_out;    // Line 12: Synchronized output

    // Line 14: Instantiate Device Under Test (DUT)
    double_ff_sync uut (
        .clk_a (clk_a),   // Line 16: Connect clk_a
        .rst_n (rst_n),   // Line 17: Connect reset
        .clk_b (clk_b),   // Line 18: Connect clk_b
        .d_in  (d_in),    // Line 19: Connect input data
        .d_out (d_out)    // Line 20: Connect output data
    );

    // Line 22: Generate Clock A: 50 MHz (Period = 20ns -> Toggle every 10ns)
    initial clk_a = 0;
    always #10 clk_a = ~clk_a;

    // Line 25: Generate Clock B: ~77 MHz (Period = 13ns -> Toggle every 6.5ns)
    initial clk_b = 0;
    always #6.5 clk_b = ~clk_b;

    // Line 28: Test stimulus sequence
    initial begin
        // Line 30: Direct simulator to dump waveform VCD file
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_double_ff_sync);

        // Line 33: Initialize signals
        rst_n = 1'b0;
        d_in  = 1'b0;

        // Line 36: Hold reset active for 25ns, then release to logic 1
        #25;
        rst_n = 1'b1;
        #15;

        // Line 40: Stimulus 1 - Drive d_in to 1 on rising edge of clk_a
        @(posedge clk_a);
        d_in = 1'b1;
        $display("[Time %0t ns] Driven d_in = 1 on clk_a", $time);

        // Line 45: Wait 6 cycles of Clock B to observe multi-stage synchronization
        repeat (6) @(posedge clk_b);
        $display("[Time %0t ns] Output d_out = %b in clk_b", $time, d_out);

        // Line 48: Stimulus 2 - Drive d_in to 0 on clk_a
        @(posedge clk_a);
        d_in = 1'b0;
        $display("[Time %0t ns] Driven d_in = 0 on clk_a", $time);

        // Line 53: Wait 6 cycles of Clock B to verify falling transition
        repeat (6) @(posedge clk_b);
        $display("[Time %0t ns] Output d_out = %b in clk_b", $time, d_out);

        // Line 56: Finish simulation
        #40;
        $display("[Time %0t ns] Simulation finished successfully!", $time);
        $finish;
    end

endmodule
```

---

## 4. Simulation Waveform & Timing Analysis

![Double FF Synchronizer Simulation Waveform](waveform.png)

### Waveform Timing Analysis Breakdown:
1. **Reset Phase (`0 ns to 25 ns`)**: `rst_n` is low. All registers (`q_a`, `sync_ff1`, `sync_ff2`, `d_out`) are forced to `0`.
2. **Clock A Input Latch (`30 ns`)**: On the rising edge of `clk_a` at `30 ns`, `d_in = 1` is registered into `q_a = 1`.
3. **Stage 1 Capture (`32.5 ns`)**: The asynchronous rising edge of `clk_b` occurs at `32.5 ns`. Flip-flop `sync_ff1` captures `q_a` and rises to `1`.
4. **Stage 2 Settling (`45.5 ns`)**: On the next `clk_b` edge at `45.5 ns`, `sync_ff2` latches `1`. Any potential metastability that occurred in `sync_ff1` is now fully settled.
5. **Output Assertion (`58.5 ns`)**: On the subsequent `clk_b` edge at `58.5 ns`, destination register `d_out` goes to `1`.
6. **Total Latency**: From `q_a` assertion at `30 ns` to `d_out` assertion at `58.5 ns` is **28.5 ns** (approx. **2 to 3 `clk_b` clock cycles**).
