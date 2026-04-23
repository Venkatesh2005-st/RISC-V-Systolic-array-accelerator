// =============================================================================
// uart_tx.v  –  Simple UART Transmitter
//
// Parametrized clock frequency and baud rate.
// Sends 8 bits of data, 1 start bit, 1 stop bit, no parity.
//
// Inputs:
//   clk: system clock
//   rst: active low reset
//   tx_en: pulse high to start transmission
//   tx_data: 8-bit data to send
//
// Outputs:
//   tx: serial data output
//   tx_busy: high when transmitting
// =============================================================================

module uart_tx #(
    parameter CLK_FREQ = 10_000_000,   // System clock in Hz (e.g., 10 MHz)
    parameter BAUD_RATE = 9600         // UART Baud Rate
)(
    input wire clk,
    input wire rst,
    input wire tx_en,
    input wire [7:0] tx_data,
    output reg tx,
    output reg tx_busy
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    
    // State Machine
    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA  = 2'b10;
    localparam STOP  = 2'b11;
    
    reg [1:0] state;
    reg [15:0] clk_count;
    reg [2:0] bit_index;
    reg [7:0] data_reg;
    
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            state <= IDLE;
            tx <= 1'b1;
            tx_busy <= 1'b0;
            clk_count <= 0;
            bit_index <= 0;
            data_reg <= 0;
        end else begin
            case (state)
                IDLE: begin
                    tx <= 1'b1;
                    tx_busy <= 1'b0;
                    clk_count <= 0;
                    bit_index <= 0;
                    if (tx_en) begin
                        data_reg <= tx_data;
                        state <= START;
                        tx_busy <= 1'b1;
                    end
                end
                
                START: begin
                    tx <= 1'b0;
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1;
                    end else begin
                        clk_count <= 0;
                        state <= DATA;
                    end
                end
                
                DATA: begin
                    tx <= data_reg[bit_index];
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1;
                    end else begin
                        clk_count <= 0;
                        if (bit_index < 7) begin
                            bit_index <= bit_index + 1;
                        end else begin
                            state <= STOP;
                        end
                    end
                end
                
                STOP: begin
                    tx <= 1'b1;
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1;
                    end else begin
                        clk_count <= 0;
                        state <= IDLE;
                    end
                end
                
                default: state <= IDLE;
            endcase
        end
    end

endmodule
