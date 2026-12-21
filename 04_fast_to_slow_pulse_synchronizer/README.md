# Circuit 4: Fast-to-Slow Pulse-to-Pulse Synchronizer

## 1. Circuit Schematic & Overview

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

### The Fast-to-Slow Pulse Problem:
- In this circuit, **Clock A is Fast** ($T_{clkA} = 10\text{ ns}$), and **Clock B is Slow** ($T_{clkB} = 45\text{ ns}$).
- A single-cycle pulse in Clock A is only 10 ns wide.
- If Clock B has a period of 45 ns, the fast pulse can easily appear and disappear between two consecutive active edges of Clock B!
- The slow clock domain would completely miss the pulse. This failure is called **pulse dropping**.

### Closed-Loop Handshake Architecture:
1. **Pulse Stretcher (Clock A Domain)**:
   - When a fast pulse arrives, the **Right MUX** selects `'1'` to set flip-flop `req_q`.
   - On following cycles, the Right MUX selects the output of the **Left MUX**, which feeds `req_q` back into itself.
   - This holds `req_q = 1` indefinitely until an acknowledgment returns.
2. **Forward CDC Path (Clock A $\to$ Clock B)**:
   - A 2-FF synchronizer (`req_sync_b1`, `req_sync_b2`) in Clock B samples the stretched request.
3. **Edge Detector & Ack Generation (Clock B Domain)**:
   - `req_sync_b3` provides 1-cycle delay.
   - The AND gate detects the rising edge: `pulse_out = req_sync_b2 & ~req_sync_b3`. This guarantees an exact **1-cycle pulse in Slow Clock B**.
   - The output of `req_sync_b3` is taken as `Ack` (`ack_b`).
4. **Feedback CDC Path (Clock B $\to$ Clock A)**:
   - `ack_b` is synchronized back into Clock A via a 2-FF synchronizer (`ack_sync_a1`, `ack_sync_a2`).
   - When `ack_sync_a2` rises, it selects input `'1'` of the Left MUX (tied to `'0'`), which **clears `req_q` back to 0**.
   - The circuit is now reset and ready for the next pulse!

---

## 2. In-File Verilog RTL Code & Line-by-Line Explanation (`fast_to_slow_pulse_sync.v`)

```verilog
// Line 1: Module definition and ports
module fast_to_slow_pulse_sync (
    input  wire clk_a,      // Line 2: Fast source clock (Clock A)
    input  wire rst_n,      // Line 3: Active-low asynchronous reset
    input  wire clk_b,      // Line 4: Slow destination clock (Clock B)
    input  wire pulse_in,   // Line 5: Narrow input pulse in Clock A domain
    output wire pulse_out   // Line 6: Synchronized 1-cycle pulse in Clock B domain
);

    // Line 8: Internal wires in Clock A domain
    wire mux_left_out;      // Line 9: Output of Left Feedback/Clear MUX
    wire mux_right_out;     // Line 10: Output of Right Set/Pass MUX
    reg  req_q;             // Line 11: Request flip-flop in Clock A (pulse stretcher)
    reg  ack_sync_a1;       // Line 12: 1st stage synchronizer for Ack in Clock A
    reg  ack_sync_a2;       // Line 13: 2nd stage synchronizer for Ack in Clock A

    // Line 15: Internal signals in Clock B domain
    reg  req_sync_b1;       // Line 16: 1st stage synchronizer for Req in Clock B
    reg  req_sync_b2;       // Line 17: 2nd stage synchronizer for Req in Clock B
    reg  req_sync_b3;       // Line 18: 3rd delay stage in Clock B (generates Ack)
    wire ack_b;             // Line 19: Acknowledge wire from Clock B to Clock A

    // Line 21: Left MUX: Clears request when Ack is received, else recirculates req_q
    // When ack_sync_a2 == 1 (S0=1), select 0 to clear.
    // When ack_sync_a2 == 0 (S0=0), select req_q to hold.
    assign mux_left_out = (ack_sync_a2) ? 1'b0 : req_q;

    // Line 26: Right MUX: Sets request on incoming pulse, else passes Left MUX
    // When pulse_in == 1 (S0=1), select 1 to trigger request.
    // When pulse_in == 0 (S0=0), pass mux_left_out.
    assign mux_right_out = (pulse_in) ? 1'b1 : mux_left_out;

    // Line 31: Clock A Request Flip-Flop
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin       // Line 33: Asynchronous reset
            req_q <= 1'b0;      // Line 34: Reset request latch to 0
        end else begin          // Line 35: Latch next state on clk_a edge
            req_q <= mux_right_out; // Line 36: Update request register
        end
    end

    // Line 39: Clock B Domain: Forward 2-FF Synchronizer + Delay Register
    always @(posedge clk_b or negedge rst_n) begin
        if (!rst_n) begin       // Line 41: Asynchronous reset
            req_sync_b1 <= 1'b0;// Line 42: Reset stage 1
            req_sync_b2 <= 1'b0;// Line 43: Reset stage 2
            req_sync_b3 <= 1'b0;// Line 44: Reset stage 3
        end else begin          // Line 45: Clocked on slow clk_b
            req_sync_b1 <= req_q;        // Line 46: Stage 1 captures stretched req
            req_sync_b2 <= req_sync_b1;  // Line 47: Stage 2 resolves metastability
            req_sync_b3 <= req_sync_b2;  // Line 48: Stage 3 generates delay
        end
    end

    // Line 51: Rising Edge Detector in Clock B domain
    // Generates a 1-cycle pulse in Slow Clock B when req arrives
    assign pulse_out = req_sync_b2 & (~req_sync_b3);

    // Line 55: Acknowledge wire tapped from 3rd stage flip-flop
    assign ack_b = req_sync_b3;

    // Line 58: Clock A Domain: Feedback 2-FF Synchronizer for Acknowledge
    always @(posedge clk_a or negedge rst_n) begin
        if (!rst_n) begin       // Line 60: Asynchronous reset
            ack_sync_a1 <= 1'b0;// Line 61: Reset ack sync stage 1
            ack_sync_a2 <= 1'b0;// Line 62: Reset ack sync stage 2
        end else begin          // Line 63: Clocked on fast clk_a
            ack_sync_a1 <= ack_b;        // Line 64: Stage 1 samples ack across CDC
            ack_sync_a2 <= ack_sync_a1;  // Line 65: Stage 2 resolves ack metastability
        end
    end

endmodule                       // Line 68: End of module
```

