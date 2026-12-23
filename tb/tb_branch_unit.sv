`timescale 1ns / 1ps
//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_branch_unit
// Description : Self-checking testbench for the branch unit, covering
//               signed and unsigned comparisons for taken and untaken
//               conditional branches.
//------------------------------------------------------------------------------


module tb_branch_unit;
import riscv_pkg::*;

    word_t operand_a;
    word_t operand_b;
    branch_op_t branch_op;
    logic branch_taken;
    
    branch_unit UUT(
        .operand_a_i(operand_a),
        .operand_b_i(operand_b),
        .branch_op_i(branch_op),
        .branch_taken_o(branch_taken)
    );
    
    
    task automatic check_branch(
        input word_t a,
        input word_t b,
        input branch_op_t op,
        input logic expected
     );
     
     operand_a=a;
     operand_b=b;
     branch_op=op;
     
     
     #5;
     
     assert(branch_taken==expected)
        else $error("Operation : %s || A : %h || B : %h || expected : %b || received : %b",op.name(),a,b,expected,branch_taken);
     
     endtask
     
     
     initial begin
     
        //BEQ
        check_branch(32'd5,32'd5,BR_EQ,1'b1);
        check_branch(32'd5,32'd10,BR_EQ,1'b0);

        //BNE
        check_branch(32'd5,32'd5,BR_NE,1'b0);
        check_branch(32'd5,32'd10,BR_NE,1'b1);

        //BLT
        check_branch(32'd5,32'd10,BR_LT,1'b1);
        check_branch(32'd10,32'd5,BR_LT,1'b0);
        check_branch(-32'd5,32'd3,BR_LT,1'b1);
        check_branch(32'd5,32'd5,BR_LT,1'b0);

        //BGE
        check_branch(32'd5,32'd10,BR_GE,1'b0);
        check_branch(32'd10,32'd5,BR_GE,1'b1);
        check_branch(-32'd5,32'd3,BR_GE,1'b0);
        check_branch(32'd5,32'd5,BR_GE,1'b1);

        //BLTU
        check_branch(32'd5,32'd10,BR_LTU,1'b1);
        check_branch(32'd10,32'd5,BR_LTU,1'b0);
        check_branch(-32'd5,32'd3,BR_LTU,1'b0);
        check_branch(32'd5,32'd5,BR_LTU,1'b0);

        //BGEU
        check_branch(32'd5,32'd10,BR_GEU,1'b0);
        check_branch(32'd10,32'd5,BR_GEU,1'b1);
        check_branch(-32'd5,32'd3,BR_GEU,1'b1);
        check_branch(32'd5,32'd5,BR_GEU,1'b1);

        //no branch
        check_branch(32'd5,32'd5,BR_NONE,1'b0);

        $finish;
    end
            
endmodule
