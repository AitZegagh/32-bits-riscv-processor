`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : decoder
// Description : Combinational RV32I instruction decoder responsible for
//               register address extraction, datapath control, ALU operation
//               selection, memory control and illegal instruction detection.
//------------------------------------------------------------------------------


module decoder
import riscv_pkg::*;
(
    input word_t instr_i,
    output reg_addr_t rs1_addr_o,
    output reg_addr_t rs2_addr_o,
    output reg_addr_t rd_addr_o,
    output alu_op_t alu_op_o,
    output logic reg_write_o,
    output logic illegal_instr_o,
    output logic alu_src_imm_o, // ALU second operand, if 0-> from register if 1-> immediate value
    output logic mem_read_o, 
    output logic mem_write_o,
    output mem_size_t mem_size_o,//byte, half or word
    output logic mem_unsigned_o, //for zero and sign extensions
    output wb_sel_t wb_sel_o, // write-back : what should i write into the register : WB_ALU : ALU results || WB_MEM : Memory data (LOAD instr) || WB_PC4 : PC+4 (for JAL and JALR)
    output branch_op_t branch_op_o,
    output jump_op_t jump_op_o,
    output alu_src_a_t alu_src_a_o, //operand A choice : default is register
    output sys_op_t sys_op_o //Ecallor Ebreak
  
    );
    
    logic[6:0] opcode;
    logic[2:0] funct3;
    logic[6:0] funct7;
    
    assign opcode = instr_i[6:0];
    assign rd_addr_o= instr_i[11:7];
    assign funct3= instr_i[14:12];
    assign rs1_addr_o = instr_i[19:15];
    assign rs2_addr_o = instr_i[24:20];
    assign funct7 = instr_i[31:25];
    
    always_comb begin
        //default values :
        alu_op_o=ALU_ADD; 
        alu_src_imm_o = 1'b0;
        illegal_instr_o= 1'b1;
        reg_write_o = 1'b0;
        mem_read_o = 1'b0;
        mem_write_o =1'b0;
        mem_size_o = MEM_WORD;
        mem_unsigned_o=1'b0;
        wb_sel_o=WB_ALU;
        branch_op_o=BR_NONE;
        jump_op_o = JMP_NONE;
        alu_src_a_o=ALU_SRC_RS1;
        sys_op_o=SYS_NONE;
        
        
        case(opcode)
        
            OPCODE_OP: begin
                illegal_instr_o=1'b0;
                case({funct7,funct3})
                    10'b0000000_000 : alu_op_o=ALU_ADD;
                    10'b0100000_000 : alu_op_o=ALU_SUB;
                    10'b0000000_001 : alu_op_o=ALU_SLL;
                    10'b0000000_010 : alu_op_o=ALU_SLT;
                    10'b0000000_011 : alu_op_o=ALU_SLTU;
                    10'b0000000_100 : alu_op_o=ALU_XOR;
                    10'b0000000_101 : alu_op_o=ALU_SRL;
                    10'b0100000_101 : alu_op_o=ALU_SRA;
                    10'b0000000_110 : alu_op_o=ALU_OR;
                    10'b0000000_111 : alu_op_o=ALU_AND;
                    
                    default : illegal_instr_o=1'b1;
                endcase
                
                reg_write_o=!illegal_instr_o;
            end
                
            OPCODE_OP_IMM : begin
                alu_src_imm_o = 1'b1;
                illegal_instr_o=1'b0;
                
                case(funct3)
                    3'b000 : alu_op_o = ALU_ADD;
                    3'b010 : alu_op_o = ALU_SLT;
                    3'b011 : alu_op_o = ALU_SLTU;
                    3'b100 : alu_op_o = ALU_XOR;
                    3'b110 : alu_op_o = ALU_OR;
                    3'b111 : alu_op_o = ALU_AND;
                    
                    3'b001 : begin
                        if(funct7==7'b0000000)
                            alu_op_o=ALU_SLL;
                        else
                            illegal_instr_o=1'b1;
                    end
                    
                    3'b101 : begin
                        case(funct7) 
                            7'b0000000 : alu_op_o=ALU_SRL;
                            7'b0100000 : alu_op_o=ALU_SRA;
                            default : illegal_instr_o=1'b1;
                         endcase
                    end
                    
                    default : illegal_instr_o=1'b1;
                 endcase
                
                 reg_write_o=!illegal_instr_o;
                
              end
             
          
            OPCODE_LOAD : begin //reads from memory and writes in regiser
                alu_op_o=ALU_ADD;
                alu_src_imm_o=1'b1;
                illegal_instr_o=1'b0;
                wb_sel_o= WB_MEM; 
                case(funct3)
                    3'b000 : mem_size_o=MEM_BYTE; //LB
                    3'b001 : mem_size_o=MEM_HALF; //LH
                    3'b010 : mem_size_o=MEM_WORD; //LW
                    3'b100 : begin
                        mem_size_o=MEM_BYTE;
                        mem_unsigned_o=1'b1;
                    end
                    
                    3'b101 : begin
                        mem_size_o=MEM_HALF;
                        mem_unsigned_o=1'b1;
                    end
                    
                    default : illegal_instr_o=1'b1;
                endcase
                
                mem_read_o=!illegal_instr_o;
                reg_write_o=!illegal_instr_o;
                    
            end
            
            
            OPCODE_STORE : begin
                alu_op_o=ALU_ADD;
                alu_src_imm_o=1'b1;
                illegal_instr_o=1'b0;
                case(funct3) 
                    3'b000 : mem_size_o=MEM_BYTE;
                    3'b001 : mem_size_o=MEM_HALF;
                    3'b010 : mem_size_o=MEM_WORD;
                    default : illegal_instr_o=1'b1;
                endcase
                
                mem_write_o=!illegal_instr_o;
                
                
            end
            OPCODE_BRANCH: begin
                illegal_instr_o=1'b0;
                case(funct3)
                    3'b000 : branch_op_o=BR_EQ;
                    3'b001 : branch_op_o=BR_NE;
                    3'b100 : branch_op_o=BR_LT;
                    3'b101 : branch_op_o=BR_GE;
                    3'b110 : branch_op_o=BR_LTU;
                    3'b111 : branch_op_o=BR_GEU;
                    default : illegal_instr_o=1'b1;
                endcase
            end
            //by convention x1 stores the return adress
            OPCODE_JAL: begin
                illegal_instr_o=1'b0;
                jump_op_o=JMP_JAL;
                wb_sel_o=WB_PC4;
                reg_write_o=1'b1;

            end
            OPCODE_JALR: begin
                if(funct3==3'b000) begin
                    illegal_instr_o=1'b0;
                    jump_op_o=JMP_JALR;
                    wb_sel_o=WB_PC4;
                    reg_write_o=1'b1;
                    alu_op_o=ALU_ADD;
                    alu_src_imm_o=1'b1;
                end
            end
            
            OPCODE_LUI: begin
                illegal_instr_o=1'b0;
                alu_op_o=ALU_ADD;
                alu_src_imm_o=1'b1;
                reg_write_o=1'b1;
                alu_src_a_o = ALU_SRC_ZERO;
                wb_sel_o = WB_ALU;      
            end
            
            OPCODE_AUIPC: begin
                illegal_instr_o=1'b0;
                alu_op_o=ALU_ADD;
                alu_src_imm_o=1'b1;
                reg_write_o=1'b1;
                alu_src_a_o = ALU_SRC_PC;
                wb_sel_o = WB_ALU; 
            end
            
            
            OPCODE_MISC_MEM: begin 
                if(funct3==3'b000) begin
                    illegal_instr_o=1'b0; //FENCE
                end
            end
            
            
            OPCODE_SYSTEM: begin
                case(instr_i)
                    32'h00000073 : begin //ECALL
                        sys_op_o=SYS_ECALL;
                        illegal_instr_o=1'b0;
                    end
                    
                    32'h00100073 : begin //EBREAK
                        sys_op_o=SYS_EBREAK;
                        illegal_instr_o=1'b0;
                    end
                    default : illegal_instr_o=1'b1;
                endcase
            end
          
            default: illegal_instr_o = 1'b1;
                    
        endcase            
    end                
                    
                     
                    
                    
endmodule
