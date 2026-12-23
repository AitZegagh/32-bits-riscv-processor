`timescale 1ns / 1ps

//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : instruction_memory
// Description : Instruction memory providing asynchronous retrieval of
//               32-bit instructions using the byte address supplied by
//               the program counter.
//------------------------------------------------------------------------------


module instruction_memory
import riscv_pkg::*;
(
    input word_t addr_i, //from pc
    output word_t instr_o //towards instruction decoder
 );
 
 
    localparam int DEEP =256;
    
    word_t memory[0:DEEP-1];
    //PC uses bytes addresses : 0 -> 4 -> 8 ->12
    //to get the memory index we divide by 4 which is equivalent of discarding the two LSBs of addr_i
    
    assign instr_o=memory[addr_i[9:2]];
    
    initial begin
        $readmemh("program.mem",memory); //initialize instruction memory
    end
    
    
    
    
    
    
    
endmodule
