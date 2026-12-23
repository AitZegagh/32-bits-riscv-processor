`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : program_counter
// Description : 32-bit program counter storing the current instruction
//               address and supporting reset, next-address updates
//               and execution stalls.
//------------------------------------------------------------------------------

module program_counter
import riscv_pkg::*;
    (
        input logic clk_i,
        input logic rst_i,
        input logic stall_i, //from hazard detection unit, freezes PC
        input word_t next_pc_i, //from next PC selection logic
        
        output word_t pc_o //goes to instruction memory, PC+4 adder, branch target adder and ALU operand A mux
    );
    
    
    
    always_ff@(posedge clk_i) begin
        if (rst_i) begin
            pc_o<=0;
        end
        
        else if (!stall_i) begin
            pc_o<=next_pc_i;
        end
    end
        
endmodule
