    `timescale 1ns / 1ps
    
    
//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_alu
// Description : Self-checking testbench for the 32-bit ALU, verifying
//               arithmetic, logical, shift and comparison operations,
//               as well as zero flag generation.
//------------------------------------------------------------------------------
    
    
    module tb_alu;
    
    import riscv_pkg::*;
    
    word_t operand_a;
    word_t operand_b;
    alu_op_t alu_op;
    word_t result;
    logic zero;
    
    alu UUT (
             .operand_a_i(operand_a),
             .operand_b_i(operand_b),
             .alu_op_i(alu_op),
             .result_o(result),
             .zero_o(zero)
             );
             
             
    task automatic test_alu(
        input alu_op_t op,
        input word_t a,
        input word_t b,
        input word_t expected
        );
        
        operand_a=a;
        operand_b=b;
        alu_op=op;
        
        #5;
        
        assert(result==expected)
            else $error("Operation : %s || A = %d || B = %d || expected = %d || received = %d",
                        op.name(),a,b,expected,result);
        assert(zero==(expected==0))
            else $error("zero flag failed");
    endtask
          
             
    initial begin
    // format (op_code, A, B, expected_result)
    test_alu(ALU_ADD,32'd10,32'd15,32'd25);
    test_alu(ALU_SUB,32'd10,32'd5,32'd5);
    test_alu(ALU_SUB,32'd5,32'd10,-32'd5);
    test_alu(ALU_SUB,32'd5,32'd5,32'd0); //test the zero flag
    test_alu(ALU_AND,32'b1100,32'b1011,32'b1000);
    test_alu(ALU_OR,32'b1100,32'b1011,32'b1111);
    test_alu(ALU_XOR,32'b1100,32'b1011,32'b0111);
    test_alu(ALU_SLL,32'd5,32'd2,32'd20);
    test_alu(ALU_SLL, 32'd5, 32'd32, 32'd5); 
    test_alu(ALU_SRL,32'd8,32'd2,32'd2);
    test_alu(ALU_SRA,-32'd16,32'd1,-32'd8);
    test_alu(ALU_SLT,32'd5, 32'd10, 32'd1);
    test_alu(ALU_SLT,32'd10, 32'd5, 32'd0);
    test_alu(ALU_SLT, -32'd5, 32'd3, 32'd1); // -5<3 ->1
    test_alu(ALU_SLTU, -32'd5, 32'd3, 32'd0);
    test_alu(ALU_SLT,  32'd5, 32'd5, 32'd0); //test equal operands
    test_alu(ALU_SLTU, 32'd5, 32'd5, 32'd0); // test equal operands
    
            
        $finish;
    end
       
             
    
    endmodule