---

## 3. Testbench Code & Line-by-Line Explanation (`tb_fast_to_slow_pulse_sync.v`)

```verilog
// Line 1: Define timescale
`timescale 1ns / 1ps

// Line 3: Declare testbench module
module tb_fast_to_slow_pulse_sync;

    // Line 5: Declare registers to drive inputs
    reg  clk_a;     // Line 6: Fast clock (100 MHz)
    reg  clk_b;     // Line 7: Slow clock (22.2 MHz)
    reg  rst_n;     // Line 8: Reset
    reg  pulse_in;  // Line 9: Narrow 10ns input pulse

    // Line 11: Declare wire to monitor output
    wire pulse_out; // Line 12: Output pulse in slow domain

    // Line 14: Instantiate DUT
    fast_to_slow_pulse_sync uut (
        .clk_a     (clk_a),
        .rst_n     (rst_n),
        .clk_b     (clk_b),
        .pulse_in  (pulse_in),
        .pulse_out (pulse_out)
    );

    // Line 23: Fast Clock A: 100 MHz (Period = 10ns, toggle every 5ns)
    initial clk_a = 0;
    always #5 clk_a = ~clk_a;

    // Line 27: Slow Clock B: 22.2 MHz (Period = 45ns, toggle every 22.5ns)
    initial clk_b = 0;
    always #22.5 clk_b = ~clk_b;

    // Line 31: Test sequence
    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, tb_fast_to_slow_pulse_sync);

        // Line 36: Reset DUT
        rst_n    = 1'b0;
        pulse_in = 1'b0;
        #40;
        rst_n    = 1'b1;
        #25;

        // Line 43: Inject a single 10ns pulse in Fast Clock A domain
        @(posedge clk_a);
        pulse_in = 1'b1;
        $display("[Time %0t ns] Injected fast 10ns pulse_in = 1", $time);

        @(posedge clk_a);
        pulse_in = 1'b0;
        $display("[Time %0t ns] Deasserted pulse_in = 0", $time);

        // Line 52: Wait for pulse_out to be detected in Slow Clock B
        wait (pulse_out == 1'b1);
        $display("[Time %0t ns] Slow Clock B detected pulse_out = 1!", $time);

        // Line 56: Wait for closed-loop handshake to complete and clear req_q
        wait (uut.req_q == 1'b0);
        $display("[Time %0t ns] Handshake completed: req_q successfully cleared!", $time);

        #150;
        $display("[Time %0t ns] Simulation finished successfully!", $time);
        $finish;
    end

endmodule
```

---

## 4. Simulation Waveform & Timing Analysis

![Fast to Slow Pulse Synchronizer Simulation Waveform](waveform.png)

### Waveform Timing Analysis Breakdown:
1. **Fast Pulse Trigger (`65 ns to 75 ns`)**: A 10 ns wide pulse `pulse_in` is driven into `clk_a`.
2. **Pulse Stretching (`75 ns`)**: On `clk_a` rising edge at `75 ns`, `req_q` latches to `1`. Even though `pulse_in` drops back to `0`, `req_q` remains held at `1` via the Left MUX recirculation loop.
3. **Slow Domain Capture (`112.5 ns & 157.5 ns`)**: Slow Clock B has active edges at `112.5 ns` and `157.5 ns`. `req_sync_b1` goes high at `112.5 ns`, and `req_sync_b2` goes high at `157.5 ns`.
4. **Slow Pulse Firing (`157.5 ns to 202.5 ns`)**: On `clk_b` edge at `157.5 ns`, `req_sync_b2` is `1` while `req_sync_b3` is still `0`. `pulse_out` fires and stays high for **exactly 1 full slow clock period (45 ns)**!
5. **Acknowledge Generation (`202.5 ns`)**: At the next `clk_b` edge (`202.5 ns`), `req_sync_b3` (`ack_b`) rises to `1`, ending `pulse_out`.
6. **Handshake Completion & Auto-Clear (`235 ns`)**: The `ack_b` signal travels across CDC to `clk_a`. At `225 ns`, `ack_sync_a2` rises, directing the Left MUX to select `0`. At `235 ns`, `req_q` is cleared to `0`. The cycle is complete and ready for the next pulse!
