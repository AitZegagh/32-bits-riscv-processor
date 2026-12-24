`timescale 1ns / 1ps




//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : mem_wb_reg
// Description : Pipeline register between the Memory Access (MEM) and
//               Write Back (WB) stages. Stores ALU results, loaded data,
//               destination register address, write-back control signals
//               and exception flags, with synchronous reset, stall and
//               flush support.
//------------------------------------------------------------------------------


module mem_wb_reg
import riscv_pkg::*;
    (
        input logic clk_i,
        input logic rst_i,
        input logic stall_i, 
        input logic flush_i,
        input mem_wb_t mem_wb_i,  //Information from memory stage
        
        output mem_wb_t mem_wb_o //Stored information sent to write back stage
        
    );
    
    
    
    always_ff@(posedge clk_i) begin 
        if (rst_i || flush_i)
            mem_wb_o<='0;
        else if(stall_i)
            mem_wb_o<=mem_wb_o;
        else 
            mem_wb_o<=mem_wb_i;
            
    end
endmodule
