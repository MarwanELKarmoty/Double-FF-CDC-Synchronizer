// ==============================================================================
// Module: d_ff (Single 1-bit D Flip-Flop Primitive)
// ==============================================================================

module d_ff (
    input  wire clk,     // Clock input
    input  wire rst_n,   // Asynchronous active-low reset
    input  wire d,       // Data input
    output reg  q        // Data output
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            q <= 1'b0;   // Reset state to 0
        end else begin
            q <= d;      // Latch data on positive clock edge
        end
    end

endmodule
