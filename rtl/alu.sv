`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : alu
// Description : 32-bit combinational arithmetic logic unit supporting
//               addition, subtraction, bitwise operations, logical and
//               arithmetic shifts, signed and unsigned comparisons,
//               and zero flag generation.
//------------------------------------------------------------------------------


module alu
import riscv_pkg::*;
    (
        input word_t    operand_a_i,
        input word_t    operand_b_i,
        input alu_op_t  alu_op_i,
        output word_t   result_o,
        output logic    zero_o
    );
 logic[4:0] shift_amount;
 assign shift_amount=operand_b_i[4:0];
 
 always_comb begin
    case(alu_op_i)
        ALU_ADD  : result_o = operand_a_i + operand_b_i;
        ALU_SUB  : result_o = operand_a_i - operand_b_i;
        ALU_AND  : result_o = operand_a_i & operand_b_i;
        ALU_OR   : result_o = operand_a_i | operand_b_i;
        ALU_XOR  : result_o = operand_a_i ^ operand_b_i;
        ALU_SLL  : result_o = operand_a_i << shift_amount;
        ALU_SRL  : result_o = operand_a_i >> shift_amount;
        ALU_SRA  : result_o = $signed(operand_a_i) >>> shift_amount;
        ALU_SLT  : result_o = (($signed(operand_a_i)) < ($signed(operand_b_i))) ? 32'd1 : 32'd0;
        ALU_SLTU : result_o = (operand_a_i < operand_b_i) ? 32'd1 : 32'd0;
        default : result_o = '0;
    endcase
  end
  
  assign zero_o = (result_o=='0);
        
endmodule
