`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_data_memory
// Description : Self-checking testbench for data memory, covering
//               asynchronous reads, synchronous writes and individual
//               byte-enable functionality.
//------------------------------------------------------------------------------


module tb_data_memory;
import riscv_pkg::*;

    //inputs
    logic clk=1'b0;
    word_t addr;
    logic mem_write;
    word_t wdata;
    logic [3:0] byte_enable;

    //outputs
    word_t rdata;


    data_memory UUT(
        .clk_i(clk),
        .addr_i(addr),
        .mem_write_i(mem_write),
        .wdata_i(wdata),
        .byte_enable_i(byte_enable),
        .rdata_o(rdata)
    );


    always #5 clk=~clk;


    task automatic write_memory(
        input word_t address,
        input word_t data,
        input logic [3:0] enable,
        input logic write_enable
    );

        @(negedge clk);

        addr=address;
        wdata=data;
        byte_enable=enable;
        mem_write=write_enable;

        //memory writes during the posedge
        @(negedge clk);
        mem_write=0;

    endtask


    task automatic check_memory(
        input word_t address,
        input word_t expected
    );

        addr=address;

        #5;
        //asynchronous read

        assert(rdata==expected)
            else $error("address : %h || expected : %h || received : %h", address,expected,rdata);

    endtask


    initial begin

        mem_write=0;
        addr='0;
        wdata='0;
        byte_enable=4'b0000;

        //format (address, data, byte_enable, write_enable)

        //SW
        write_memory(32'h0000,32'hAABBCCDD,4'b1111,1);
        check_memory(32'h0000,32'hAABBCCDD);


        //SB first byte
        write_memory(32'h0000,32'h00000011,4'b0001,1);
        check_memory(32'h0000,32'hAABBCC11);

        //SB second byte
        write_memory(32'h0001,32'h00002200,4'b0010,1);
        check_memory(32'h0000,32'hAABB2211);

        //SB third byte
        write_memory(32'h0002,32'h00330000,4'b0100,1);
        check_memory(32'h0000,32'hAA332211);

        //SB fourth byte
        write_memory(32'h0003,32'h44000000,4'b1000,1);
        check_memory(32'h0000,32'h44332211);


        //SH lower halfword
        write_memory(32'h0000,32'h0000ABCD,4'b0011,1);
        check_memory(32'h0000,32'h4433ABCD);

        //SH upper halfword
        write_memory(32'h0002,32'h12340000,4'b1100,1);
        check_memory(32'h0000,32'h1234ABCD);


        //testing disabled write enable
        write_memory(32'h0000,32'hFFFFFFFF,4'b1111,0);
        check_memory(32'h0000,32'h1234ABCD);

        //testing disabled byte enables
        write_memory(32'h0000,32'hFFFFFFFF,4'b0000,1);
        check_memory(32'h0000,32'h1234ABCD);


        //testing different memory addresses
        write_memory(32'h0004,32'hDEADBEEF,4'b1111,1);
        write_memory(32'h0008,32'h12345678,4'b1111,1);
        write_memory(32'h000C,32'hABCDEF01,4'b1111,1);

        check_memory(32'h0000,32'h1234ABCD);
        check_memory(32'h0004,32'hDEADBEEF);
        check_memory(32'h0008,32'h12345678);
        check_memory(32'h000C,32'hABCDEF01);


        //testing last memory address (index 255)
        write_memory(32'h03FC,32'hCAFEBABE,4'b1111,1);
        check_memory(32'h03FC,32'hCAFEBABE);


        $finish;
    end

endmodule