`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : register_file
// Description : 32 x 32-bit integer register file with two asynchronous
//               read ports and one synchronous write port. Register x0
//               is hardwired to zero.
//------------------------------------------------------------------------------


module register_file 
import riscv_pkg::*;
(
    input logic clk_i,
    input logic we_i, //write enable
    input reg_addr_t rs1_addr_i, //first read adress
    input reg_addr_t rs2_addr_i, //second read adress
    input reg_addr_t rd_addr_i, //write adress
    input word_t rd_data_i, //data to write
    output word_t rs1_data_o, //first data read
    output word_t rs2_data_o //second data read

    );
    
      word_t registers [0:REG_COUNT-1]; //array of 32 words, containing 32 bits each
      
      always_ff@(posedge clk_i) begin
            if(we_i && rd_addr_i !=0) begin
                registers[rd_addr_i]<=rd_data_i;
            end
      end
      
      assign rs1_data_o=(rs1_addr_i==0) ? '0 : registers[rs1_addr_i];
      assign rs2_data_o=(rs2_addr_i==0) ? '0 : registers[rs2_addr_i];
      
endmodule
