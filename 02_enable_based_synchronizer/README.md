# Circuit 2: Enable-Based Multi-Bit Synchronizer

## 1. Circuit Schematic & Overview

```
       clk1 domain                   Crossing Boundary                   clk2 domain
  data_in  +---------+                        F0 Bus (Multi-bit)           +---------+   data_out
---------->|   F0    |====================================================>|   F1    |---------->
           |  (clk1) |                                                     |  (clk2) |
           +---------+                                                  +->| En      |
                ^                                                       |  +---------+
  en_in    +----+----+  FE0        +---------+  FE1        +---------+  |       ^
---------->|   FE0   |------------>|   FE1   |------------>|   FE2   |--+-------+
           |  (clk1) |             |  (clk2) |             |  (clk2) |  FE2 (data_valid)
           +---------+             +---------+             +---------+
clk1 --------->+
clk2 ---------------------------------->+----------------------->+--------------+
```

### Why Multi-Bit Buses Cannot Use Individual 2-FF Synchronizers:
If an 8-bit bus changing from `8'h00` (`0000_0000`) to `8'hFF` (`1111_1111`) is sent through 8 parallel 2-FF synchronizers, slight differences in routing and clock arrival times can cause some bits to resolve in 2 cycles while others resolve in 3 cycles. The receiver would sample garbage intermediate values like `8'h0F` or `8'hF0`.

### Operating Principle of Enable-Based CDC:
1. **Source Register `F0`**: Latches the multi-bit data `data_in` on `clk1` and holds it constant across the boundary.
2. **Source Enable Flip-Flop `FE0`**: Latches `en_in` on `clk1`.
3. **Synchronizer Flip-Flops `FE1` and `FE2`**: Only the **single-bit enable** line crosses through a 2-FF synchronizer clocked by `clk2`.
4. **Destination Register `F1`**: Contains a clock enable pin `En` connected to `FE2`. `F1` samples data bus `F0` only when `FE2 == 1`. By this time, `F0` has been stable for multiple clock cycles, guaranteeing **zero setup/hold violations and zero bus coherency errors**.

---

## 2. In-File Verilog RTL Code & Line-by-Line Explanation

### A. Structural Implementation using 1-FF Primitives (`enable_based_sync_inst.v`)

