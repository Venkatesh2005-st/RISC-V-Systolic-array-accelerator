module tb();

    reg clk=0, rst;
    
    always begin
        clk = ~clk;
        #50;
    end

    initial begin
        rst <= 1'b0;
        #200;
        rst <= 1'b1;
        #10000;
        $finish;    
    end

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars(0);
    end

    wire tx;
    Pipeline_top dut (.clk(clk), .rst(rst), .tx(tx));

    initial begin
        $monitor("Time=%0t | PC=%h | Instr=%h | WE_M=%b | ALU_ResultM=%h | WD_M=%h | ReadDataW=%h | ResultW=%h",
                 $time, dut.PCD, dut.InstrD, dut.MemWriteM, dut.ALU_ResultM, dut.WriteDataM, dut.ReadDataW, dut.ResultW);
    end
endmodule