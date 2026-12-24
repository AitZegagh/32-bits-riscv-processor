`timescale 1ns / 1ps



//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : id_ex_reg
// Description : Pipeline register between the Instruction Decode (ID) and
//               Execute (EX) stages. Stores register operands, register
//               addresses, immediate values, program counter and control
//               signals, with synchronous reset, stall and flush support.
//------------------------------------------------------------------------------

module id_ex_reg
import riscv_pkg::*;
    (
        input logic clk_i,
        input logic rst_i,
        input logic stall_i, 
        input logic flush_i,
        input id_ex_t id_ex_i,  //Information from decode stage
        
        output id_ex_t id_ex_o //Stored information sent to execution stage
        
    );
    
    
    // Capture decoded instruction unless the pipeline is stalled
    // Reset and flush invalidate the instruction by clearing valid
    always_ff @(posedge clk_i) begin
        if (!stall_i)
            id_ex_o <= id_ex_i;

        if (rst_i || flush_i)
            id_ex_o.valid <= 1'b0;
    end
endmodule