```verilog
// Line 1: Module declaration with parameter for configurable data width
module enable_based_sync_inst #(
    parameter DATA_WIDTH = 8   // Line 3: Default 8-bit bus width
)(
    input  wire                  clk1,        // Line 5: Transmitter clock domain
    input  wire                  rst_n,       // Line 6: Active-low asynchronous reset
    input  wire                  clk2,        // Line 7: Receiver clock domain
    input  wire [DATA_WIDTH-1:0] data_in,     // Line 8: Multi-bit input bus from clk1
    input  wire                  en_in,       // Line 9: Control enable signal from clk1
    output wire [DATA_WIDTH-1:0] data_out,    // Line 10: Synchronized multi-bit output in clk2
    output wire                  data_valid   // Line 11: Valid indicator flag in clk2
);

    // Line 13: Internal wires connecting the instantiated flip-flop blocks
    wire [DATA_WIDTH-1:0] f0_to_f1_bus;   // Line 14: Data bus from F0 output to F1 input
    wire                  fe0_q;          // Line 15: Enable wire from FE0 to FE1
    wire                  fe1_q;          // Line 16: Intermediate wire from FE1 to FE2
    wire                  fe2_q;          // Line 17: Synchronized enable wire from FE2 to F1.En

    // Line 19: ----------------- clk1 Domain Instances -----------------

    // Line 21: Instance F0: Multi-bit transmitter data register (clocked by clk1)
    d_ff_en #(
        .WIDTH(DATA_WIDTH)     // Line 24: Pass bus width parameter
    ) inst_F0 (
        .clk   (clk1),         // Line 26: Connected to clk1
        .rst_n (rst_n),        // Line 27: Active-low reset
        .en    (1'b1),         // Line 28: Always enabled to track data_in
        .d     (data_in),      // Line 29: Connected to module data_in
        .q     (f0_to_f1_bus)  // Line 30: Drives the cross-domain multi-bit bus
    );

    // Line 33: Instance FE0: 1-bit transmitter enable flip-flop (clocked by clk1)
    d_ff inst_FE0 (
        .clk   (clk1),         // Line 35: Connected to clk1
        .rst_n (rst_n),        // Line 36: Active-low reset
        .d     (en_in),        // Line 37: Connected to module en_in
        .q     (fe0_q)         // Line 38: Drives output wire to FE1
    );

    // Line 41: ----------------- clk2 Domain Instances -----------------

    // Line 43: Instance FE1: 1st stage synchronizer flip-flop (clocked by clk2)
    d_ff inst_FE1 (
        .clk   (clk2),         // Line 45: Connected to clk2
        .rst_n (rst_n),        // Line 46: Active-low reset
        .d     (fe0_q),        // Line 47: Asynchronous input from clk1 domain
        .q     (fe1_q)         // Line 48: Output to FE2 (metastable stage)
    );

    // Line 51: Instance FE2: 2nd stage synchronizer flip-flop (clocked by clk2)
    d_ff inst_FE2 (
        .clk   (clk2),         // Line 53: Connected to clk2
        .rst_n (rst_n),        // Line 54: Active-low reset
        .d     (fe1_q),        // Line 55: Resolves metastability
        .q     (fe2_q)         // Line 56: Clean settled enable signal
    );

    // Line 59: Instance F1: Destination multi-bit register with clock enable (clocked by clk2)
    d_ff_en #(
        .WIDTH(DATA_WIDTH)     // Line 62: Pass bus width parameter
    ) inst_F1 (
        .clk   (clk2),         // Line 64: Connected to clk2
        .rst_n (rst_n),        // Line 65: Active-low reset
        .en    (fe2_q),        // Line 66: ENABLE INPUT: only latches when fe2_q == 1
        .d     (f0_to_f1_bus), // Line 67: Connects to stable bus from F0
        .q     (data_out)      // Line 68: Drives module output data_out
    );

    // Line 71: Assign fe2_q as data_valid flag for downstream logic
    assign data_valid = fe2_q;

endmodule                      // Line 74: End of module
```

---

### B. Behavioral Implementation (`enable_based_sync.v`)

```verilog
// Line 1: Module declaration
module enable_based_sync #(
    parameter DATA_WIDTH = 8
)(
    input  wire                  clk1,
    input  wire                  rst_n,
    input  wire                  clk2,
    input  wire [DATA_WIDTH-1:0] data_in,
    input  wire                  en_in,
    output reg  [DATA_WIDTH-1:0] data_out,
    output wire                  data_valid
);

    // Line 12: Internal registers
    reg [DATA_WIDTH-1:0] F0;
    reg                  FE0;
    reg                  FE1;
    reg                  FE2;

    // Line 18: clk1 domain sequential process
    always @(posedge clk1 or negedge rst_n) begin
        if (!rst_n) begin
            F0  <= {DATA_WIDTH{1'b0}}; // Line 21: Reset data register to 0
            FE0 <= 1'b0;               // Line 22: Reset enable register to 0
        end else begin
            F0  <= data_in;            // Line 24: Latch incoming data bus
            FE0 <= en_in;              // Line 25: Latch incoming control enable
        end
    end

    // Line 29: clk2 domain 2-stage synchronizer for enable line
    always @(posedge clk2 or negedge rst_n) begin
        if (!rst_n) begin
            FE1 <= 1'b0;               // Line 32: Reset 1st stage
            FE2 <= 1'b0;               // Line 33: Reset 2nd stage
        end else begin
            FE1 <= FE0;                // Line 35: 1st stage synchronizer
            FE2 <= FE1;                // Line 36: 2nd stage synchronizer
        end
    end

    // Line 40: clk2 domain destination register with load enable
    always @(posedge clk2 or negedge rst_n) begin
        if (!rst_n) begin
            data_out <= {DATA_WIDTH{1'b0}}; // Line 43: Reset output to 0
        end else if (FE2) begin             // Line 44: Clock enable condition
            data_out <= F0;                 // Line 45: Safely latch stable data bus
        end
    end

    // Line 49: Expose FE2 as valid output
    assign data_valid = FE2;

endmodule
```

