// ==============================================================================
// Module: d_ff (Single 1-bit D Flip-Flop Primitive)
// Description: Basic 1-bit D Flip-Flop with asynchronous active-low reset.
//              Used as a fundamental building block to instantiate CDC synchronizers.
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
            q <= d;      // Latch input 'd' on rising edge of 'clk'
        end
    end

endmodule
