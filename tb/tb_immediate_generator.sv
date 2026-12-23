`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_immediate_generator
// Description : Self-checking testbench for immediate generation across
//               I-type, S-type, B-type, U-type and J-type instruction
//               formats, including sign extension.
//------------------------------------------------------------------------------


module tb_immediate_generator;
import riscv_pkg::*;
import tb_pkg::*;
    
    word_t instr;
    word_t imm;
    
    
    immediate_generator UUT(
        .instr_i(instr),
        .imm_o(imm)
    );
    
    
    task automatic check_imm(
        input word_t instruction,
        input word_t expected
    );
    
    instr=instruction;
    #5;
    
    assert(imm==expected)
        else $error("instruction : %h || expected : %h || received : %h",instr,expected,imm);
    endtask
    
    
    
    initial begin
        //TEST I-TYPE
        //test with ADDI, with positive value and negative value sign extension and a zero
        check_imm(make_i_type_instr(12'd5,5'd1,3'b000,5'd3,7'b0010011),32'd5);
        check_imm(make_i_type_instr(-12'd5,5'd1,3'b000,5'd3,7'b0010011),-32'd5);
        check_imm(make_i_type_instr(12'd0,5'd1,3'b000,5'd3,7'b0010011),32'd0);
        //testing boundarie values (12 bits)
        check_imm(make_i_type_instr(12'd2047,5'd1,3'b000,5'd3,7'b0010011),32'd2047);
        check_imm(make_i_type_instr(-12'd2048,5'd1,3'b000,5'd3,7'b0010011),-32'd2048);
        
        //TEST S-TYPE
        //SW operation
        check_imm(make_s_type_instr(12'd5,5'd2,5'd1,3'b010),32'd5);
        check_imm(make_s_type_instr(-12'd5,5'd2,5'd1,3'b010),-32'd5);
        check_imm(make_s_type_instr(12'd0,5'd2,5'd1,3'b010),32'd0);
        check_imm(make_s_type_instr(12'd2047,5'd2,5'd1,3'b010),32'd2047);
        check_imm(make_s_type_instr(-12'd2048,5'd2,5'd1,3'b010),-32'd2048);
        
        
        //TEST B-TYPE
        //BEQ
        check_imm(make_b_type_instr(13'd6,5'd2,5'd1,3'b000),32'd6); 
        check_imm(make_b_type_instr(-13'd6,5'd2,5'd1,3'b000),-32'd6); 
        check_imm(make_b_type_instr(13'd0,5'd2,5'd1,3'b000),32'd0); 
        check_imm(make_b_type_instr(13'd4094,5'd2,5'd1,3'b000),32'd4094); 
        check_imm(make_b_type_instr(-13'd4096,5'd2,5'd1,3'b000),-32'd4096); 
        
        //TEST U-TYPE
        //LUI
        check_imm(make_u_type_instr(20'd5,5'd3,7'b0110111),32'h00005000); 
        check_imm(make_u_type_instr(-20'd5,5'd3,7'b0110111),32'hFFFFB000); 
        check_imm(make_u_type_instr(20'd0,5'd3,7'b0110111),32'h00000000); 
        check_imm(make_u_type_instr(20'd524287,5'd3,7'b0110111),32'h7FFFF000); 
        check_imm(make_u_type_instr(-20'd524288,5'd3,7'b0110111),32'h80000000); 
        
        //TEST J-TYPE
        //JAL
        check_imm(make_j_type_instr(21'd6,5'd3),32'd6); 
        check_imm(make_j_type_instr(-21'd6,5'd3),-32'd6); 
        check_imm(make_j_type_instr(21'd0,5'd3),32'd0); 
        check_imm(make_j_type_instr(21'd1048574,5'd3),32'd1048574); 
        check_imm(make_j_type_instr(-21'd1048576,5'd3),-32'd1048576);
        
        //R-TYPE : ADD(no imm)
        check_imm(make_r_type_instr(7'b0000000,5'd1,5'd2,3'b000,5'd3),32'd0);

        $finish;
        
        
    end
        
endmodule
