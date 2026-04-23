module processing_element #(
    parameter DATA_WIDTH = 8
)(
    input clk,
    input rst,
    input enable,
    input signed [DATA_WIDTH-1:0] a_in,  
    input signed [DATA_WIDTH-1:0] b_in,  
    output reg signed [DATA_WIDTH-1:0] a_out, 
    output reg signed [DATA_WIDTH-1:0] b_out, 
    output reg signed [(2*DATA_WIDTH)-1:0] psum 
);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            a_out <= 0;
            b_out <= 0;
            psum  <= 0;
        end else if (enable) begin
            // "Bounce" data to next elements
            a_out <= a_in;
            b_out <= b_in;
            // Multiply and Accumulate
            psum <= psum + (a_in * b_in);
        end
    end
endmodule