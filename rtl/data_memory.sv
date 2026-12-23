`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : data_memory
// Description : 1 KiB data memory organized as 256 x 32-bit words,
//               supporting asynchronous reads and synchronous writes
//               with individual byte enables.
//------------------------------------------------------------------------------


module data_memory
import riscv_pkg::*;
(
    input logic clk_i, 
    input word_t addr_i, //from alu
    input logic mem_write_i, //from decoder
    input word_t wdata_i, //from LSU
    input logic [3:0] byte_enable_i, //from LSU
    
    output word_t rdata_o //to LSU
  );
  
  localparam int DEEP = 256;
  
  word_t memory [0:DEEP-1];
  
  assign rdata_o=memory[addr_i[9:2]];
  
  always_ff@(posedge clk_i) begin
    if(mem_write_i) begin
        if(byte_enable_i[0])
            memory[addr_i[9:2]][7:0]<=wdata_i[7:0];
       
        
        if(byte_enable_i[1])
            memory[addr_i[9:2]][15:8]<=wdata_i[15:8];
        
        
        if(byte_enable_i[2])
            memory[addr_i[9:2]][23:16]<=wdata_i[23:16];
        
        
        if(byte_enable_i[3])
            memory[addr_i[9:2]][31:24]<=wdata_i[31:24];
        
     end
  end
        
       
  
  
  
  
  
  
endmodule