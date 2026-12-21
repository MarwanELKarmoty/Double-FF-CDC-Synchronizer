# Circuit 3: Slow-to-Fast Pulse-to-Pulse Synchronizer

## 1. Circuit Schematic & Overview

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
- A 1-cycle pulse in Clock A lasts 50 ns, which spans **5 full clock cycles** in Clock B!
- If passed directly through a 2-FF synchronizer, the output in Clock B would stay high for 5 cycles instead of a single clock pulse.
- To produce an exact **1-cycle pulse in Clock B**, the circuit adds:
  1. A 3rd flip-flop (`sync_b3`) that delays the synchronized signal by 1 fast cycle.
  2. A 2-input AND gate where one input is `sync_b2` and the second input is inverted `~sync_b3`.
  3. This logic detects the **rising edge** ($0 \to 1$) of the synchronized signal and outputs logic `'1'` for exactly one `clk_b` clock cycle.

---

## 2. In-File Verilog RTL Code & Line-by-Line Explanation (`slow_to_fast_pulse_sync.v`)

```verilog
// Line 1: Declare module and port list
module slow_to_fast_pulse_sync (
    input  wire clk_a,      // Line 2: Source domain clock (Slow Clock A)
    input  wire rst_n,      // Line 3: Active-low asynchronous reset
    input  wire clk_b,      // Line 4: Destination domain clock (Fast Clock B)
    input  wire pulse_in,   // Line 5: Input pulse in Clock A domain
    output wire pulse_out   // Line 6: Synchronized 1-cycle pulse in Clock B domain
);

    // Line 8: Register in Clock A domain (holds incoming pulse)
    reg q_a;

    // Line 10: Registers in Clock B domain
    reg sync_b1;            // Line 11: 1st stage synchronizer flip-flop
    reg sync_b2;            // Line 12: 2nd stage synchronizer flip-flop (metastability resolved)
    reg sync_b3;            // Line 13: 3rd delay flip-flop for edge detection

    // Line 15: Clock A domain register process
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin       // Line 17: Asynchronous reset
            q_a <= 1'b0;        // Line 18: Reset q_a to 0
        end else begin          // Line 19: Clocked behavior
            q_a <= pulse_in;    // Line 20: Latch incoming pulse
        end
    end

    // Line 24: Clock B domain synchronizer and delay process
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin       // Line 26: Asynchronous reset
            sync_b1 <= 1'b0;    // Line 27: Reset stage 1
            sync_b2 <= 1'b0;    // Line 28: Reset stage 2
            sync_b3 <= 1'b0;    // Line 29: Reset stage 3
        end else begin          // Line 30: Clocked behavior on fast clk_b
            sync_b1 <= q_a;      // Line 31: Stage 1 samples q_a across CDC boundary
            sync_b2 <= sync_b1;  // Line 32: Stage 2 resolves metastability
            sync_b3 <= sync_b2;  // Line 33: Stage 3 generates 1-cycle delayed version
        end
    end

    // Line 37: Edge detection logic (AND gate with inverted delayed signal)
    // Produces a 1-cycle pulse only when sync_b2 is 1 AND sync_b3 is 0
    assign pulse_out = sync_b2 & (~sync_b3);

endmodule                       // Line 41: End of module
```

---

## 3. Testbench Code & Line-by-Line Explanation (`tb_slow_to_fast_pulse_sync.v`)

```verilog
// Line 1: Define timescale
`timescale 1ns / 1ps

// Line 3: Declare testbench module
module tb_slow_to_fast_pulse_sync;

    // Line 5: Declare registers to drive inputs
    reg  clk_a;     // Line 6: Slow clock
    reg  clk_b;     // Line 7: Fast clock
    reg  rst_n;     // Line 8: Reset
    reg  pulse_in;  // Line 9: Input pulse

    // Line 11: Declare wire to monitor output
    wire pulse_out; // Line 12: Output pulse

    // Line 14: Instantiate Device Under Test (DUT)
    slow_to_fast_pulse_sync uut (
        .clk_a     (clk_a),
        .rst_n     (rst_n),
        .clk_b     (clk_b),
        .pulse_in  (pulse_in),
        .pulse_out (pulse_out)
    );

    // Line 23: Generate Slow Clock A: 20 MHz (Period = 50ns, toggle every 25ns)
    initial clk_a = 0;
    always #25 clk_a = ~clk_a;

    // Line 27: Generate Fast Clock B: 100 MHz (Period = 10ns, toggle every 5ns)
    initial clk_b = 0;
    always #5 clk_b = ~clk_b;

    // Line 31: Stimulus sequence
    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_slow_to_fast_pulse_sync);

        // Line 36: Apply reset
        rst_n    = 1'b0;
        pulse_in = 1'b0;
        #40;
        rst_n    = 1'b1;
        #30;

        // Line 43: Inject a single 1-cycle pulse in Slow Clock A domain
        @(posedge clk_a);
        pulse_in = 1'b1;
        $display("[Time %0t ns] Injected pulse_in = 1 in Slow Clock A", $time);

        @(posedge clk_a);
        pulse_in = 1'b0;
        $display("[Time %0t ns] Deasserted pulse_in = 0 in Slow Clock A", $time);

        // Line 52: Wait for edge-detected output pulse in Fast Clock B
        wait (pulse_out == 1'b1);
        $display("[Time %0t ns] Detected pulse_out = 1 in Fast Clock B!", $time);

        #100;
        $display("[Time %0t ns] Simulation finished successfully!", $time);
        $finish;
    end

endmodule
```

---

## 4. Simulation Waveform & Timing Analysis

![Slow to Fast Pulse Synchronizer Simulation Waveform](waveform.png)

### Waveform Timing Analysis Breakdown:
1. **Slow Pulse Injected (`75 ns to 125 ns`)**: `pulse_in` is high for 1 slow clock cycle (50 ns wide). `q_a` latches high at `75 ns`.
2. **Fast Domain Sampling (`85 ns`)**: On `clk_b` rising edge at `85 ns`, `sync_b1` captures `q_a = 1`.
3. **Synchronizer Stage 2 (`95 ns`)**: On `clk_b` rising edge at `95 ns`, `sync_b2` rises to `1`. At this exact moment, `sync_b3` is still `0`.
4. **Pulse Firing (`95 ns to 105 ns`)**: The condition `sync_b2 & ~sync_b3` evaluates to `1 & ~0 = 1`. **`pulse_out` asserts high**.
5. **Pulse Deassertion (`105 ns`)**: On the next `clk_b` edge at `105 ns`, `sync_b3` rises to `1`. The condition `sync_b2 & ~sync_b3` now evaluates to `1 & ~1 = 0`. **`pulse_out` returns to `0`**.
6. **Result**: An incoming wide 50 ns pulse is transformed into an exact, clean **10 ns single-clock pulse in the fast clock domain**.
