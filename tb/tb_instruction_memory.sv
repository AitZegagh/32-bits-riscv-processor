`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_instruction_memory
// Description : Self-checking testbench for instruction memory, covering
//               address indexing and asynchronous instruction retrieval.
//------------------------------------------------------------------------------


module tb_instruction_memory;
import riscv_pkg::*;

    word_t addr;
    word_t instr;
    
    instruction_memory UUT(
        .addr_i(addr),
        .instr_o(instr)
    );
    
    
    task automatic check_instruction(
        input word_t address,
        input word_t expected
        );
    
        addr=address;
    
        #5;
    
        assert(instr==expected)
            else $error("address : %h || expected : %h || received : %h ",address,expected,instr);
        
    endtask
     
     
     initial begin
        
        check_instruction(32'd0,32'h00500093); //ADDI x1,x0,5
        check_instruction(32'd4,32'h00A00113); //ADDI x2,x0,10
        check_instruction(32'd8,32'h002081B3); //ADD x3,x1,x2
        check_instruction(32'd12,32'h40110233); //SUB x4,x2,x1
        
        $finish;
     end 


endmodule
