`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Package     : riscv_pkg
// Description : Shared architectural constants, data types, register
//               definitions, instruction opcodes, enumerated control signals
//               and packed pipeline structures used throughout the processor
//               and its verification environment.
//------------------------------------------------------------------------------


package riscv_pkg;

    localparam int XLEN =32;
    localparam int REG_COUNT=32;
    localparam int REG_ADDR_WIDTH=5;
    
    
    typedef logic [XLEN-1:0] word_t;
    typedef logic [REG_ADDR_WIDTH-1:0] reg_addr_t;
    typedef enum logic [3:0]{
        ALU_ADD= 4'b0000,
        ALU_SUB= 4'b0001,
        ALU_AND= 4'b0010,
        ALU_OR=  4'b0011,
        ALU_XOR= 4'b0100,
        ALU_SLL= 4'b0101,
        ALU_SRL= 4'b0110,
        ALU_SRA= 4'b0111,
        ALU_SLT= 4'b1000,
        ALU_SLTU=4'b1001
    }alu_op_t;
    
    typedef enum logic [1:0]{
        MEM_BYTE=2'b00, //byte : 8 bits
        MEM_HALF=2'b01, //half word : 16 bits
        MEM_WORD=2'b10 //word : 32 bits
    }mem_size_t;    
    
    // Write back source selection
    typedef enum logic [1:0]{
        WB_ALU= 2'b00,
        WB_MEM= 2'b01,
        WB_PC4= 2'b10
    }wb_sel_t;
    
    // Branch operations
    typedef enum logic [2:0] {
        BR_NONE= 3'b000,
        BR_EQ=   3'b001,
        BR_NE=   3'b010,
        BR_LT=   3'b011,
        BR_GE =  3'b100,
        BR_LTU=  3'b101,
        BR_GEU=  3'b110
    }branch_op_t;
    
    // Jump operations
    typedef enum logic [1:0] {
        JMP_NONE = 2'b00,
        JMP_JAL =  2'b01,
        JMP_JALR = 2'b10
    } jump_op_t;
    
    // ALU first operand selection
    typedef enum logic [1:0]{
        ALU_SRC_RS1= 2'b00, //default
        ALU_SRC_PC = 2'b01, //for AUIPC
        ALU_SRC_ZERO= 2'b10  //for LUI : Set operand A to zero so the ALU passes the immediate unchanged
    } alu_src_a_t;
    
    // System operations
    typedef enum logic [1:0] {
        SYS_NONE = 2'b00,
        SYS_ECALL = 2'b01,
        SYS_EBREAK = 2'b10
    } sys_op_t;
    
    
    typedef struct packed {
        word_t pc;
        word_t pc_plus4;
        word_t instr;
        logic valid;
     }if_id_t;
     
     
     typedef struct packed{
     //Instruction information
        word_t pc;
        word_t pc_plus4;
        word_t imm;
        logic valid;
        
        //Register information
        word_t rs1_data;
        word_t rs2_data;
        // Forwarding selections computed during instruction decode
        logic [1:0] forward_a;
        logic [1:0] forward_b;
        reg_addr_t rd_addr;     
        
        //Execution control
        alu_op_t alu_op;
        alu_src_a_t alu_src_a;
        logic alu_src_imm;
        branch_op_t branch_op;
        jump_op_t jump_op;
        
        //Memory control
        logic mem_read;
        logic mem_write;
        mem_size_t mem_size;
        logic mem_unsigned;
        
        //Write-back control
        logic reg_write;
        wb_sel_t wb_sel;
        
        //Exception handling
        logic illegal_instr;
        sys_op_t sys_op;
        
        }id_ex_t;
        
        
        
        typedef struct packed{
            word_t pc;
            word_t pc_plus4;
            logic valid;
            
            
            word_t alu_result;
            word_t store_data;
            reg_addr_t rd_addr;
            
            
            logic mem_read;
            logic mem_write;
            mem_size_t mem_size;
            logic mem_unsigned;
            
            
            logic reg_write;
            wb_sel_t wb_sel;
            
            
            logic illegal_instr;
            logic instr_misaligned;
            sys_op_t sys_op;
        }ex_mem_t;
        
        
        
        typedef struct packed{
            word_t pc;
            word_t pc_plus4;
            logic valid;
            
            
            word_t alu_result;
            word_t load_data;
            reg_addr_t rd_addr;
            
            logic reg_write;
            wb_sel_t wb_sel;
            
            
            logic illegal_instr;
            logic instr_misaligned;
            logic misaligned;
            sys_op_t sys_op;
            
        }mem_wb_t;
          
                      
    
   
    localparam logic [6:0] OPCODE_OP =7'b0110011;   //register to register operations (ex : ADD)
    localparam logic [6:0] OPCODE_OP_IMM=7'b0010011; //register immediate operations (ex : ADDI)
    localparam logic [6:0] OPCODE_LOAD=7'b0000011; 
    localparam logic [6:0] OPCODE_STORE=7'b0100011;
    localparam logic [6:0] OPCODE_BRANCH=7'b1100011;
    localparam logic [6:0] OPCODE_JAL = 7'b1101111; //jump and link
    localparam logic [6:0] OPCODE_JALR=7'b1100111; //jump and link register
    localparam logic [6:0] OPCODE_LUI=7'b0110111; //load upper immediate
    localparam logic [6:0] OPCODE_AUIPC =7'b0010111; //add upper immediate to PC
    localparam logic [6:0] OPCODE_MISC_MEM = 7'b0001111; // FENCE
    localparam logic [6:0] OPCODE_SYSTEM   = 7'b1110011; // ECALL, EBREAK
    
    
    
    
endpackage;