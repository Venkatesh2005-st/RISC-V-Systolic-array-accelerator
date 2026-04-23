// =============================================================================
// Basys3_Top.v  –  Top-level Wrapper for Basys 3 FPGA
//
// Connects the RISC-V 5-stage pipelined processor to the physical pins
// of the Digilent Basys 3 Artix-7 FPGA board.
//
// Inputs:
//   clk   : 100 MHz clock from onboard oscillator (pin W5)
//   btnC  : Center button used for reset (pin U18)
//
// Outputs:
//   RsTx  : UART Transmit line (pin A18)
//   led   : 16 LEDs (pins U16 to L1)
// =============================================================================

module Basys3_Top (
    input  wire clk,     // 100 MHz clock
    input  wire btnC,    // Center button (active high)
    output wire RsTx,    // UART TX output
    output wire [15:0] led // Just to show activity
);

    // ------------------------------------------------------------------
    // Clock Divider (100 MHz -> 10 MHz)
    // ------------------------------------------------------------------
    wire clk_10M;
    
    Clock_Divider #(
        .DIVISOR(10)
    ) clk_div (
        .clk_in(clk),
        .rst(1'b1),      // Run continuously
        .clk_out(clk_10M)
    );

    // ------------------------------------------------------------------
    // Reset Synchronizer (Active Low)
    // Basys 3 buttons are active HIGH, and our pipeline uses active LOW reset.
    // We synchronize the inverted button to the divided clock.
    // ------------------------------------------------------------------
    reg rst_sync1, rst_sync2;
    wire rst_n = ~btnC;
    
    always @(posedge clk_10M) begin
        rst_sync1 <= rst_n;
        rst_sync2 <= rst_sync1;
    end

    wire sys_rst = rst_sync2;

    // ------------------------------------------------------------------
    // Processor Core
    // ------------------------------------------------------------------
    wire tx_out;
    
    Pipeline_top core (
        .clk(clk_10M),
        .rst(sys_rst),
        .tx(tx_out)
    );

    // Route UART TX to physical pin
    assign RsTx = tx_out;
    
    // Tie LEDs to reset status and a blinking clock for visual feedback
    assign led[15] = ~sys_rst; // Lights up when reset is active
    
    // Blinky LED to verify clock divider is working
    // (Divide 10MHz by 10 million to get 1Hz blink)
    reg [23:0] blink_counter;
    reg led_0_reg;
    always @(posedge clk_10M) begin
        if (!sys_rst) begin
            blink_counter <= 0;
            led_0_reg <= 0;
        end else begin
            if (blink_counter == 5_000_000 - 1) begin
                blink_counter <= 0;
                led_0_reg <= ~led_0_reg;
            end else begin
                blink_counter <= blink_counter + 1;
            end
        end
    end
    
    assign led[0] = led_0_reg;
    
    // Keep other LEDs off for now
    genvar i;
    generate
        for (i = 1; i < 15; i = i + 1) begin : led_off
            assign led[i] = 1'b0;
        end
    endgenerate

endmodule
