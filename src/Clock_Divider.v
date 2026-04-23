// =============================================================================
// Clock_Divider.v  –  Clock Frequency Divider
//
// Divides the incoming 100 MHz clock to a slower clock (default 10 MHz)
// to ensure the 5-stage pipeline and systolic array meet timing easily.
//
// Inputs:
//   clk_in: 100 MHz clock from Basys 3 oscillator
//   rst: active low reset
//
// Outputs:
//   clk_out: Divided clock
// =============================================================================

module Clock_Divider #(
    parameter DIVISOR = 10   // 100MHz / 10 = 10MHz
)(
    input wire clk_in,
    input wire rst,
    output reg clk_out
);

    reg [31:0] counter;

    always @(posedge clk_in or negedge rst) begin
        if (!rst) begin
            counter <= 0;
            clk_out <= 0;
        end else begin
            if (counter >= (DIVISOR / 2) - 1) begin
                counter <= 0;
                clk_out <= ~clk_out;
            end else begin
                counter <= counter + 1;
            end
        end
    end

endmodule
