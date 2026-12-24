`timescale 1ns / 1ps

//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : riscv_core
// Description : Five-stage pipelined 32-bit RISC-V processor core
//               implementing instruction fetch, decode, execution,
//               memory access and write-back stages.
//               Includes data forwarding, load-use hazard detection,
//               pipeline stalling, branch flushing and exception
//               handling with separate instruction and data interfaces.
//
// Naming convention after introducing pipelines : _d data entering a register (next value)
//                                                 _q data coming out of a register (stored value)
//------------------------------------------------------------------------------

module riscv_core
import riscv_pkg::*;
(
    input  logic       clk_i,
    input  logic       rst_i,
    input  word_t      instr_i,
    input  word_t      mem_rdata_i, //data received from memory

    output word_t      pc_o,
    output logic       illegal_instr_o,
    output logic       misaligned_o,
    output word_t      mem_addr_o,
    output word_t      mem_wdata_o,
    output logic [3:0] byte_enable_o,
    output logic       mem_write_o
);

    //================ PIPELINE REGISTERS ======================

    if_id_t      if_id_d, if_id_q;
    id_ex_t      id_ex_d, id_ex_q;
    ex_mem_t     ex_mem_d, ex_mem_q;
    mem_wb_t     mem_wb_d, mem_wb_q;


    //================ PIPELINE CONTROL SIGNALS ======================

    logic        stall_pc;
    logic        stall_if_id;
    logic        stall_id_ex;
    logic        stall_ex_mem;
    logic        stall_mem_wb;

    
    logic        flush_if_id;
    logic        flush_id_ex;
    logic        flush_ex_mem;
    logic        flush_mem_wb;
    
    
    // Load-use hazard detection
    logic        uses_rs1;
    logic        uses_rs2;
    logic        load_use_hazard;


    //================ INTERNAL SIGNALS ================

    // Instruction Fetch (IF)
    word_t       pc;
    word_t       next_pc;
    word_t       pc_plus4;
    word_t       instr;

    // Instruction Decode (ID) - Register addresses
    reg_addr_t   rs1_addr;
    reg_addr_t   rs2_addr;
    reg_addr_t   rd_addr;

    // Instruction Decode (ID) - ALU control signals
    alu_op_t     alu_op;
    alu_src_a_t  alu_src_a;
    logic        alu_src_imm;

    // Instruction Decode (ID) - Memory control signals
    logic        mem_read;
    logic        mem_write;
    mem_size_t   mem_size;
    logic        mem_unsigned;

    // Instruction Decode (ID) - Write-back control signals
    logic        reg_write;
    wb_sel_t     wb_sel;

    // Instruction Decode (ID) - Branch and jump control signals
    branch_op_t  branch_op;
    jump_op_t    jump_op;

    // Instruction Decode (ID) - System and exception signals
    sys_op_t     sys_op;
    logic        illegal_instr;

    // Register file
    word_t       rs1_data;
    word_t       rs2_data;

    // Immediate generator
    word_t       imm;

    // Execution (EX) - ALU operand multiplexers
    word_t       operand_a;
    word_t       operand_b;
    
    // Execution (EX) - Forwarding control signals
    logic [1:0] forward_a;
    logic [1:0] forward_b;
    
   // Execution (EX) - Forwarded register operands
    word_t  forwarded_rs1; //Updated value of RS1
    word_t  forwarded_rs2; //Updated value of RS2
    word_t  ex_mem_forward_data; //Result available for forwarding from MEM

    // Execution (EX) - ALU outputs
    word_t       alu_result;
    logic        zero;

    // Execution (EX) - Branch unit
    logic        branch_taken;
    word_t       branch_target;
    logic        redirect;

    // Memory Access (MEM) - Load store unit and data memory
    word_t       mem_rdata;  //raw data retrieved from memory
    word_t       mem_wdata;  //data to write into memory
    word_t       load_data;  //extracted and extended load result
    logic [3:0]  byte_enable;
    logic        misaligned;

    // Write Back (WB) - Write-back multiplexer
    word_t       wb_data;

    // Write protection - Register file and data memory
    logic        reg_write_en;
    logic        mem_write_en;

    // Exception handling
    logic        instr_misaligned;
    logic        exception;
    logic        halt;

    // Freeze fetch and decode during a load-use hazard
    // Freeze the entire pipeline during a processor halt
    assign stall_pc     = halt || (load_use_hazard && !redirect);
    assign stall_if_id  = halt || (load_use_hazard && !redirect);
    assign stall_id_ex  = halt;
    assign stall_ex_mem = halt;
    assign stall_mem_wb = halt;

    // Discard incorrectly fetched instructions after a redirect
    assign flush_if_id  = redirect && !halt;
    
    assign flush_id_ex  = (redirect || load_use_hazard) && !halt;

    // Allow older instructions to complete normally
    assign flush_ex_mem = 1'b0;
    assign flush_mem_wb = 1'b0;


    //================ INSTRUCTION FETCH (IF) ================

    // Program counter : stores the current instruction address
    program_counter u_program_counter (
        .clk_i     (clk_i),
        .rst_i     (rst_i),
        .stall_i   (stall_pc),
        .next_pc_i (next_pc),
        .pc_o      (pc)
    );

    assign pc_plus4 = pc + 32'd4; //increment PC by 4 to get the next sequential instruction address
    // assign next_pc=pc_plus4; //temporary assignment until branch and jump logic is implemented

    assign pc_o  = pc;
    assign instr = instr_i;

    // PC logic branches and jumps
    // Determines the next instruction address depending on branches and jumps
    assign next_pc = redirect ? branch_target : pc_plus4;

    // Prepare fetched instruction and associated PC values
    assign if_id_d.pc       = pc;
    assign if_id_d.pc_plus4 = pc_plus4;
    assign if_id_d.instr    = instr;
    assign if_id_d.valid    = 1'b1;

    // IF/ID pipeline register
    if_id_reg u_if_id_reg (
        .clk_i   (clk_i),
        .rst_i   (rst_i),
        .stall_i (stall_if_id),
        .flush_i (flush_if_id),
        .if_id_i (if_id_d),
        .if_id_o (if_id_q)
    );


    //================ INSTRUCTION DECODE (ID) ================

    // Decoder : extracts register addresses and generates control signals from decoding the instruction
    decoder u_decoder (
        .instr_i         (if_id_q.instr),
        .rs1_addr_o      (rs1_addr),
        .rs2_addr_o      (rs2_addr),
        .rd_addr_o       (rd_addr),
        .alu_op_o        (alu_op),
        .alu_src_imm_o   (alu_src_imm),
        .alu_src_a_o     (alu_src_a),
        .reg_write_o     (reg_write),
        .mem_read_o      (mem_read),
        .mem_write_o     (mem_write),
        .mem_size_o      (mem_size),
        .mem_unsigned_o  (mem_unsigned),
        .wb_sel_o        (wb_sel),
        .branch_op_o     (branch_op),
        .jump_op_o       (jump_op),
        .sys_op_o        (sys_op),
        .illegal_instr_o (illegal_instr)
    );
    
    
    // Determine which source registers are actually used by the decoded instruction to prevent false data hazards
    always_comb begin
        case(if_id_q.instr[6:0])
            OPCODE_OP,OPCODE_STORE,OPCODE_BRANCH : begin  
                uses_rs1=1;
                uses_rs2=1;
            end 
            OPCODE_OP_IMM, OPCODE_LOAD, OPCODE_JALR: begin
                uses_rs1=1;
                uses_rs2=0;
            end
                
            default : begin 
                uses_rs1=0;
                uses_rs2=0;
            end
        endcase
    end
    
    // Hazard detection unit : detects load-use dependencies between instructions in the ID and EX stages
     hazard_detection_unit u_hazard_detection_unit (
        .if_id_valid_i     (if_id_q.valid),
        .rs1_addr_i        (rs1_addr),
        .rs2_addr_i        (rs2_addr),
        .uses_rs1_i        (uses_rs1),
        .uses_rs2_i        (uses_rs2),
        .id_ex_valid_i     (id_ex_q.valid),
        .id_ex_mem_read_i  (id_ex_q.mem_read),
        .id_ex_rd_addr_i   (id_ex_q.rd_addr),
        .load_use_hazard_o (load_use_hazard)
     );
        
    // Register file : reads source registers and writes back execution results
    register_file u_register_file (
        .clk_i      (clk_i),
        .we_i       (reg_write_en),
        .rs1_addr_i (rs1_addr),
        .rs2_addr_i (rs2_addr),
        .rd_addr_i  (mem_wb_q.rd_addr),
        .rd_data_i  (wb_data),
        .rs1_data_o (rs1_data),
        .rs2_data_o (rs2_data)
    );

    // Immediate generator : extracts and extends the immediate value
    immediate_generator u_immediate_generator (
        .instr_i (if_id_q.instr),
        .imm_o   (imm)
    );

    // Prepare decoded instruction, register operands and control signals for the ID/EX register
    assign id_ex_d.pc       = if_id_q.pc;
    assign id_ex_d.pc_plus4 = if_id_q.pc_plus4;
    assign id_ex_d.imm      = imm;
    assign id_ex_d.valid    = if_id_q.valid;
    //WB-to-ID bypass : handle simultaneous register writes and reads
    assign id_ex_d.rs1_data = (reg_write_en &&
                           (mem_wb_q.rd_addr != 5'd0) &&
                           (mem_wb_q.rd_addr == rs1_addr))
                           ? wb_data : rs1_data;
    assign id_ex_d.rs2_data =(reg_write_en &&
                           (mem_wb_q.rd_addr != 5'd0) &&
                           (mem_wb_q.rd_addr == rs2_addr))
                           ? wb_data : rs2_data;
    assign id_ex_d.rs1_addr = rs1_addr;
    assign id_ex_d.rs2_addr = rs2_addr;
    assign id_ex_d.rd_addr  = rd_addr;

    assign id_ex_d.alu_op      = alu_op;
    assign id_ex_d.alu_src_a   = alu_src_a;
    assign id_ex_d.alu_src_imm = alu_src_imm;
    assign id_ex_d.branch_op   = branch_op;
    assign id_ex_d.jump_op     = jump_op;

    assign id_ex_d.mem_read     = mem_read;
    assign id_ex_d.mem_write    = mem_write;
    assign id_ex_d.mem_size     = mem_size;
    assign id_ex_d.mem_unsigned = mem_unsigned;

    assign id_ex_d.reg_write = reg_write;
    assign id_ex_d.wb_sel    = wb_sel;

    assign id_ex_d.illegal_instr = illegal_instr;
    assign id_ex_d.sys_op        = sys_op;

    id_ex_reg u_id_ex_reg (
        .clk_i   (clk_i),
        .rst_i   (rst_i),
        .stall_i (stall_id_ex),
        .flush_i (flush_id_ex),
        .id_ex_i (id_ex_d),
        .id_ex_o (id_ex_q)
    );


    //================ EXECUTION (EX) ================
    
    // Forwarding unit : detects data dependencies and selects the most recent available register values
    
    forwarding_unit u_forwarding_unit (
        // ID/EX source registers
        .rs1_addr_i  (id_ex_q.rs1_addr),
        .rs2_addr_i  (id_ex_q.rs2_addr),

        // EX/MEM destination register and control signals
        .ex_mem_rd_addr_i   (ex_mem_q.rd_addr),
        .ex_mem_reg_write_i (ex_mem_q.reg_write),
        .ex_mem_valid_i     (ex_mem_q.valid),
        .ex_mem_mem_read_i  (ex_mem_q.mem_read),

        // MEM/WB destination register and control signals
        .mem_wb_rd_addr_i   (mem_wb_q.rd_addr),
        .mem_wb_reg_write_i (mem_wb_q.reg_write),
        .mem_wb_valid_i     (mem_wb_q.valid),

        // Forwarding selection signals
        .forward_a_o        (forward_a),
        .forward_b_o        (forward_b)
    );
    
    
    // EX/MEM forwarding data : select ALU result or return address
    assign ex_mem_forward_data = (ex_mem_q.wb_sel == WB_PC4)? ex_mem_q.pc_plus4 : ex_mem_q.alu_result;
    
    // Forwarding multiplexers : select the correct register operands befure Execution
    always_comb begin
        case(forward_a)
            2'b00 : forwarded_rs1=id_ex_q.rs1_data;
            2'b01 : forwarded_rs1=wb_data;
            2'b10 : forwarded_rs1=ex_mem_forward_data;
            default : forwarded_rs1=id_ex_q.rs1_data;
         endcase
         
         
         case(forward_b)
            2'b00 : forwarded_rs2=id_ex_q.rs2_data;
            2'b01 : forwarded_rs2=wb_data;
            2'b10 : forwarded_rs2=ex_mem_forward_data;
            default : forwarded_rs2=id_ex_q.rs2_data;
         endcase
    end

    // Operand A multiplexer
    always_comb begin
        case (id_ex_q.alu_src_a)
            ALU_SRC_RS1  : operand_a = forwarded_rs1;
            ALU_SRC_PC   : operand_a = id_ex_q.pc;
            ALU_SRC_ZERO : operand_a = '0;
            default      : operand_a = '0;
        endcase
    end

    // Operand B
    assign operand_b = (id_ex_q.alu_src_imm) ? id_ex_q.imm : forwarded_rs2;

    // ALU : performs arithmetic and logical operations
    alu u_alu (
        .operand_a_i (operand_a),
        .operand_b_i (operand_b),
        .alu_op_i    (id_ex_q.alu_op),
        .result_o    (alu_result),
        .zero_o      (zero)
    );

    // Branch unit : compares register values to determine if the branch is taken
    branch_unit u_branch_unit (
        .operand_a_i    (forwarded_rs1),
        .operand_b_i    (forwarded_rs2),
        .branch_op_i    (id_ex_q.branch_op),
        .branch_taken_o (branch_taken)
    );

    // Branch target calculation
    always_comb begin
        case (id_ex_q.jump_op)
            JMP_JAL  : branch_target = id_ex_q.pc + id_ex_q.imm;
            JMP_JALR : branch_target = {alu_result[31:1], 1'b0};
            JMP_NONE : branch_target = id_ex_q.pc + id_ex_q.imm;
            default  : branch_target = '0;
        endcase
    end

    assign redirect = (id_ex_q.valid &&
                      ((id_ex_q.jump_op == JMP_JAL)  ||
                       (id_ex_q.jump_op == JMP_JALR) ||
                       branch_taken));

    // Prepare execution results, store data and control signals for the EX/MEM register
    assign ex_mem_d.pc       = id_ex_q.pc;
    assign ex_mem_d.pc_plus4 = id_ex_q.pc_plus4;
    assign ex_mem_d.valid    = id_ex_q.valid;

    assign ex_mem_d.alu_result = alu_result;
    assign ex_mem_d.store_data = forwarded_rs2;
    assign ex_mem_d.rd_addr    = id_ex_q.rd_addr;

    assign ex_mem_d.mem_read     = id_ex_q.mem_read;
    assign ex_mem_d.mem_write    = id_ex_q.mem_write;
    assign ex_mem_d.mem_size     = id_ex_q.mem_size;
    assign ex_mem_d.mem_unsigned = id_ex_q.mem_unsigned;

    assign ex_mem_d.reg_write = id_ex_q.reg_write;
    assign ex_mem_d.wb_sel    = id_ex_q.wb_sel;

    assign ex_mem_d.illegal_instr    = id_ex_q.illegal_instr;
    assign ex_mem_d.instr_misaligned = instr_misaligned;
    assign ex_mem_d.sys_op           = id_ex_q.sys_op;

    ex_mem_reg u_ex_mem_reg (
        .clk_i    (clk_i),
        .rst_i    (rst_i),
        .stall_i  (stall_ex_mem),
        .flush_i  (flush_ex_mem),
        .ex_mem_i (ex_mem_d),
        .ex_mem_o (ex_mem_q)
    );


    //================ MEMORY ACCESS (MEM) ================

    // Load store unit : handles memory alignment, byte selection and sign or zero extension
    load_store_unit u_load_store_unit (
        .addr_i         (ex_mem_q.alu_result),
        .store_data_i   (ex_mem_q.store_data),
        .mem_rdata_i    (mem_rdata),
        .mem_read_i     (ex_mem_q.mem_read && ex_mem_q.valid),
        .mem_write_i    (ex_mem_q.mem_write && ex_mem_q.valid),
        .mem_size_i     (ex_mem_q.mem_size),
        .mem_unsigned_i (ex_mem_q.mem_unsigned),
        .load_data_o    (load_data),
        .mem_wdata_o    (mem_wdata),
        .byte_enable_o  (byte_enable),
        .misaligned_o   (misaligned)
    );

    // Data memory interface : connects the core to external data memory
    assign mem_addr_o    = ex_mem_q.alu_result;
    assign mem_wdata_o   = mem_wdata;
    assign byte_enable_o = byte_enable;
    assign mem_write_o   = mem_write_en;
    assign mem_rdata     = mem_rdata_i;

    // Prepare memory results and control signals for the MEM/WB register
    assign mem_wb_d.pc       = ex_mem_q.pc;
    assign mem_wb_d.pc_plus4 = ex_mem_q.pc_plus4;
    assign mem_wb_d.valid    = ex_mem_q.valid;

    assign mem_wb_d.alu_result = ex_mem_q.alu_result;
    assign mem_wb_d.load_data  = load_data;
    assign mem_wb_d.rd_addr    = ex_mem_q.rd_addr;

    assign mem_wb_d.reg_write = ex_mem_q.reg_write;
    assign mem_wb_d.wb_sel    = ex_mem_q.wb_sel;

    assign mem_wb_d.illegal_instr    = ex_mem_q.illegal_instr;
    assign mem_wb_d.instr_misaligned = ex_mem_q.instr_misaligned;
    assign mem_wb_d.misaligned       = misaligned;
    assign mem_wb_d.sys_op           = ex_mem_q.sys_op;

    mem_wb_reg u_mem_wb_reg (
        .clk_i    (clk_i),
        .rst_i    (rst_i),
        .stall_i  (stall_mem_wb),
        .flush_i  (flush_mem_wb),
        .mem_wb_i (mem_wb_d),
        .mem_wb_o (mem_wb_q)
    );


    //================ WRITE BACK (WB) ================

    // Write-back multiplexer : selects the data to write into the destination register
    always_comb begin
        case (mem_wb_q.wb_sel)
            WB_ALU  : wb_data = mem_wb_q.alu_result;
            WB_MEM  : wb_data = mem_wb_q.load_data;
            WB_PC4  : wb_data = mem_wb_q.pc_plus4;
            default : wb_data = '0;
        endcase
    end

    // Now we implement protection during reset or misaligned access
    assign reg_write_en = mem_wb_q.reg_write &&
                          mem_wb_q.valid     &&
                          !rst_i             &&
                          !halt;

    assign mem_write_en = ex_mem_q.mem_write &&
                          ex_mem_q.valid     &&
                          !rst_i             &&
                          !halt              &&
                          !misaligned;

    // Now we update previous connections : in register file : we_i -> reg_write_en
    //                                      in data_memory : mem_write_i -> mem_write_en


    //================ EXCEPTION HANDLING ================
    
    assign instr_misaligned =(redirect && branch_target[1:0]!=2'b00);
    
    // Exception detection : evaluate exceptions in the WB stage
    // to allow older instructions to complete
    assign exception = mem_wb_q.valid && ( 
                       mem_wb_q.illegal_instr         ||
                       mem_wb_q.misaligned            ||
                       mem_wb_q.instr_misaligned      ||
                      (mem_wb_q.sys_op == SYS_ECALL)  ||
                      (mem_wb_q.sys_op == SYS_EBREAK));

    assign halt = exception;
    
    assign illegal_instr_o = mem_wb_q.valid && mem_wb_q.illegal_instr;
    assign misaligned_o    = mem_wb_q.valid && (mem_wb_q.misaligned || mem_wb_q.instr_misaligned);

endmodule