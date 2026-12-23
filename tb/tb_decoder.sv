`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_decoder
// Description : Self-checking testbench for the instruction decoder,
//               covering register address extraction, control signal
//               generation and illegal instruction detection.
//------------------------------------------------------------------------------


module tb_decoder;
import riscv_pkg::*;
import tb_pkg::*;
    //inputs :
    word_t instr;
    //outputs :
    reg_addr_t rs1_addr;
    reg_addr_t rs2_addr;
    reg_addr_t rd_addr;

    alu_op_t alu_op;
    mem_size_t mem_size;
    wb_sel_t wb_sel;
    branch_op_t branch_op;
    jump_op_t jump_op;
    alu_src_a_t alu_src_a;
    sys_op_t sys_op;

    logic reg_write;
    logic illegal_instr;
    logic alu_src_imm;
    logic mem_read;
    logic mem_write;
    logic mem_unsigned;
    
    decoder UUT(
        .instr_i(instr),
        .rs1_addr_o(rs1_addr),
        .rs2_addr_o(rs2_addr),
        .rd_addr_o(rd_addr),
        .alu_op_o(alu_op),
        .reg_write_o(reg_write),
        .illegal_instr_o(illegal_instr),
        .alu_src_imm_o(alu_src_imm), // ALU second operand, if 0-> from register if 1-> immediate value
        .mem_read_o(mem_read), 
        .mem_write_o(mem_write),
        .mem_size_o(mem_size),//byte, half or word
        .mem_unsigned_o(mem_unsigned), //for zero and sign extensions
        .wb_sel_o(wb_sel), // write-back : what should i write into the register : WB_ALU : ALU results || WB_MEM : Memory data (LOAD instr) || WB_PC4 : PC+4 (for JAL and JALR)
        .branch_op_o(branch_op),
        .jump_op_o(jump_op),
        .alu_src_a_o(alu_src_a), //operand A choice : default is register
        .sys_op_o(sys_op) //Ecallor Ebreak
    );
    
    // R-type ops (add, sub and such)
    task automatic check_r_type(
        input logic[6:0] funct7,
        input logic[2:0] funct3,
        input alu_op_t expected_op
    );
    
    
    
    instr = make_r_type_instr(funct7,5'd1,5'd2,funct3,5'd3); //fct from tb_pkg
     #5;
 
    assert(rs1_addr == 5'd1)
        else $error("Incorrect rs1 address");
    assert(rs2_addr == 5'd2)
        else $error("Incorrect rs2 address");
    assert(rd_addr == 5'd3)
        else $error("Incorrect rd address");
    assert(alu_op == expected_op)
    else $error("Expected %s || Received %s",
                expected_op.name(), alu_op.name());    
    assert(reg_write==1)
        else $error("register write disabled");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(alu_src_imm==0)
        else $error("incorrect ALU operand B source");
    assert(alu_src_a==ALU_SRC_RS1)
        else $error("incorrect ALU operand A source");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");
    
    
    endtask
    // I-Type arithmetics (ADDI and such)
    task automatic check_i_type(
        input logic[11:0] imm,
        input logic[2:0] funct3,
        input alu_op_t expected_op
    );
    
    // I-Type arithmetics (ADDI and such)
    instr = make_i_type_instr(imm,5'd1,funct3,5'd3,7'b0010011); //fct from tb_pkg
    #5;

    assert(rs1_addr == 5'd1)
        else $error("incorrect rs1 address");
    assert(rd_addr == 5'd3)
        else $error("incorrect rd address");
    assert(alu_op == expected_op)
        else $error("expected %s || Received %s",expected_op.name(), alu_op.name());
    assert(reg_write==1)
        else $error("register write disabled");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(alu_src_imm==1)
        else $error("incorrect ALU operand B source");
    assert(alu_src_a==ALU_SRC_RS1)
        else $error("incorrect ALU operand A source");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
            
            
            
    //Load
    task automatic check_load(
        input logic[11:0] imm,
        input logic[2:0] funct3,
        input mem_size_t expected_size,
        input logic expected_unsigned
    );
    
    instr = make_i_type_instr(imm,5'd1,funct3,5'd3,7'b0000011); //fct from tb_pkg
    #5;

    assert(rs1_addr == 5'd1)
        else $error("Incorrect rs1 address");
    assert(rd_addr == 5'd3)
        else $error("Incorrect rd address");
    assert(alu_op == ALU_ADD)
        else $error("incorrect ALU operation");
    assert(reg_write==1)
        else $error("register write disabled");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(alu_src_imm==1)
        else $error("incorrect ALU operand B source");
    assert(alu_src_a==ALU_SRC_RS1)
        else $error("incorrect ALU operand A source");
    assert(mem_read==1 && mem_write==0)
        else $error("incorrect memory access");
    assert(mem_size==expected_size)
        else $error("incorrect memory size");
    assert(mem_unsigned==expected_unsigned)
        else $error("incorrect sign or zero extension");
    assert(wb_sel==WB_MEM)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    
    //Store
    task automatic check_s_type(
        input logic[11:0] imm,
        input logic[2:0] funct3,
        input mem_size_t expected_size
    );

    instr = make_s_type_instr(imm,5'd2,5'd1,funct3); //fct from tb_pkg
    #5;

    assert(rs1_addr == 5'd1)
        else $error("Incorrect rs1 address");
    assert(rs2_addr == 5'd2)
        else $error("Incorrect rs2 address");
    assert(alu_op == ALU_ADD)
        else $error("incorrect ALU operation");
    assert(reg_write==0)
        else $error("unexpected register write");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(alu_src_imm==1)
        else $error("incorrect ALU operand B source");
    assert(alu_src_a==ALU_SRC_RS1)
        else $error("incorrect ALU operand A source");
    assert(mem_read==0 && mem_write==1)
        else $error("incorrect memory access");
    assert(mem_size==expected_size)
        else $error("incorrect memory size");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    
    //Branch
    task automatic check_b_type(
        input logic[12:0] imm,
        input logic[2:0] funct3,
        input branch_op_t expected_branch
    );

    instr = make_b_type_instr(imm,5'd2,5'd1,funct3); //fct from tb_pkg
    #5;

    assert(rs1_addr == 5'd1)
        else $error("Incorrect rs1 address");
    assert(rs2_addr == 5'd2)
        else $error("Incorrect rs2 address");
    assert(reg_write==0)
        else $error("unexpected register write");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==expected_branch)
        else $error("incorrect branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");
    
    
    
    //JAL
    endtask
    
    task automatic check_j_type(
        input logic[20:0] imm
    );

    instr = make_j_type_instr(imm,5'd3); //fct from tb_pkg
    #5;

    assert(rd_addr == 5'd3)
        else $error("Incorrect rd address");
    assert(reg_write==1)
        else $error("register write disabled");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_PC4)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_JAL)
        else $error("incorrect jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    
    task automatic check_jalr(
        input logic[11:0] imm
    );

    instr = make_i_type_instr(imm,5'd1,3'b000,5'd3,7'b1100111); //fct from tb_pkg
    #5;

    assert(rs1_addr == 5'd1)
        else $error("Incorrect rs1 address");
    assert(rd_addr == 5'd3)
        else $error("Incorrect rd address");
    assert(alu_op == ALU_ADD)
        else $error("incorrect ALU operation");
    assert(reg_write==1)
        else $error("register write disabled");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(alu_src_imm==1)
        else $error("incorrect ALU operand B source");
    assert(alu_src_a==ALU_SRC_RS1)
        else $error("incorrect ALU operand A source");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_PC4)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_JALR)
        else $error("incorrect jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    //U-type (LUI and AUIPC)
    task automatic check_u_type(
        input logic[19:0] imm,
        input logic[6:0] opcode,
        input alu_src_a_t expected_src
    );

    instr = make_u_type_instr(imm,5'd3,opcode); //fct from tb_pkg
    #5;

    assert(rd_addr == 5'd3)
        else $error("Incorrect rd address");
    assert(alu_op == ALU_ADD)
        else $error("incorrect ALU operation");
    assert(reg_write==1)
        else $error("register write disabled");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(alu_src_imm==1)
        else $error("incorrect ALU operand B source");
    assert(alu_src_a==expected_src)
        else $error("incorrect ALU operand A source");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    
    
    //Fence
    task automatic check_fence(
        input word_t instruction
    );

    instr = instruction;
    #5;

    assert(reg_write==0)
        else $error("unexpected register write");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    //ECALL AND BREAK
    task automatic check_system(
        input word_t instruction,
        input sys_op_t expected_sys
    );

    instr = instruction;
    #5;

    assert(reg_write==0)
        else $error("unexpected register write");
    assert(illegal_instr==0)
        else $error("valid instruction shows up as invalid");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(wb_sel==WB_ALU)
        else $error("incorrect write back source");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==expected_sys)
        else $error("incorrect system op");

    endtask
    
    task automatic check_illegal(
        input word_t instruction
    );

    instr = instruction;
    #5;

    assert(reg_write==0)
        else $error("unexpected register write");
    assert(illegal_instr==1)
        else $error("invalid instruction shows up as valid");
    assert(mem_read==0 && mem_write==0)
        else $error("unexpected memory access");
    assert(branch_op==BR_NONE)
        else $error("unexpected branch");
    assert(jump_op==JMP_NONE)
        else $error("unexpected jump");
    assert(sys_op==SYS_NONE)
        else $error("unexpected system op");

    endtask
    
    
    initial begin
    
        

        //           funct7 , funct3 , expected op
        check_r_type(7'b0000000, 3'b000, ALU_ADD);
        check_r_type(7'b0100000, 3'b000, ALU_SUB);
        check_r_type(7'b0000000, 3'b001, ALU_SLL);
        check_r_type(7'b0000000, 3'b010, ALU_SLT);
        check_r_type(7'b0000000, 3'b011, ALU_SLTU);
        check_r_type(7'b0000000, 3'b100, ALU_XOR);
        check_r_type(7'b0000000, 3'b101, ALU_SRL);
        check_r_type(7'b0100000, 3'b101, ALU_SRA);
        check_r_type(7'b0000000, 3'b110, ALU_OR);
        check_r_type(7'b0000000, 3'b111, ALU_AND);
        


        //           imm , funct3 , expected op
        check_i_type(12'd10, 3'b000, ALU_ADD); //ADDI
        check_i_type(-12'd5, 3'b010, ALU_SLT); //SLTI
        check_i_type(-12'd5, 3'b011, ALU_SLTU); //SLTIU
        check_i_type(12'd10, 3'b100, ALU_XOR); //XORI
        check_i_type(12'd10, 3'b110, ALU_OR); //ORI
        check_i_type(12'd10, 3'b111, ALU_AND); //ANDI

        //imm for shifts : last 5 bits are the shift ammount
        check_i_type(12'b0000000_00101, 3'b001, ALU_SLL); //SLLI
        check_i_type(12'b0000000_00101, 3'b101, ALU_SRL); //SRLI
        check_i_type(12'b0100000_00101, 3'b101, ALU_SRA); //SRAI


        //         imm , funct3 , expected size , unsigned
        check_load(12'd8, 3'b000, MEM_BYTE, 1'b0); //LB
        check_load(12'd8, 3'b001, MEM_HALF, 1'b0); //LH
        check_load(12'd8, 3'b010, MEM_WORD, 1'b0); //LW
        check_load(12'd8, 3'b100, MEM_BYTE, 1'b1); //LBU
        check_load(12'd8, 3'b101, MEM_HALF, 1'b1); //LHU


        //           imm , funct3 , expected size
        check_s_type(12'd8, 3'b000, MEM_BYTE); //SB
        check_s_type(12'd8, 3'b001, MEM_HALF); //SH
        check_s_type(12'd8, 3'b010, MEM_WORD); //SW


        //           imm , funct3 , expected branch
        check_b_type(13'd8, 3'b000, BR_EQ); //BEQ
        check_b_type(13'd8, 3'b001, BR_NE); //BNE
        check_b_type(-13'd8, 3'b100, BR_LT); //BLT
        check_b_type(-13'd8, 3'b101, BR_GE); //BGE
        check_b_type(13'd8, 3'b110, BR_LTU); //BLTU
        check_b_type(13'd8, 3'b111, BR_GEU); //BGEU


        //jumps
        check_j_type(21'd16); //JAL
        check_jalr(12'd8); //JALR


        //           imm , opcode , expected ALU operand A source
        check_u_type(20'h12345, 7'b0110111, ALU_SRC_ZERO); //LUI
        check_u_type(20'h12345, 7'b0010111, ALU_SRC_PC); //AUIPC


        //system operations
        check_system(32'h00000073, SYS_ECALL); //ECALL
        check_system(32'h00100073, SYS_EBREAK); //EBREAK
        check_fence(32'h0FF0000F); //FENCE


        //testing if illegal flag goes off when given an illegal instruction
        check_illegal(32'hFFFFFFFF); //invalid opcode
        check_illegal(make_i_type_instr(12'b0100000_00101,5'd1,3'b001,5'd3,7'b0010011)); //invalid SLLI (wrong funct7)
        check_illegal(make_i_type_instr(12'b0000001_00101,5'd1,3'b101,5'd3,7'b0010011)); //invalid right shift (wrong funct7)
        check_illegal(make_i_type_instr(12'd8,5'd1,3'b011,5'd3,7'b0000011)); //invalid LOAD (invalid funct3 = 011)
        check_illegal(make_s_type_instr(12'd8,5'd2,5'd1,3'b011)); //invalid STORE (invalid funct3 = 011)
        check_illegal(make_b_type_instr(13'd8,5'd2,5'd1,3'b010)); //invalid branch (invalid funct3)
        check_illegal(make_i_type_instr(12'd8,5'd1,3'b001,5'd3,7'b1100111)); //invalid JALR (invalid funct3)
        check_illegal(32'h00200073); //invalid system op




        $finish;
    end



endmodule
