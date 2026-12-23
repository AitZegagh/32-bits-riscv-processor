`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : immediate_generator
// Description : Combinational immediate generator that extracts and
//               reconstructs 32-bit immediate values from I-type, S-type,
//               B-type, U-type and J-type instruction formats.
//------------------------------------------------------------------------------


module immediate_generator
import riscv_pkg::*;
(
    input word_t instr_i,
    output word_t imm_o
 );
 
 logic[6:0] opcode;
 assign opcode=instr_i[6:0];
 
 
 
 always_comb begin
    imm_o='0;
    
    case(opcode) 
        OPCODE_OP_IMM,OPCODE_LOAD,OPCODE_JALR:begin  //I-TYPE
            imm_o={{20{instr_i[31]}},instr_i[31:20]};   //sign extension to have 32bit output
        end
        
        OPCODE_STORE : begin   //S-TYPE
            imm_o={{20{instr_i[31]}},instr_i[31:25],instr_i[11:7]};
        end    
        
        OPCODE_BRANCH : begin   //B-TYPE
            imm_o={{19{instr_i[31]}},instr_i[31],instr_i[7],instr_i[30:25],instr_i[11:8],1'b0};
        end
        
        OPCODE_LUI,OPCODE_AUIPC : begin  //U-TYPE
            imm_o={instr_i[31:12],12'b0};
        end
        
        OPCODE_JAL: begin   //J-TYPE
            imm_o={{11{instr_i[31]}},instr_i[31],instr_i[19:12],instr_i[20],instr_i[30:21],1'b0};
        end
        
        default : imm_o='0;
    endcase
 end   

endmodule
