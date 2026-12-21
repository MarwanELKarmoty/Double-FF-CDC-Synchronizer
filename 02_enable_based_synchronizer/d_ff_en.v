// ==============================================================================
// Module: d_ff_en (Parameterized D Flip-Flop / Register with Clock Enable)
// Description: Multi-bit / Single-bit D Register with load enable 'en'.
//              Used for data registers F0 (always enabled) and F1 (enabled by FE2).
// ==============================================================================

module d_ff_en #(
    parameter WIDTH = 8
)(
    input  wire             clk,    // Clock input
    input  wire             rst_n,  // Asynchronous active-low reset
    input  wire             en,     // Clock enable input (loads data only when 1)
    input  wire [WIDTH-1:0] d,      // Multi-bit data input
    output reg  [WIDTH-1:0] q       // Multi-bit data output
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            q <= {WIDTH{1'b0}};     // Reset output bus to 0
        end else if (en) begin
            q <= d;                 // Load input 'd' only when 'en' is high
        end
    end

endmodule
