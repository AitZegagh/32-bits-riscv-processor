`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : ex_mem_reg
// Description : Pipeline register between the Execute (EX) and Memory Access
//               (MEM) stages. Stores the ALU result, store data, destination
//               register address, memory and write-back control signals,
//               with synchronous reset, stall and flush support.
//------------------------------------------------------------------------------


module ex_mem_reg
import riscv_pkg::*;
    (
        input logic clk_i,
        input logic rst_i,
        input logic stall_i, 
        input logic flush_i,
        input ex_mem_t ex_mem_i,  //Information from execute stage
        
        output ex_mem_t ex_mem_o //Stored information sent to memory stage
        
    );
    
    
    
    // Capture execution results unless the pipeline is stalled
    // Reset and flush invalidate the instruction by clearing valid
    always_ff @(posedge clk_i) begin
        if (!stall_i)
            ex_mem_o <= ex_mem_i;

        if (rst_i || flush_i)
            ex_mem_o.valid <= 1'b0;
    end
endmodule
