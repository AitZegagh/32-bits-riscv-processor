`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_program_counter
// Description : Self-checking testbench for the program counter, covering
//               reset behavior, address updates and stall handling.
//------------------------------------------------------------------------------


module tb_program_counter;
import riscv_pkg::*;

    //inputs
    logic clk=1'b0;
    logic rst;
    logic stall;
    word_t next_pc;

    //outputs
    word_t pc;

    program_counter UUT(
        .clk_i(clk),
        .rst_i(rst),
        .stall_i(stall),
        .next_pc_i(next_pc),
        .pc_o(pc)
    );

    always #5 clk=~clk;

    task automatic check_pc(
        input logic reset,
        input logic stall_enable,
        input word_t next_address,
        input word_t expected
    );

        @(negedge clk);

        rst=reset;
        stall=stall_enable;
        next_pc=next_address;

        @(posedge clk);
        #1;

        assert(pc==expected)
            else $error("reset : %b || stall : %b || expected : %h || received : %h",reset,stall_enable,expected,pc);

    endtask


    initial begin

        rst=1;
        stall=0;
        next_pc='0;

        //format (reset, stall, next_address, expected)
        //reset
        check_pc(1,0,32'd100,32'd0);

        //normal execution
        check_pc(0,0,32'd4,32'd4);
        check_pc(0,0,32'd8,32'd8);
        check_pc(0,0,32'd12,32'd12);

        //jump to another address
        check_pc(0,0,32'd100,32'd100);

        //stall
        check_pc(0,1,32'd104,32'd100);
        check_pc(0,1,32'd108,32'd100);

        //resume execution
        check_pc(0,0,32'd104,32'd104);

        //reset during stall
        check_pc(1,1,32'd108,32'd0);

        //resume after reset
        check_pc(0,0,32'd4,32'd4);

        $finish;
    end

endmodule
     
