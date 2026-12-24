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
    
    
    
    // Capture memory results unless the pipeline is stalled
    // Reset and flush invalidate the instruction by clearing valid
    always_ff @(posedge clk_i) begin
        if (!stall_i)
            mem_wb_o <= mem_wb_i;

        if (rst_i || flush_i)
            mem_wb_o.valid <= 1'b0;
    end
endmodule
