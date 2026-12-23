`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : riscv_core
// Description : Single-cycle 32-bit RISC-V processor core implementing
//               instruction fetch, decode, execution, memory access and
//               write-back with separate instruction and data interfaces.
//               Includes branch and jump control, illegal instruction
//               detection and misaligned access protection.
//------------------------------------------------------------------------------


module riscv_core
import riscv_pkg::*;
(   
    input logic clk_i,
    input logic rst_i,
    input word_t instr_i,
    input word_t mem_rdata_i, //data received from memory
    
    output word_t pc_o,
    output logic illegal_instr_o,
    output logic misaligned_o,
    output word_t mem_addr_o,
    output word_t mem_wdata_o,
    output logic[3:0] byte_enable_o,
    output logic mem_write_o
);
                //================ INTERNAL SIGNALS ================

    //Instruction Fetch (IF)
    word_t pc;
    word_t next_pc;
    word_t pc_plus4;
    word_t instr;

    //Instruction Decode (ID) - Register addresses
    reg_addr_t rs1_addr;
    reg_addr_t rs2_addr;
    reg_addr_t rd_addr;

    //Instruction Decode (ID) - ALU control signals
    alu_op_t alu_op;
    alu_src_a_t alu_src_a;
    logic alu_src_imm;

    //Instruction Decode (ID) - Memory control signals
    logic mem_read;
    logic mem_write;
    mem_size_t mem_size;
    logic mem_unsigned;

    //Instruction Decode (ID) - Write-back control signals
    logic reg_write;
    wb_sel_t wb_sel;

    //Instruction Decode (ID) - Branch and jump control signals
    branch_op_t branch_op;
    jump_op_t jump_op;

    //Instruction Decode (ID) - System and exception signals
    sys_op_t sys_op;
    logic illegal_instr;

    //Register file
    word_t rs1_data;
    word_t rs2_data;

    //Immediate generator
    word_t imm;

    //Execution (EX) - ALU operand multiplexers
    word_t operand_a;
    word_t operand_b;

    //Execution (EX) - ALU outputs
    word_t alu_result;
    logic zero;

    //Execution (EX) - Branch unit
    logic branch_taken;

    //Memory Access (MEM) - Load store unit and data memory
    word_t mem_rdata;  //raw data retrieved from memory
    word_t mem_wdata;  //data to write into memory
    word_t load_data;  //extracted and extended load result
    logic[3:0] byte_enable;
    logic misaligned;

    //Write Back (WB) - Write-back multiplexer
    word_t wb_data;

    //Write protection - Register file and data memory
    logic reg_write_en;
    logic mem_write_en;
    
    //exception handling
    logic instr_misaligned;
    logic exception;
    logic halt;


                //================ INSTRUCTION FETCH (IF) ================
    
     //program counter : stores the current instruction address
    program_counter u_program_counter (
        .clk_i(clk_i),
        .rst_i(rst_i),
        .stall_i(halt),
        .next_pc_i(next_pc),
        .pc_o(pc)
    );
    
     
    
    assign pc_plus4=pc+32'd4;   //increment PC by 4 to get the next sequential instruction address
    //assign next_pc=pc_plus4; //temporary assignment until branch and jump logic is implemented

    assign pc_o=pc;
    assign instr=instr_i;
        
        
                    //================ INSTRUCTION DECODE (ID) ================
                    
    //decoder : extracts register addresses and generates control signals from decoding the instruction
     decoder u_decoder(
        .instr_i(instr),
        .rs1_addr_o(rs1_addr),
        .rs2_addr_o(rs2_addr),
        .rd_addr_o(rd_addr),
        .alu_op_o(alu_op),
        .alu_src_imm_o(alu_src_imm),
        .alu_src_a_o(alu_src_a),
        .reg_write_o(reg_write),
        .mem_read_o(mem_read),
        .mem_write_o(mem_write),
        .mem_size_o(mem_size),
        .mem_unsigned_o(mem_unsigned),
        .wb_sel_o(wb_sel),
        .branch_op_o(branch_op),
        .jump_op_o(jump_op),
        .sys_op_o(sys_op),
        .illegal_instr_o(illegal_instr)
    );
    
    
    assign illegal_instr_o=illegal_instr;
    
    //register file : reads source registers and writes back execution results
    
    register_file u_register_file(
        .clk_i(clk_i),
        .we_i(reg_write_en),
        .rs1_addr_i(rs1_addr),
        .rs2_addr_i(rs2_addr),
        .rd_addr_i(rd_addr),
        .rd_data_i(wb_data),
        .rs1_data_o(rs1_data),
        .rs2_data_o(rs2_data)
    );
    
    //immediate generator : extracts and extends the immediate value
    
    immediate_generator u_immediate_generator(
        .instr_i(instr),
        .imm_o(imm)
        
    );
    
    
                        //================ EXECUTION (EX) ================
    
    //Operand A multiplexer
    
    always_comb begin
        case(alu_src_a) 
            ALU_SRC_RS1 : operand_a=rs1_data;
            ALU_SRC_PC : operand_a=pc;
            ALU_SRC_ZERO : operand_a='0;
            default : operand_a='0;
        endcase
        
    end
    
    
    //Operand B
    
    assign operand_b=(alu_src_imm)? imm : rs2_data;
    
    //ALU : performs arithmetic and logical operations
    alu u_alu(
    .operand_a_i(operand_a),
    .operand_b_i(operand_b),
    .alu_op_i(alu_op),
    .result_o(alu_result),
    .zero_o(zero)
    );
    
    
    //branch unit : compares register values to determine if the branch is taken
    
    branch_unit u_branch_unit(
    .operand_a_i(rs1_data),
    .operand_b_i(rs2_data),
    .branch_op_i(branch_op),
    .branch_taken_o(branch_taken)
    );
    
    
    
                //================ MEMORY ACCESS (MEM) ================
                
    //load store unit : handles memory alignment, byte selection and sign or zero extension
    load_store_unit u_load_store_unit(
    .addr_i(alu_result),
    .store_data_i(rs2_data),
    .mem_rdata_i(mem_rdata),
    .mem_read_i(mem_read),
    .mem_write_i(mem_write),
    .mem_size_i(mem_size),
    .mem_unsigned_i(mem_unsigned),
    .load_data_o(load_data),
    .mem_wdata_o(mem_wdata),
    .byte_enable_o(byte_enable),
    .misaligned_o(misaligned)
    );      
    
    //data memory interface : connects the core to external data memory
    assign mem_addr_o=alu_result;
    assign mem_wdata_o=mem_wdata;
    assign byte_enable_o=byte_enable;
    assign mem_write_o=mem_write_en;
    assign mem_rdata=mem_rdata_i;
    
    assign misaligned_o=misaligned || instr_misaligned;
            
    
                    //================ WRITE BACK (WB) ================
    //write-back multiplexer : selects the data to write into the destination register                
    always_comb begin
        case(wb_sel)
            WB_ALU : wb_data=alu_result;
            WB_MEM : wb_data=load_data;
            WB_PC4 : wb_data=pc_plus4;
            default : wb_data='0;
        endcase
     end
     
     //now we implement protection during reset or misaligned access
     
     assign reg_write_en=reg_write && !rst_i && !halt;
     assign mem_write_en=mem_write && !rst_i && !halt;
     
     //now we update previous connections : in register file : we_i -> reg_write_en
     //                                     in data_memory : mem_write_i -> mem_write_en
     
     
     //PC logic branches and jumps
     //determines the next instruction address depending on branches and jumps
     always_comb begin
        case(jump_op)
            JMP_JAL : next_pc=pc+imm;
            JMP_JALR : next_pc=(alu_result & 32'hFFFFFFFE); //clear bit 0 by masking
            JMP_NONE : if(branch_taken) begin
                         next_pc=pc+imm;
                       end
                       else begin
                        next_pc=pc_plus4;
                       end 
            
            default : next_pc=pc_plus4;
        endcase
     end
     
     
                    //================ EXCEPTION HANDLING ================
     assign instr_misaligned = (next_pc[1:0]!=2'b00);
     assign exception = illegal_instr || misaligned || instr_misaligned ||(sys_op==SYS_ECALL) || (sys_op==SYS_EBREAK);
     assign halt=exception;
     
     
     
endmodule