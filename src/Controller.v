`timescale 1ns / 1ps

module systolic_final (
    input clk,
    input rst,
    input global_en,
    input [23:0] a_rows_flat, 
    input [23:0] b_cols_flat,
    output [(9*16)-1:0] psums_flat
);

    parameter N = 3;
    parameter DATA_WIDTH = 8;

    // Internal wires for the mesh
    wire signed [DATA_WIDTH-1:0] a_rows [N-1:0];
    wire signed [DATA_WIDTH-1:0] b_cols [N-1:0];
    wire signed [DATA_WIDTH-1:0] h_wire [N-1:0][N:0]; 
    wire signed [DATA_WIDTH-1:0] v_wire [N:0][N-1:0]; 
    
    // Skewed input wires for enable
    wire en_skewed [N-1:0];

    // The registered enable mesh (to match data movement)
    reg en_reg [N-1:0][N:0]; 

    genvar i, j;
    integer r_idx, s_idx, b_idx;

    // --- 1. Unpack Flattened Ports ---
    generate
        for (i = 0; i < N; i = i + 1) begin : UNPACK
            assign a_rows[i] = a_rows_flat[ (i*DATA_WIDTH) +: DATA_WIDTH ];
            assign b_cols[i] = b_cols_flat[ (i*DATA_WIDTH) +: DATA_WIDTH ];
        end
    endgenerate

    // --- 2. Row Skew (Matrix A and initial Enable) ---
    generate
        for (i = 0; i < N; i = i + 1) begin : ROW_SKEW
            if (i == 0) begin : ROW0
                assign h_wire[i][0] = a_rows[i];
                assign en_skewed[i] = global_en;
            end else begin : ROW_N
                reg signed [DATA_WIDTH-1:0] a_pipe [i-1:0];
                reg en_pipe [i-1:0];
                
                always @(posedge clk) begin
                    if (rst) begin
                        for (r_idx = 0; r_idx < i; r_idx = r_idx + 1) begin
                            a_pipe[r_idx] <= 0;
                            en_pipe[r_idx] <= 0;
                        end
                    end else begin
                        a_pipe[0] <= a_rows[i];
                        en_pipe[0] <= global_en;
                        for (s_idx = 1; s_idx < i; s_idx = s_idx + 1) begin
                            a_pipe[s_idx] <= a_pipe[s_idx-1];
                            en_pipe[s_idx] <= en_pipe[s_idx-1];
                        end
                    end
                end
                assign h_wire[i][0] = a_pipe[i-1];
                assign en_skewed[i] = en_pipe[i-1];
            end
        end
    endgenerate

    // --- 3. Column Skew (Matrix B) ---
    generate
        for (j = 0; j < N; j = j + 1) begin : COL_SKEW
            if (j == 0) begin : COL0
                assign v_wire[0][j] = b_cols[j];
            end else begin : COL_N
                reg signed [DATA_WIDTH-1:0] b_pipe [j-1:0];
                always @(posedge clk) begin
                    if (rst) begin
                        for (b_idx = 0; b_idx < j; b_idx = b_idx + 1) b_pipe[b_idx] <= 0;
                    end else begin
                        b_pipe[0] <= b_cols[j];
                        for (s_idx = 1; s_idx < j; s_idx = s_idx + 1) b_pipe[s_idx] <= b_pipe[s_idx-1];
                    end
                end
                assign v_wire[0][j] = b_pipe[j-1];
            end
        end
    endgenerate

    // --- 4. PE Grid with Registered Enable Path ---
    generate
        for (i = 0; i < N; i = i + 1) begin : PE_ROWS
            for (j = 0; j < N; j = j + 1) begin : PE_COLS

                wire [(2*DATA_WIDTH)-1:0] pe_psum;
                // Connect PE
                processing_element #(DATA_WIDTH) pe_inst (
                    .clk(clk),
                    .rst(rst),
                    .enable(en_reg[i][j]),   
                    .a_in(h_wire[i][j]),
                    .b_in(v_wire[i][j]),
                    .a_out(h_wire[i][j+1]),
                    .b_out(v_wire[i+1][j]),
                    .psum(pe_psum)
                );

                assign psums_flat[((i*N+j)*16) +: 16] = pe_psum;

                // Delay Enable for the NEXT column
                always @(posedge clk) begin
                    if (rst) 
                        en_reg[i][j+1] <= 1'b0;
                    else 
                        en_reg[i][j+1] <= en_reg[i][j];
                end
            end
        end
    endgenerate

    // Connect the skewed enable to the start of each row's register chain
    generate
        for (i = 0; i < N; i = i + 1) begin : EN_LINK
            always @(*) en_reg[i][0] = en_skewed[i];
        end
    endgenerate

endmodule