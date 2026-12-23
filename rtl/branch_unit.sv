`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : branch_unit
// Description : Combinational branch decision unit implementing BEQ, BNE,
//               BLT, BGE, BLTU and BGEU through signed and unsigned
//               operand comparisons.
//------------------------------------------------------------------------------

module branch_unit
import riscv_pkg::*;
(
    input word_t operand_a_i,
    input word_t operand_b_i,
    input branch_op_t branch_op_i,
    output logic branch_taken_o
    );
    
    
    
    always_comb begin
    //default values
        branch_taken_o=0;
        
            case(branch_op_i)
                BR_EQ : branch_taken_o=(operand_a_i == operand_b_i);
                BR_NE : branch_taken_o=(operand_a_i != operand_b_i);
                BR_LT : branch_taken_o=($signed(operand_a_i) < $signed(operand_b_i));
                BR_GE : branch_taken_o=($signed(operand_a_i) >= $signed(operand_b_i));
                BR_LTU : branch_taken_o=(operand_a_i < operand_b_i);
                BR_GEU : branch_taken_o=(operand_a_i >= operand_b_i);
                default : branch_taken_o=0;
            endcase
    end        
                
                
                
            
endmodule
