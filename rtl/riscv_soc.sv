`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : riscv_soc
// Description : Top-level system integrating the single-cycle RISC-V
//               processor core with separate instruction and data memories
//               in a Harvard architecture. Exposes the program counter,
//               current instruction and exception flags for debugging.
//------------------------------------------------------------------------------


module riscv_soc
import riscv_pkg::*;
(
    input logic clk_i,
    input logic rst_i,
    
    output word_t pc_o,
    output word_t instr_o,
    output logic illegal_instr_o,
    output logic misaligned_o

);
    
    word_t pc;
    word_t instr;
    word_t mem_addr;
    word_t mem_wdata;
    word_t mem_rdata;
    logic [3:0] byte_enable;
    logic mem_write;
    
    //RISC-V core : executes instructions and controls memory accesses
    riscv_core u_riscv_core(
        .clk_i(clk_i),
        .rst_i(rst_i),
        .instr_i(instr),
        .mem_rdata_i(mem_rdata),
        .pc_o(pc),
        .illegal_instr_o(illegal_instr_o),
        .misaligned_o(misaligned_o),
        .mem_addr_o(mem_addr),
        .mem_wdata_o(mem_wdata),
        .byte_enable_o(byte_enable),
        .mem_write_o(mem_write)
    );
    
    
    //instruction memory : retrieves the instruction at the current PC
    instruction_memory u_instruction_memory(
        .addr_i(pc),
        .instr_o(instr)
    );


    //data memory : asynchronous read and synchronous write with byte enables
    data_memory u_data_memory(
        .clk_i(clk_i),
        .addr_i(mem_addr),
        .mem_write_i(mem_write),
        .wdata_i(mem_wdata),
        .byte_enable_i(byte_enable),
        .rdata_o(mem_rdata)
    );
    
    
    assign pc_o=pc;
    assign instr_o=instr;

    
    
    
    
endmodule
