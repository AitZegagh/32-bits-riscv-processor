`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 21.12.2026 17:41:39
// Design Name: 
// Module Name: tb_pkg
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


package tb_pkg;
    import riscv_pkg::*;



    function automatic word_t make_r_type_instr(
        input logic[6:0] funct7,
        input reg_addr_t rs1,
        input reg_addr_t rs2,
        input logic[2:0] funct3,
        input reg_addr_t rd
    );
        return{funct7, rs2, rs1, funct3, rd,7'b0110011};
    endfunction
    
    function automatic word_t make_i_type_instr(
        input logic [11:0] imm,
        input reg_addr_t rs1,
        input logic[2:0] funct3,
        input reg_addr_t rd,
        input logic [6:0] opcode
    );
        
        return{imm,rs1,funct3,rd,opcode};
     endfunction
     
     
    function automatic word_t make_s_type_instr(
        input logic [11:0] imm,
        input reg_addr_t rs2,
        input reg_addr_t rs1,
        input logic[2:0] funct3
        );
        return{imm[11:5],rs2,rs1,funct3,imm[4:0],7'b0100011};
    endfunction
    
    
    function automatic word_t make_b_type_instr(
        input logic[12:0] imm,
        input reg_addr_t rs2,
        input reg_addr_t rs1,
        input logic[2:0] funct3
        );
        return{imm[12],imm[10:5],rs2,rs1,funct3,imm[4:1],imm[11],7'b1100011};
    endfunction
    
    
    function automatic word_t make_u_type_instr(
        input logic[19:0] imm,
        input reg_addr_t rd,
        input logic[6:0] opcode
        );
    
        return{imm[19:0],rd,opcode};
    endfunction
    
    
    function automatic word_t make_j_type_instr(
        input logic [20:0] imm,
        input reg_addr_t rd 
    );
        return{imm[20],imm[10:1],imm[11],imm[19:12],rd,7'b1101111};
    endfunction
    
    
endpackage