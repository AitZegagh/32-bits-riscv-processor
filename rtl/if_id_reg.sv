`timescale 1ns / 1ps



//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : if_id_reg
// Description : Pipeline register between the Instruction Fetch (IF) and
//               Instruction Decode (ID) stages. Stores the fetched instruction,
//               program counter, PC+4 and validity flag, with synchronous
//               reset, stall and flush support.
//------------------------------------------------------------------------------


module if_id_reg
import riscv_pkg::*;
    (
        input logic clk_i,
        input logic rst_i,
        input logic stall_i, //if instruction needs data that isn't available yet, we temporarily freeze the register
        input logic flush_i, //branch or jump changes the execution path. We discard an instruction that was fetched from the wrong address.
        input if_id_t if_id_i, //Information from the fetch stage
        
        output if_id_t if_id_o //Stored information sent to the decode stage
    );
    
    
    // Capture fetched instruction unless the pipeline is stalled
    // Reset and flush invalidate the instruction by clearing valid
    always_ff @(posedge clk_i) begin
        if (!stall_i)
            if_id_o <= if_id_i;

        if (rst_i || flush_i)
            if_id_o.valid <= 1'b0;
    end
    
endmodule
