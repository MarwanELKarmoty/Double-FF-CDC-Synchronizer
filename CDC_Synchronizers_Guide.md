# Complete Clock Domain Crossing (CDC) Synchronizers Guide
## Verilog Implementations, Structural 1-FF Primitives, Testbenches, Waveforms & Line-by-Line Explanations

---

### Table of Contents
1. [Overview of Clock Domain Crossing (CDC) & Metastability](#1-overview-of-clock-domain-crossing-cdc--metastability)
2. [Circuit 1: Double Flip-Flop Synchronizer (1-Bit Level Synchronizer)](#2-circuit-1-double-flip-flop-synchronizer)
   - [Architectural Diagram & Operating Principle](#circuit-1-principle)
   - [Behavioral Verilog RTL Code & Line-by-Line Explanation](#circuit-1-behavioral)
   - [Structural Verilog RTL Code using 1-FF Primitives & Explanation](#circuit-1-structural)
   - [Testbench Code & Line-by-Line Explanation](#circuit-1-testbench)
   - [Simulation Waveform & Timing Analysis](#circuit-1-waveform)
3. [Circuit 2: Enable-Based Synchronizer (Multi-Bit Bus Synchronizer)](#3-circuit-2-enable-based-synchronizer)
   - [Architectural Diagram & Operating Principle](#circuit-2-principle)
   - [1-FF Primitive Modules (`d_ff` and `d_ff_en`) & Line-by-Line Explanation](#circuit-2-primitives)
   - [Structural Verilog RTL Code using 1-FF Instances & Explanation](#circuit-2-structural)
   - [Behavioral Verilog RTL Code & Line-by-Line Explanation](#circuit-2-behavioral)
   - [Testbench Code & Line-by-Line Explanation](#circuit-2-testbench)
   - [Simulation Waveform & Timing Analysis](#circuit-2-waveform)
4. [Circuit 3: Slow-to-Fast Pulse-to-Pulse Synchronizer](#4-circuit-3-slow-to-fast-pulse-to-pulse-synchronizer)
   - [Architectural Diagram & Operating Principle](#circuit-3-principle)
   - [Verilog RTL Code & Line-by-Line Explanation](#circuit-3-verilog)
   - [Testbench Code & Line-by-Line Explanation](#circuit-3-testbench)
   - [Simulation Waveform & Timing Analysis](#circuit-3-waveform)
5. [Circuit 4: Fast-to-Slow Pulse-to-Pulse Synchronizer (Handshake / Closed-Loop)](#5-circuit-4-fast-to-slow-pulse-to-pulse-synchronizer)
   - [Architectural Diagram & Operating Principle](#circuit-4-principle)
   - [Verilog RTL Code & Line-by-Line Explanation](#circuit-4-verilog)
   - [Testbench Code & Line-by-Line Explanation](#circuit-4-testbench)
   - [Simulation Waveform & Timing Analysis](#circuit-4-waveform)
6. [CDC Synchronizers Comparison Matrix](#6-cdc-synchronizers-comparison-matrix)
7. [Simulation Guide for ModelSim, Questa, Vivado, and Icarus Verilog](#7-simulation-guide)

---

## 1. Overview of Clock Domain Crossing (CDC) & Metastability

When a digital signal originating in one clock domain (`Clock A`) is sampled by a flip-flop in an asynchronous clock domain (`Clock B`), setup time ($t_{setup}$) or hold time ($t_{hold}$) specifications will inevitably be violated.

```
       Clock A Domain                Clock B Domain (Asynchronous)
   +-------------------+             +-----------------------------+
   |  Transmitter FF   |    Data     |      Receiver FF Stage      |
   |   (Clocked by     | ----------->|    Setup / Hold Violation   |
   |    Clock A)       |             |   --> METASTABILITY HAZARD  |
   +-------------------+             +-----------------------------+
```

### Key CDC Fundamentals:
1. **Metastability**: An unstable intermediate logic state between `'0'` and `'1'`. If a register enters a metastable state, its output voltage oscillates or hovers at an indeterminate level, which can propagate catastrophic errors through downstream logic.
2. **MTBF (Mean Time Between Failures)**: Cascading multiple flip-flops clocked by the receiving domain provides time for the metastable state to settle exponentially, raising MTBF from milliseconds to hundreds or thousands of years.
3. **Data Bus Skew**: Synchronizing multi-bit buses bit-by-bit using multiple 2-FF synchronizers causes data corruption because different bits have different physical routing delays. Multi-bit buses require **Enable-Based Synchronizers**, **Asynchronous FIFOs**, or **Gray code**.

---

## 2. Circuit 1: Double Flip-Flop Synchronizer

<a id="circuit-1-principle"></a>
### Architectural Diagram & Operating Principle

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

- **Source Register (`q_a`)**: Driven by `Clock A`. Captures incoming signal `d_in`.
- **Synchronizer Stage 1 (`sync_ff1`)**: Driven by `Clock B`. Samples `q_a`. May enter a metastable state on asynchronous transitions.
- **Synchronizer Stage 2 (`sync_ff2`)**: Driven by `Clock B`. Samples Stage 1 after one full `clk_b` period. Grants settling time so the output is a clean logic `'0'` or `'1'`.
- **Destination Register (`d_out`)**: Driven by `Clock B`. Final registered output.

---

<a id="circuit-1-behavioral"></a>
### Behavioral Verilog RTL Code & Line-by-Line Explanation

```verilog
// Line 1: Define module name and port list
module double_ff_sync (
    input  wire clk_a,     // Line 2: Source domain clock (Clock A)
    input  wire rst_n,     // Line 3: Active-low asynchronous reset
    input  wire clk_b,     // Line 4: Destination domain clock (Clock B)
    input  wire d_in,      // Line 5: Asynchronous data input
    output reg  d_out      // Line 6: Synchronized data output registered in Clock B
);

    reg q_a;               // Line 8: Register for transmitter in Clock A domain
    reg sync_ff1;          // Line 9: 1st synchronizer stage in Clock B (absorbs metastability)
    reg sync_ff2;          // Line 10: 2nd synchronizer stage in Clock B (settles metastability)

    // Line 12: Sequential block for Clock A domain
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin       // Line 14: Check active-low reset
            q_a <= 1'b0;        // Line 15: Clear transmitter register
        end else begin          // Line 16: Normal clocked operation
            q_a <= d_in;        // Line 17: Latch data input d_in synchronously on clk_a
        end
    end

    // Line 21: Sequential block for Clock B domain
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin       // Line 23: Check active-low reset
            sync_ff1 <= 1'b0;   // Line 24: Clear stage 1
            sync_ff2 <= 1'b0;   // Line 25: Clear stage 2
            d_out    <= 1'b0;   // Line 26: Clear destination register
        end else begin          // Line 27: Normal clocked operation on clk_b
            sync_ff1 <= q_a;       // Line 28: Sample asynchronous signal into stage 1
            sync_ff2 <= sync_ff1;   // Line 29: Transfer to stage 2 (metastability resolved)
            d_out    <= sync_ff2;   // Line 30: Registered clean output in Clock B
        end
    end

endmodule                       // Line 34: End of module
```

---

<a id="circuit-1-structural"></a>
### Structural Verilog RTL Code using 1-FF Primitives

```verilog
// Line 1: Define structural module
module double_ff_sync_inst (
    input  wire clk_a,     // Line 2: Source clock
    input  wire rst_n,     // Line 3: Active-low reset
    input  wire clk_b,     // Line 4: Destination clock
    input  wire d_in,      // Line 5: Data input
    output wire d_out      // Line 6: Synchronized output
);

    // Line 8: Internal connection wires
    wire qa_to_sync1;      // Line 9: Connects transmitter FF output to 1st sync FF input
    wire sync1_to_sync2;   // Line 10: Connects 1st sync FF output to 2nd sync FF input
    wire sync2_to_rx;      // Line 11: Connects 2nd sync FF output to destination FF input

    // Line 13: Instance 1 - Transmitter Flip-Flop in Clock A domain
    d_ff inst_qa    (.clk(clk_a), .rst_n(rst_n), .d(d_in),          .q(qa_to_sync1));

    // Line 16: Instance 2 - 1st Stage Synchronizer Flip-Flop in Clock B
    d_ff inst_sync1 (.clk(clk_b), .rst_n(rst_n), .d(qa_to_sync1),   .q(sync1_to_sync2));

    // Line 19: Instance 3 - 2nd Stage Synchronizer Flip-Flop in Clock B
    d_ff inst_sync2 (.clk(clk_b), .rst_n(rst_n), .d(sync1_to_sync2),.q(sync2_to_rx));

    // Line 22: Instance 4 - Destination Output Flip-Flop in Clock B
    d_ff inst_rx    (.clk(clk_b), .rst_n(rst_n), .d(sync2_to_rx),   .q(d_out));

endmodule
```

---

<a id="circuit-1-testbench"></a>
### Testbench Code & Line-by-Line Explanation

```verilog
`timescale 1ns / 1ps

module tb_double_ff_sync;
    reg  clk_a, clk_b, rst_n, d_in;
    wire d_out;

    // Instantiate Device Under Test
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

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_double_ff_sync);

        // Reset Sequence
        rst_n = 1'b0; d_in  = 1'b0;
        #25; rst_n = 1'b1; #15;

        // Drive d_in to 1 on clk_a
        @(posedge clk_a); d_in = 1'b1;
        repeat (6) @(posedge clk_b);

        // Drive d_in to 0 on clk_a
        @(posedge clk_a); d_in = 1'b0;
        repeat (6) @(posedge clk_b);

        #40; $finish;
    end
endmodule
```

---

<a id="circuit-1-waveform"></a>
### Simulation Waveform & Timing Analysis

![Double FF Synchronizer Simulation Waveform](01_double_ff_synchronizer/waveform.png)

- **Reset Phase (`0 to 25 ns`)**: All flip-flop states cleared to `0`.
- **Clock A Latches Input (`30 ns`)**: On `clk_a` rising edge at `30 ns`, `q_a` rises to `1`.
- **Clock B Stage 1 Samples (`32.5 ns`)**: `sync_ff1` goes high on `clk_b` edge at `32.5 ns`.
- **Clock B Stage 2 Resolves (`45.5 ns`)**: `sync_ff2` goes high on `clk_b` edge at `45.5 ns`.
- **Destination Register Updates (`58.5 ns`)**: `d_out` goes high on `clk_b` edge at `58.5 ns`.
- **Total Latency**: **28.5 ns** (approx. **2 to 3 `clk_b` cycles**).

---

## 3. Circuit 2: Enable-Based Synchronizer (Multi-Bit Bus Synchronizer)

<a id="circuit-2-principle"></a>
### Architectural Diagram & Operating Principle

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
If an 8-bit bus is passed through 8 independent 2-FF synchronizers, routing skew causes some bits to be recognized in cycle $N$ and others in cycle $N+1$, corrupting the received word.

### Operating Principle of Enable-Based Synchronizer:
1. Multi-bit data `data_in` is loaded into source register `F0` and held stable.
2. Transmitter asserts `en_in` which is latched into source flip-flop `FE0`.
3. The **single-bit enable** passes through a 2-FF synchronizer (`FE1`, `FE2`) in the receiver clock domain `clk2`.
4. When `FE2` asserts, it drives the clock enable pin `En` of destination register `F1`.
5. `F1` captures `F0` safely without metastability or bus skew.

---

<a id="circuit-2-primitives"></a>
### 1-FF Primitive Modules (`d_ff` and `d_ff_en`)

#### A. 1-Bit D Flip-Flop Primitive (`d_ff.v`)
```verilog
// Line 1: 1-Bit D Flip-Flop Primitive
module d_ff (
    input  wire clk,     // Line 2: Clock input
    input  wire rst_n,   // Line 3: Asynchronous active-low reset
    input  wire d,       // Line 4: Data input
    output reg  q        // Line 5: Data output
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            q <= 1'b0;   // Line 9: Clear state on reset
        end else begin
            q <= d;      // Line 11: Latch data input on rising clock edge
        end
    end

endmodule
```

#### B. Parameterized D Flip-Flop with Enable (`d_ff_en.v`)
```verilog
// Line 1: Parameterized Multi-Bit Register with Clock Enable
module d_ff_en #(
    parameter WIDTH = 8  // Line 3: Configurable bus width
)(
    input  wire             clk,    // Line 5: Clock input
    input  wire             rst_n,  // Line 6: Asynchronous active-low reset
    input  wire             en,     // Line 7: Clock enable pin (En)
    input  wire [WIDTH-1:0] d,      // Line 8: Multi-bit input bus
    output reg  [WIDTH-1:0] q       // Line 9: Multi-bit registered output
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            q <= {WIDTH{1'b0}};     // Line 13: Clear output on reset
        end else if (en) begin
            q <= d;                 // Line 15: Latch data only when enable is high
        end
    end

endmodule
```

---

<a id="circuit-2-structural"></a>
### Structural Verilog RTL Code using 1-FF Instances (`enable_based_sync_inst.v`)

```verilog
// Line 1: Structural module instantiating 1-FF primitives
module enable_based_sync_inst #(
    parameter DATA_WIDTH = 8
)(
    input  wire                  clk1,        // Line 5: Transmitter clock
    input  wire                  rst_n,       // Line 6: Active-low reset
    input  wire                  clk2,        // Line 7: Receiver clock
    input  wire [DATA_WIDTH-1:0] data_in,     // Line 8: Input data bus
    input  wire                  en_in,       // Line 9: Transmitter enable
    output wire [DATA_WIDTH-1:0] data_out,    // Line 10: Synchronized output bus
    output wire                  data_valid   // Line 11: Synchronized valid indicator
);

    // Line 13: Interconnecting wires between flip-flop blocks
    wire [DATA_WIDTH-1:0] f0_to_f1_bus;   // Line 14: Data bus from F0 to F1
    wire                  fe0_q;          // Line 15: Enable wire from FE0 to FE1
    wire                  fe1_q;          // Line 16: Intermediate wire from FE1 to FE2
    wire                  fe2_q;          // Line 17: Synchronized enable wire to F1.En

    // Line 19: Instance F0: Transmitter multi-bit data register in clk1 domain
    d_ff_en #(.WIDTH(DATA_WIDTH)) inst_F0 (
        .clk   (clk1),
        .rst_n (rst_n),
        .en    (1'b1),            // Always enabled to follow data_in
        .d     (data_in),
        .q     (f0_to_f1_bus)     // Stable data bus routed across CDC boundary
    );

    // Line 28: Instance FE0: 1-bit transmitter enable flip-flop in clk1 domain
    d_ff inst_FE0 (
        .clk   (clk1),
        .rst_n (rst_n),
        .d     (en_in),
        .q     (fe0_q)
    );

    // Line 36: Instance FE1: 1st stage synchronizer flip-flop in clk2 domain
    d_ff inst_FE1 (
        .clk   (clk2),
        .rst_n (rst_n),
        .d     (fe0_q),
        .q     (fe1_q)
    );

    // Line 44: Instance FE2: 2nd stage synchronizer flip-flop in clk2 domain
    d_ff inst_FE2 (
        .clk   (clk2),
        .rst_n (rst_n),
        .d     (fe1_q),
        .q     (fe2_q)
    );

    // Line 52: Instance F1: Destination multi-bit register with clock enable (En = FE2)
    d_ff_en #(.WIDTH(DATA_WIDTH)) inst_F1 (
        .clk   (clk2),
        .rst_n (rst_n),
        .en    (fe2_q),            // Loaded safely when FE2 == 1
        .d     (f0_to_f1_bus),     // Connects to stable bus from F0
        .q     (data_out)
    );

    // Line 61: Assign synchronized enable as data_valid flag
    assign data_valid = fe2_q;

endmodule
```

---

<a id="circuit-2-behavioral"></a>
### Behavioral Verilog RTL Code (`enable_based_sync.v`)

```verilog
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

    reg [DATA_WIDTH-1:0] F0;
    reg                  FE0;
    reg                  FE1;
    reg                  FE2;

    // clk1 domain: F0 and FE0
    always @(posedge clk1 or negedge rst_n) begin
        if (!rst_n) begin
            F0  <= {DATA_WIDTH{1'b0}};
            FE0 <= 1'b0;
        end else begin
            F0  <= data_in;
            FE0 <= en_in;
        end
    end

    // clk2 domain: 2-stage synchronizer for enable
    always @(posedge clk2 or negedge rst_n) begin
        if (!rst_n) begin
            FE1 <= 1'b0;
            FE2 <= 1'b0;
        end else begin
            FE1 <= FE0;
            FE2 <= FE1;
        end
    end

    // clk2 domain: F1 register loaded when FE2 is high
    always @(posedge clk2 or negedge rst_n) begin
        if (!rst_n) begin
            data_out <= {DATA_WIDTH{1'b0}};
        end else if (FE2) begin
            data_out <= F0;
        end
    end

    assign data_valid = FE2;

endmodule
```

---

<a id="circuit-2-testbench"></a>
### Testbench Code & Line-by-Line Explanation (`tb_enable_based_sync.v`)

```verilog
`timescale 1ns / 1ps

module tb_enable_based_sync;
    parameter DATA_WIDTH = 8;
    reg clk1, clk2, rst_n, en_in;
    reg [DATA_WIDTH-1:0] data_in;
    wire [DATA_WIDTH-1:0] data_out;
    wire data_valid;

    enable_based_sync #(.DATA_WIDTH(DATA_WIDTH)) uut (
        .clk1(clk1), .rst_n(rst_n), .clk2(clk2),
        .data_in(data_in), .en_in(en_in),
        .data_out(data_out), .data_valid(data_valid)
    );

    initial clk1 = 0; always #10 clk1 = ~clk1;  // 50 MHz (20ns)
    initial clk2 = 0; always #5.5 clk2 = ~clk2; // 90.9 MHz (11ns)

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_enable_based_sync);
        rst_n = 0; data_in = 8'h00; en_in = 0;
        #25; rst_n = 1; #15;

        // Packet 1: 8'hA5
        @(posedge clk1); data_in = 8'hA5; en_in = 1;
        repeat (2) @(posedge clk1); en_in = 0;
        wait (data_valid == 1); @(posedge clk2);

        // Packet 2: 8'h3C
        #40;
        @(posedge clk1); data_in = 8'h3C; en_in = 1;
        repeat (2) @(posedge clk1); en_in = 0;
        wait (data_valid == 1); @(posedge clk2);

        #60; $finish;
    end
endmodule
```

---

<a id="circuit-2-waveform"></a>
### Simulation Waveform & Timing Analysis

![Enable-Based Synchronizer Simulation Waveform](02_enable_based_synchronizer/waveform.png)

- **Transmitter Load (`30 ns`)**: On `clk1` rising edge at `30 ns`, `F0 = 8'hA5` and `FE0 = 1`.
- **Receiver Synchronizer Stage 1 (`38.5 ns`)**: On `clk2` rising edge at `38.5 ns`, `FE1` captures `FE0`.
- **Receiver Synchronizer Stage 2 (`49.5 ns`)**: On `clk2` rising edge at `49.5 ns`, `FE2` (`data_valid`) rises to `1`.
- **Destination Register Loads (`60.5 ns`)**: On the next `clk2` rising edge at `60.5 ns`, because `FE2 == 1`, register `F1` captures `data_out = 8'hA5`.
- **Skew-Free Transfer**: Notice that `F0` was held stable at `8'hA5` from `30 ns` through `60.5 ns`. When `F1` sampled it, the bus had been stable for **30.5 ns**, completely eliminating any race condition or data bus skew.

---

## 4. Circuit 3: Slow-to-Fast Pulse-to-Pulse Synchronizer

<a id="circuit-3-principle"></a>
### Architectural Diagram & Operating Principle

```
           Clock A Domain                      Clock B Domain (Fast)
  pulse_in  +---------+  q_a   +------------- Double FF Synchronizer -------------+
---------->|    D    |------->| +---------+   sync_b1    +---------+   sync_b2    |---+
           | Clock A |        | |    D    |------------->|    D    |------------>|   |
clk_a ---->|>        |        | | Clock B |              | Clock B |             |   |   +------+  pulse_out
           +---------+        | |>        |              |>        |             |   +-->|      |--------->
                              | +---------+              +---------+             |   |   | AND  |
clk_b ----------------------->+--------------------------------------------------+   |   | Gate |
                                                         |                           | +-o|      |
                                                         |   +---------+  sync_b3    | | +------+
                                                         +-->|    D    |-------------+-+
                                                             | Clock B |
                                                             |>        |
                                                             +---------+
```

### Operating Principle:
- **Clock A is Slow** ($T_{clkA} = 50\text{ ns}$), and **Clock B is Fast** ($T_{clkB} = 10\text{ ns}$).
- An incoming pulse of 1 `clk_a` cycle duration stays high for 50 ns (equal to **5 fast clock cycles**).
- To convert this wide pulse into an exact **single-cycle pulse in Clock B**:
  1. `sync_b1` and `sync_b2` form a 2-FF synchronizer resolving metastability.
  2. A 3rd flip-flop `sync_b3` delays the synchronized level by 1 fast clock cycle.
  3. The 2-input AND gate with an inverted delayed input computes `pulse_out = sync_b2 & ~sync_b3`.
  4. This detects the rising edge and asserts `pulse_out` for **exactly 1 fast cycle**.

---

<a id="circuit-3-verilog"></a>
### Verilog RTL Code & Line-by-Line Explanation (`slow_to_fast_pulse_sync.v`)

```verilog
// Line 1: Module definition
module slow_to_fast_pulse_sync (
    input  wire clk_a,      // Line 2: Slow clock domain (Clock A)
    input  wire rst_n,      // Line 3: Active-low reset
    input  wire clk_b,      // Line 4: Fast clock domain (Clock B)
    input  wire pulse_in,   // Line 5: Input pulse from Clock A
    output wire pulse_out   // Line 6: Synchronized 1-cycle pulse in Clock B
);

    reg q_a;                // Line 8: Clock A register
    reg sync_b1;            // Line 9: 1st stage synchronizer in Clock B
    reg sync_b2;            // Line 10: 2nd stage synchronizer in Clock B
    reg sync_b3;            // Line 11: 3rd delay register in Clock B

    // Line 13: Clock A input register process
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            q_a <= 1'b0;        // Line 16: Clear register on reset
        end else begin
            q_a <= pulse_in;    // Line 18: Latch incoming pulse
        end
    end

    // Line 22: Clock B synchronizer and delay process
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin
            sync_b1 <= 1'b0;    // Line 25: Clear stage 1
            sync_b2 <= 1'b0;    // Line 26: Clear stage 2
            sync_b3 <= 1'b0;    // Line 27: Clear delay stage
        end else begin
            sync_b1 <= q_a;      // Line 29: Stage 1 samples q_a
            sync_b2 <= sync_b1;  // Line 30: Stage 2 resolves metastability
            sync_b3 <= sync_b2;  // Line 31: Stage 3 generates 1-cycle delay
        end
    end

    // Line 35: Rising edge detector logic
    assign pulse_out = sync_b2 & (~sync_b3);

endmodule
```

---

<a id="circuit-3-testbench"></a>
### Testbench Code & Line-by-Line Explanation (`tb_slow_to_fast_pulse_sync.v`)

```verilog
`timescale 1ns / 1ps

module tb_slow_to_fast_pulse_sync;
    reg clk_a, clk_b, rst_n, pulse_in;
    wire pulse_out;

    slow_to_fast_pulse_sync uut (
        .clk_a(clk_a), .rst_n(rst_n), .clk_b(clk_b),
        .pulse_in(pulse_in), .pulse_out(pulse_out)
    );

    initial clk_a = 0; always #25 clk_a = ~clk_a; // 20 MHz (50ns period)
    initial clk_b = 0; always #5 clk_b = ~clk_b;   // 100 MHz (10ns period)

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_slow_to_fast_pulse_sync);
        rst_n = 0; pulse_in = 0;
        #40; rst_n = 1; #30;

        @(posedge clk_a); pulse_in = 1;
        @(posedge clk_a); pulse_in = 0;

        wait (pulse_out == 1);
        #100; $finish;
    end
endmodule
```

---

<a id="circuit-3-waveform"></a>
### Simulation Waveform & Timing Analysis

![Slow to Fast Pulse Synchronizer Simulation Waveform](03_slow_to_fast_pulse_synchronizer/waveform.png)

- **Slow Pulse Generated (`75 to 125 ns`)**: `pulse_in` is high for 50 ns (from 75 ns to 125 ns).
- **Fast Domain Samples (`85 ns`)**: `sync_b1` rises on `clk_b` edge at `85 ns`.
- **Fast Domain Resolves (`95 ns`)**: `sync_b2` rises at `95 ns`. At this timestamp, `sync_b3` is still `0`.
- **Pulse Fires (`95 to 105 ns`)**: `pulse_out = sync_b2 & ~sync_b3 = 1 & ~0 = 1`.
- **Pulse Deasserts (`105 ns`)**: On next `clk_b` edge at `105 ns`, `sync_b3` rises to `1`, causing `pulse_out` to return to `0`.
- **Result**: Exactly **one 10 ns clock pulse** generated in the fast domain.

---

## 5. Circuit 4: Fast-to-Slow Pulse-to-Pulse Synchronizer (Handshake / Closed-Loop)

<a id="circuit-4-principle"></a>
### Architectural Diagram & Operating Principle

```
                  +--------------------------+
                  |                          |
             0----+                          |
      +----+ |    |                          |
Ack ->|S0  | |    v                          v
      |Left| |  +----+  0                  +----+
 0--->|Mux |-+->|    |----+                |    | Req
      +----+    |S0  |    |     q_a        |    |----+
                |Rght|    +---->|D   Q|--->|    |    |
 1------------->|Mux |          |clk_a|    +----+    |
                +----+          +-----+              |
                   ^                                 |
                 Pulse                               |
                                                     |
  +--------------------------------------------------+
  |
  v   Double FF Synchronizer (clk_b)
+----+     +----+     +----+     +----+
| D  |---->| D  |--+->| D  |--+->|    \  pulse_out
|    |     |    |  |  |    |  |  | AND )-------->
+----+     +----+  |  +----+  |  |    /
                   |          +-o|   /
                   |             +----+
                   |                ^
                   +----------------+
                                    | Ack
                                    v
                              Double FF Synchronizer (clk_a)
                            +----+     +----+
                            | D  |---->| D  |-----> S0 of Left Mux (Ack to clk_a)
                            |    |     |    |
                            +----+     +----+
```

### The Problem of Fast-to-Slow Pulse Crossing:
When sending a pulse from a 100 MHz clock domain ($T = 10\text{ ns}$) to a 22.2 MHz clock domain ($T = 45\text{ ns}$), the fast 10 ns pulse can easily occur and end in between two active edges of the slow clock, causing the receiver to completely miss the event (**pulse dropping**).

### Closed-Loop Handshake Architecture:
1. **Pulse Stretcher (Clock A)**:
   - When a fast pulse arrives, the **Right MUX** selects `'1'` to assert flip-flop `req_q`.
   - On following cycles, the Right MUX selects the output of the **Left MUX**, which feeds `req_q` back into itself.
   - This keeps `req_q = 1` indefinitely (pulse stretching).
2. **Forward CDC (Clock A $\to$ Clock B)**:
   - A 2-FF synchronizer (`req_sync_b1`, `req_sync_b2`) in Clock B samples the stretched request.
3. **Edge Detector & Ack Generator (Clock B)**:
   - Delay flip-flop `req_sync_b3` provides 1-cycle delay.
   - The AND gate generates an exact **1-cycle pulse in Slow Clock B**: `pulse_out = req_sync_b2 & ~req_sync_b3`.
   - The output of `req_sync_b3` is taken as `Ack` (`ack_b`).
4. **Feedback CDC (Clock B $\to$ Clock A)**:
   - `ack_b` is synchronized back into Clock A via a 2-FF synchronizer (`ack_sync_a1`, `ack_sync_a2`).
   - When `ack_sync_a2` asserts, it drives the select line of the Left MUX to route `'0'`, which **automatically clears `req_q` back to 0**.

---

<a id="circuit-4-verilog"></a>
### Verilog RTL Code & Line-by-Line Explanation (`fast_to_slow_pulse_sync.v`)

```verilog
// Line 1: Module definition and ports
module fast_to_slow_pulse_sync (
    input  wire clk_a,      // Line 2: Fast source clock (Clock A)
    input  wire rst_n,      // Line 3: Active-low reset
    input  wire clk_b,      // Line 4: Slow destination clock (Clock B)
    input  wire pulse_in,   // Line 5: Narrow fast input pulse
    output wire pulse_out   // Line 6: Synchronized 1-cycle pulse in slow clock
);

    wire mux_left_out;      // Line 8: Output of feedback/clear Left MUX
    wire mux_right_out;     // Line 9: Output of set/pass Right MUX
    reg  req_q;             // Line 10: Request flip-flop (pulse stretcher) in Clock A
    reg  ack_sync_a1;       // Line 11: 1st stage synchronizer for Ack in Clock A
    reg  ack_sync_a2;       // Line 12: 2nd stage synchronizer for Ack in Clock A

    reg  req_sync_b1;       // Line 14: 1st stage synchronizer for Req in Clock B
    reg  req_sync_b2;       // Line 15: 2nd stage synchronizer for Req in Clock B
    reg  req_sync_b3;       // Line 16: 3rd delay stage in Clock B (generates Ack)
    wire ack_b;             // Line 17: Acknowledge wire from Clock B to Clock A

    // Line 19: Left MUX: Clears request when Ack is received, else recirculates req_q
    assign mux_left_out = (ack_sync_a2) ? 1'b0 : req_q;

    // Line 22: Right MUX: Sets request on incoming pulse, else passes Left MUX output
    assign mux_right_out = (pulse_in) ? 1'b1 : mux_left_out;

    // Line 25: Clock A Request Flip-Flop
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            req_q <= 1'b0;          // Line 28: Clear request on reset
        end else begin
            req_q <= mux_right_out; // Line 30: Update request register
        end
    end

    // Line 34: Clock B Domain Forward Synchronizer + Delay Register
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin
            req_sync_b1 <= 1'b0;    // Line 37: Clear stage 1
            req_sync_b2 <= 1'b0;    // Line 38: Clear stage 2
            req_sync_b3 <= 1'b0;    // Line 39: Clear stage 3
        end else begin
            req_sync_b1 <= req_q;        // Line 41: Stage 1 captures stretched request
            req_sync_b2 <= req_sync_b1;  // Line 42: Stage 2 settles metastability
            req_sync_b3 <= req_sync_b2;  // Line 43: Stage 3 generates delay
        end
    end

    // Line 47: Edge detector generating 1-cycle pulse in Slow Clock B
    assign pulse_out = req_sync_b2 & (~req_sync_b3);

    // Line 50: Assign 3rd stage flip-flop as Acknowledge signal
    assign ack_b = req_sync_b3;

    // Line 53: Clock A Domain Feedback Synchronizer for Acknowledge
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin
            ack_sync_a1 <= 1'b0;    // Line 56: Clear ack stage 1
            ack_sync_a2 <= 1'b0;    // Line 57: Clear ack stage 2
        end else begin
            ack_sync_a1 <= ack_b;        // Line 59: Stage 1 samples ack from Clock B
            ack_sync_a2 <= ack_sync_a1;  // Line 60: Stage 2 resolves ack metastability
        end
    end

endmodule
```

---

<a id="circuit-4-testbench"></a>
### Testbench Code & Line-by-Line Explanation (`tb_fast_to_slow_pulse_sync.v`)

```verilog
`timescale 1ns / 1ps

module tb_fast_to_slow_pulse_sync;
    reg clk_a, clk_b, rst_n, pulse_in;
    wire pulse_out;

    fast_to_slow_pulse_sync uut (
        .clk_a(clk_a), .rst_n(rst_n), .clk_b(clk_b),
        .pulse_in(pulse_in), .pulse_out(pulse_out)
    );

    initial clk_a = 0; always #5 clk_a = ~clk_a;       // Fast: 100 MHz (10ns)
    initial clk_b = 0; always #22.5 clk_b = ~clk_b;   // Slow: 22.2 MHz (45ns)

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_fast_to_slow_pulse_sync);
        rst_n = 0; pulse_in = 0;
        #40; rst_n = 1; #25;

        // Drive a single fast 10ns pulse
        @(posedge clk_a); pulse_in = 1;
        @(posedge clk_a); pulse_in = 0;

        wait (pulse_out == 1);
        wait (uut.req_q == 0); // Verify automatic clearing via Ack

        #150; $finish;
    end
endmodule
```

---

<a id="circuit-4-waveform"></a>
### Simulation Waveform & Timing Analysis

![Fast to Slow Pulse Synchronizer Simulation Waveform](04_fast_to_slow_pulse_synchronizer/waveform.png)

- **Fast 10ns Pulse Triggered (`65 to 75 ns`)**: Narrow pulse `pulse_in` asserts.
- **Pulse Stretching (`75 ns`)**: On `clk_a` edge at `75 ns`, `req_q` latches to `1` and remains high via the Left MUX loop.
- **Slow Domain Sampling (`112.5 ns & 157.5 ns`)**: `req_sync_b1` goes high at `112.5 ns`, and `req_sync_b2` goes high at `157.5 ns`.
- **Slow Pulse Firing (`157.5 to 202.5 ns`)**: `pulse_out` asserts high for **exactly 1 full slow clock cycle (45 ns)**!
- **Acknowledge Generated (`202.5 ns`)**: At `202.5 ns`, `req_sync_b3` (`ack_b`) rises.
- **Feedback & Auto-Clear (`235 ns`)**: `ack_b` crosses back to `clk_a` via `ack_sync_a1` and `ack_sync_a2` at `225 ns`. At `235 ns`, `req_q` is cleared to `0`. Handshake complete!

---

## 6. CDC Synchronizers Comparison Matrix

| CDC Synchronizer | Type | Data Width | Direction | Handshake Feedback? | Latency |
|---|---|---|---|---|---|
| **Double FF Synchronizer** | Level / Quasi-static | 1-bit | Any | No (Open-loop) | 2–3 dest cycles |
| **Enable-Based Synchronizer** | Multi-bit Bus | Multi-bit ($N \ge 2$) | Any | No (Enable held) | 2–3 dest cycles |
| **Slow-to-Fast Pulse Synchronizer** | Pulse | 1-bit | Slow $\to$ Fast | No (Open-loop) | 2–3 fast cycles |
| **Fast-to-Slow Pulse Synchronizer** | Pulse | 1-bit | Fast $\to$ Slow | **Yes (Closed-loop Ack)** | Handshake roundtrip |

---

## 7. Simulation Guide

### Icarus Verilog & GTKWave:
```bash
# Compile and run
iverilog -o sim.vvp enable_based_sync.v tb_enable_based_sync.v
vvp sim.vvp
gtkwave waveform.vcd
```

### ModelSim / QuestaSim:
```tcl
vlib work
vlog double_ff_sync.v tb_double_ff_sync.v
vsim tb_double_ff_sync
add wave -r /*
run -all
```
