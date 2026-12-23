`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_load_store_unit
// Description : Self-checking testbench for the load/store unit, covering
//               byte, halfword and word accesses, sign and zero extension,
//               byte enables and misaligned access detection.
//------------------------------------------------------------------------------


module tb_load_store_unit;
import riscv_pkg::*;
        //inputs
         word_t addr; //memory address calulcated by alu
         word_t store_data; //data we want to store
         word_t mem_rdata; //data retrieved from memory
         logic mem_read; //enable memory read
         logic mem_write; //enable memory write
         mem_size_t mem_size; //byte, half or word
         logic mem_unsigned; //sign or zero extension
        //outputs
         word_t load_data; //extracted data
         word_t mem_wdata; //data to store
         logic [3:0] byte_enable; //select which bytes to overwrite in the store operations
         logic misaligned; //flag misaligned access : only need to examine the LSB of addr_i
         
         
         load_store_unit UUT(
            .addr_i(addr),
            .store_data_i(store_data),
            .mem_rdata_i(mem_rdata),
            .mem_read_i(mem_read),
            .mem_write_i(mem_write),
            .mem_size_i(mem_size),
            .mem_unsigned_i(mem_unsigned),
            .load_data_o(load_data),
            .mem_wdata_o(mem_wdata),
            .byte_enable_o(byte_enable),
            .misaligned_o(misaligned)
        );
        
        
        
        task automatic check_load(
            input word_t address,
            input word_t data,
            input mem_size_t size,
            input logic unsigned_load,
            input word_t expected
            );
            
            addr=address;
            mem_rdata=data;
            mem_size=size;
            mem_unsigned=unsigned_load;
            mem_read=1;
            mem_write=0;
            store_data='0;
            
            #5;

            
            assert(load_data==expected)
                else $error("address : %h || expected : %h || received : %h ",address,expected,load_data);
            assert(misaligned==0)
                else $error("alignement error");
            assert(byte_enable==4'b0000)
                else $error("unexpected mem write");
        endtask
        
        
        
        
        task automatic check_store(
            input word_t address,
            input word_t data,
            input mem_size_t size,
            input word_t expected_data,
            input logic[3:0] expected_enable
        );
        
            addr=address;
            store_data=data;
            mem_size=size;
            mem_unsigned=0;
            mem_read=0;
            mem_write=1;
            mem_rdata='0;
            
            
            #5;
            
            assert(mem_wdata==expected_data) 
                else $error("address : %h || expected : %h || received : %h",address,expected_data,mem_wdata);
            assert(misaligned==0)
                else $error("unexpected misalignement");
            assert(byte_enable==expected_enable)
                else $error("byte enable expected : %b || received : %b",expected_enable,byte_enable);
            assert(load_data=='0)
                else $error("unexpected memory read");
            
        endtask
        
        
        
        task automatic check_misalignement(
            input word_t address,
            input mem_size_t size,
            input logic write_enable
        );
        
         addr=address;
         mem_size=size;
         mem_write=write_enable;
         mem_read=!write_enable;
         mem_unsigned=0;
         
         store_data=32'hAABBCCDD;
         mem_rdata=32'hAABBCCDD;
         
         #5;
         
         assert(misaligned==1)
            else $error("misalignment not detected at address %h ",address);
            
         assert(byte_enable==4'b0000)
            else $error("unexpected memory write");

         assert(mem_wdata==0)
            else $error("unexpected store data");

         assert(load_data==0)
            else $error("unexpected load data");
            
            
         endtask
         
         
         initial begin

        //format (address, data, size, unsigned_load, expected)
        //LB
        check_load(32'h1000,32'hAABBCCDD,MEM_BYTE,0,32'hFFFFFFDD);
        check_load(32'h1001,32'hAABBCCDD,MEM_BYTE,0,32'hFFFFFFCC);
        check_load(32'h1002,32'hAABBCCDD,MEM_BYTE,0,32'hFFFFFFBB);
        check_load(32'h1003,32'hAABBCCDD,MEM_BYTE,0,32'hFFFFFFAA);

        //LBU
        check_load(32'h1000,32'hAABBCCDD,MEM_BYTE,1,32'h000000DD);
        check_load(32'h1001,32'hAABBCCDD,MEM_BYTE,1,32'h000000CC);
        check_load(32'h1002,32'hAABBCCDD,MEM_BYTE,1,32'h000000BB);
        check_load(32'h1003,32'hAABBCCDD,MEM_BYTE,1,32'h000000AA);

        //LH
        check_load(32'h1000,32'hAABBCCDD,MEM_HALF,0,32'hFFFFCCDD);
        check_load(32'h1002,32'hAABBCCDD,MEM_HALF,0,32'hFFFFAABB);

        //LHU
        check_load(32'h1000,32'hAABBCCDD,MEM_HALF,1,32'h0000CCDD);
        check_load(32'h1002,32'hAABBCCDD,MEM_HALF,1,32'h0000AABB);

        //LW
        check_load(32'h1000,32'hAABBCCDD,MEM_WORD,0,32'hAABBCCDD);

        //positive values for sign extension
        check_load(32'h1000,32'h12345678,MEM_BYTE,0,32'h00000078);
        check_load(32'h1000,32'h12345678,MEM_HALF,0,32'h00005678);
        
        
        
        //format (address, data, size, expected_data, expected_enable)

        //SB
        check_store(32'h1000,32'hAABBCCDD,MEM_BYTE,32'h000000DD,4'b0001);
        check_store(32'h1001,32'hAABBCCDD,MEM_BYTE,32'h0000DD00,4'b0010);
        check_store(32'h1002,32'hAABBCCDD,MEM_BYTE,32'h00DD0000,4'b0100);
        check_store(32'h1003,32'hAABBCCDD,MEM_BYTE,32'hDD000000,4'b1000);

        //SH
        check_store(32'h1000,32'hAABBCCDD,MEM_HALF,32'h0000CCDD,4'b0011);
        check_store(32'h1002,32'hAABBCCDD,MEM_HALF,32'hCCDD0000,4'b1100);

        //SW
        check_store(32'h1000,32'hAABBCCDD,MEM_WORD,32'hAABBCCDD,4'b1111);
        
        
        
         //format (address, size, write_enable)

        //misaligned LH
        check_misalignement(32'h1001,MEM_HALF,0);
        check_misalignement(32'h1003,MEM_HALF,0);

        //misaligned LW
        check_misalignement(32'h1001,MEM_WORD,0);
        check_misalignement(32'h1002,MEM_WORD,0);
        check_misalignement(32'h1003,MEM_WORD,0);

        //misaligned SH
        check_misalignement(32'h1001,MEM_HALF,1);
        check_misalignement(32'h1003,MEM_HALF,1);

        //misaligned SW
        check_misalignement(32'h1001,MEM_WORD,1);
        check_misalignement(32'h1002,MEM_WORD,1);
        check_misalignement(32'h1003,MEM_WORD,1);

        $finish;
    end

endmodule
        
        
            
         
         
         
        
            
            
            
      