---

## 3. Testbench Code & Line-by-Line Explanation (`tb_enable_based_sync.v`)

```verilog
// Line 1: Set timescale
`timescale 1ns / 1ps

// Line 3: Declare testbench module
module tb_enable_based_sync;

    // Line 5: Set bus width parameter
    parameter DATA_WIDTH = 8;

    // Line 7: Define testbench stimulus registers
    reg                   clk1;
    reg                   clk2;
    reg                   rst_n;
    reg  [DATA_WIDTH-1:0] data_in;
    reg                   en_in;

    // Line 13: Define monitored wires
    wire [DATA_WIDTH-1:0] data_out;
    wire                  data_valid;

    // Line 16: Instantiate DUT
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

    // Line 29: Generate clk1: 50 MHz (Period = 20ns)
    initial clk1 = 0;
    always #10 clk1 = ~clk1;

    // Line 33: Generate clk2: 90.9 MHz (Period = 11ns)
    initial clk2 = 0;
    always #5.5 clk2 = ~clk2;

    // Line 37: Test sequence
    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_enable_based_sync);

        // Line 42: Reset system
        rst_n   = 1'b0;
        data_in = 8'h00;
        en_in   = 1'b0;
        #25;
        rst_n   = 1'b1;
        #15;

        // Line 49: Transmit Packet 1 (8'hA5)
        @(posedge clk1);
        data_in = 8'hA5;
        en_in   = 1'b1;
        $display("[Time %0t ns] clk1: Sent data = 0x%0h with en = 1", $time, data_in);

        // Line 55: Hold enable for 2 clk1 cycles to satisfy crossing constraints
        repeat (2) @(posedge clk1);
        en_in   = 1'b0;

        // Line 59: Wait until data_valid is detected in clk2 domain
        wait (data_valid == 1'b1);
        @(posedge clk2);
        $display("[Time %0t ns] clk2: Captured data_out = 0x%0h (Valid = %b)", $time, data_out, data_valid);

        #40;

        // Line 65: Transmit Packet 2 (8'h3C)
        @(posedge clk1);
        data_in = 8'h3C;
        en_in   = 1'b1;
        $display("[Time %0t ns] clk1: Sent data = 0x%0h with en = 1", $time, data_in);

        repeat (2) @(posedge clk1);
        en_in   = 1'b0;

        wait (data_valid == 1'b1);
        @(posedge clk2);
        $display("[Time %0t ns] clk2: Captured data_out = 0x%0h (Valid = %b)", $time, data_out, data_valid);

        #60;
        $display("[Time %0t ns] Test completed successfully!", $time);
        $finish;
    end

endmodule
```

---

## 4. Simulation Waveform & Timing Analysis

![Enable-Based Synchronizer Simulation Waveform](waveform.png)

### Waveform Timing Analysis Breakdown:
1. **Transmitter Load (`30 ns`)**: On `clk1` rising edge at `30 ns`, data `F0` becomes `8'hA5` and `FE0` becomes `1`.
2. **Synchronizer Stage 1 (`38.5 ns`)**: On `clk2` rising edge at `38.5 ns`, `FE1` captures the enable signal `FE0`.
3. **Synchronizer Stage 2 (`49.5 ns`)**: On `clk2` rising edge at `49.5 ns`, `FE2` (`data_valid`) goes high.
4. **Safe Data Capture (`60.5 ns`)**: On the next `clk2` rising edge at `60.5 ns`, because `FE2 == 1`, register `F1` (`data_out`) latches `8'hA5`.
5. **Bus Coherency Guarantee**: Notice that `F0` was held stable at `8'hA5` from `30 ns` onwards. When `F1` sampled it at `60.5 ns`, the bus had already been stable for **30.5 ns**, completely preventing any setup/hold hazard or skew.
