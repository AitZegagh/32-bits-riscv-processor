`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_riscv_core
// Description : Self-checking integration testbench for the five-stage
//               pipelined RISC-V processor and its instruction and data
//               memories. Covers the RV32I instructions, forwarding, load-use
//               stalls, flushes, exceptions and reset, with concurrent
//               assertions active during every test.
//------------------------------------------------------------------------------


module tb_riscv_core;
import riscv_pkg::*;
import tb_pkg::*;
    //inputs
    logic clk=1'b0;
    logic rst;
    
    //outputs
    word_t pc;
    word_t instr;
    logic illegal_instr;
    logic misaligned;
    
    
    riscv_soc UUT(
    .clk_i(clk),
    .rst_i(rst),
    .pc_o(pc),
    .instr_o(instr),
    .illegal_instr_o(illegal_instr),
    .misaligned_o(misaligned)
    );
    
    
    //================ PIPELINE MONITOR ================

    // Instruction in WB : the only one allowed to stop the processor
    word_t   wb_pc;
    word_t   wb_instr;
    logic    wb_valid;
    sys_op_t wb_sys_op;
    logic    wb_misaligned;
    logic    wb_instr_misaligned;

    assign wb_pc               = UUT.u_riscv_core.mem_wb_q.pc;
    assign wb_instr            = UUT.u_instruction_memory.memory[wb_pc[9:2]];
    assign wb_valid            = UUT.u_riscv_core.mem_wb_q.valid;
    assign wb_sys_op           = UUT.u_riscv_core.mem_wb_q.sys_op;
    assign wb_misaligned       = UUT.u_riscv_core.mem_wb_q.misaligned;
    assign wb_instr_misaligned = UUT.u_riscv_core.mem_wb_q.instr_misaligned;

    // Hazards and forwarding
    logic       halt, load_use_hazard, redirect;
    logic       stall_pc, flush_if_id, flush_id_ex;
    logic [1:0] forward_a, forward_b;

    assign halt            = UUT.u_riscv_core.halt;
    assign load_use_hazard = UUT.u_riscv_core.load_use_hazard;
    assign redirect        = UUT.u_riscv_core.redirect;
    assign stall_pc        = UUT.u_riscv_core.stall_pc;
    assign flush_if_id     = UUT.u_riscv_core.flush_if_id;
    assign flush_id_ex     = UUT.u_riscv_core.flush_id_ex;
    assign forward_a       = UUT.u_riscv_core.id_ex_q.forward_a;
    assign forward_b       = UUT.u_riscv_core.id_ex_q.forward_b;


    // Content of the pipeline registers
    if_id_t  if_id;
    id_ex_t  id_ex;
    ex_mem_t ex_mem;
    mem_wb_t mem_wb;

    assign if_id  = UUT.u_riscv_core.if_id_q;
    assign id_ex  = UUT.u_riscv_core.id_ex_q;
    assign ex_mem = UUT.u_riscv_core.ex_mem_q;
    assign mem_wb = UUT.u_riscv_core.mem_wb_q;


    //================ COUNTERS ================

    int    tests = 0, failed = 0, errors = 0, errors_before = 0;
    string test_name = "";

    // cycles and retired start at 1 to include the EBREAK itself
    int cycles, retired, stalls, redirects;

    always @(posedge clk) begin
        if (rst) begin
            cycles    <= 1;
            retired   <= 1;
            stalls    <= 0;
            redirects <= 0;
        end
        else if (!halt) begin
            cycles <= cycles + 1;
            if (wb_valid)        retired   <= retired + 1;
            if (load_use_hazard) stalls    <= stalls + 1;
            if (redirect)        redirects <= redirects + 1;
        end
    end


    task automatic check_register(
        input reg_addr_t addr,
        input word_t expected
    );
    
    assert(UUT.u_riscv_core.u_register_file.registers[addr]==expected)
        else begin errors++; $error("Register address : %h || expected value : %h || received : %h ",addr,expected,UUT.u_riscv_core.u_register_file.registers[addr]); end
        
    endtask
    
    
    task automatic load_instruction(
       input int index,
       input word_t instruction
   );
   
       UUT.u_instruction_memory.memory[index]=instruction;

    endtask
   
   
    task automatic reset_cpu;
   
        rst=1;
   
        repeat(2) @(posedge clk);
   
        @(negedge clk);
   
        assert(pc==32'd0)
            else begin errors++; $error("Reset failed || expected PC : 0 || received : %h",pc); end
    endtask
    
    
    task automatic run_program(
        input int max_cycles
        );
        rst=0;
        #1;

        while((cycles < max_cycles) && !halt) begin
             @(posedge clk);
             #1;
        end

        assert(halt)
            else begin errors++; $error("Timeout after %0d cycles || PC : %h",cycles,pc); end

    endtask
    
        task automatic check_execution(
        input word_t expected_pc
    );

        assert(!illegal_instr)
            else begin errors++; $error("Illegal instruction detected at PC : %h || instruction : %h",wb_pc,wb_instr); end

        assert(!misaligned)
            else begin errors++; $error("Misaligned access detected at PC : %h || instruction : %h",wb_pc,wb_instr); end

        assert(wb_pc==expected_pc)
            else begin errors++; $error("Incorrect halt address || expected : %h || received : %h",expected_pc,wb_pc); end

        assert(wb_instr==32'h00100073)
            else begin errors++; $error("Expected EBREAK || received : %h",wb_instr); end

        assert(wb_sys_op==SYS_EBREAK)
            else begin errors++; $error("Incorrect system operation"); end

    endtask


    task automatic check_memory(
        input word_t address,
        input word_t expected
    );

        assert(UUT.u_data_memory.memory[address[9:2]]==expected)
            else begin errors++; $error("Memory address : %h || expected : %h || received : %h", address,expected,UUT.u_data_memory.memory[address[9:2]]); end

    endtask
    
    
     task automatic check_ebreak(
        input word_t expected_pc
    );

        assert(!illegal_instr)
            else begin errors++; $error("Illegal instruction detected at PC : %h || instruction : %h",wb_pc,wb_instr); end

        assert(!misaligned)
            else begin errors++; $error("Misaligned access detected at PC : %h || instruction : %h",wb_pc,wb_instr); end

        assert(wb_pc==expected_pc)
            else begin errors++; $error("Incorrect halt address || expected : %h || received : %h",expected_pc,wb_pc); end

        assert(wb_instr==32'h00100073)
            else begin errors++; $error("Expected EBREAK || received : %h",wb_instr); end

        assert(wb_sys_op==SYS_EBREAK)
            else begin errors++; $error("EBREAK incorrectly decoded"); end

        assert(UUT.u_riscv_core.halt)
            else begin errors++; $error("CPU failed to halt"); end

        assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
            else begin errors++; $error("Unexpected write during halt"); end

    endtask
    

    
    //fill registers and data memory with 0x5A5, so that no test
    //can pass thanks to a value left by the previous one
    task automatic poison_state;

        for(int i=0;i<256;i++) load_instruction(i,32'h00100073);

        //ADDI x1,x0,1020 and ADDI x2,x0,0x5A5
        load_instruction(0,make_i_type_instr(12'd1020,5'd0,3'b000,5'd1,OPCODE_OP_IMM));
        load_instruction(1,make_i_type_instr(12'h5A5,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

        //loop : SW x2,0(x1) ; ADDI x1,x1,-4 ; BGE x1,x0,-8
        load_instruction(2,make_s_type_instr(12'd0,5'd2,5'd1,3'b010));
        load_instruction(3,make_i_type_instr(-12'd4,5'd1,3'b000,5'd1,OPCODE_OP_IMM));
        load_instruction(4,make_b_type_instr(-13'd8,5'd0,5'd1,3'b101));

        //ADDI xi,x0,0x5A5
        for(int i=1;i<32;i++)
            load_instruction(4+i,make_i_type_instr(12'h5A5,5'd0,3'b000,reg_addr_t'(i),OPCODE_OP_IMM));

        reset_cpu();
        run_program(2000);

        for(int i=0;i<256;i++) load_instruction(i,32'h00100073);

    endtask


    task automatic end_test;

    if(tests > 0) begin

        $display("=========================================");
        $display("Test         : %s", test_name);
        $display("Cycles       : %0d", cycles);
        $display("Instructions : %0d", retired);
        $display("CPI          : %0.4f", real'(cycles)/retired);
        $display("IPC          : %0.4f", real'(retired)/cycles);
        $display("Stalls       : %0d", stalls);
        $display("Redirects    : %0d", redirects);

        if(errors == errors_before)
            $display("Result       : PASS");
        else begin
            failed++;
            $display("Result       : FAIL (%0d errors)",
                     errors-errors_before);
        end

        $display("=========================================");

    end

endtask


    task automatic start_test(input string name);

        end_test();
        poison_state();
        tests++;
        test_name=name;
        errors_before=errors;
        reset_cpu();

    endtask


    task automatic summary;

        end_test();
        $display("=========================================");
        $display("       RV32I VERIFICATION SUMMARY");
        $display("=========================================");
        $display("Total tests      : %0d",tests);
        $display("Passed tests     : %0d",tests-failed);
        $display("Failed tests     : %0d",failed);
        $display("Assertion errors : %0d",errors);
        $display("FINAL RESULT     : %s",(errors==0) ? "PASS" : "FAIL");
        $display("=========================================");

    endtask


    //================ PIPELINE CHECKS ================

    // Forwarding codes seen by each instruction when it was in EX
    // 2'b11 is never produced by the design : it means "never reached EX"
    logic [1:0] fwd_a_log [0:255];
    logic [1:0] fwd_b_log [0:255];
    logic [7:0] ex_index;

    assign ex_index = UUT.u_riscv_core.id_ex_q.pc[9:2];

    always @(posedge clk) begin
        if (rst) begin
            for (int i = 0; i < 256; i++) begin
                fwd_a_log[i] <= 2'b11;
                fwd_b_log[i] <= 2'b11;
            end
        end
        else if (!halt && UUT.u_riscv_core.id_ex_q.valid) begin
            fwd_a_log[ex_index] <= forward_a;
            fwd_b_log[ex_index] <= forward_b;
        end
    end


    task automatic check_forward(
        input int         index,
        input logic [1:0] expected_a,
        input logic [1:0] expected_b
    );

        assert(fwd_a_log[index]==expected_a && fwd_b_log[index]==expected_b)
            else begin errors++; $error("Forwarding of instruction %0d || expected : %b %b || received : %b %b",index,expected_a,expected_b,fwd_a_log[index],fwd_b_log[index]); end

    endtask


    task automatic check_stats(
        input int expected_cycles,
        input int expected_stalls,
        input int expected_redirects
    );

        assert(cycles==expected_cycles)
            else begin errors++; $error("Cycles || expected : %0d || received : %0d",expected_cycles,cycles); end

        assert(stalls==expected_stalls)
            else begin errors++; $error("Stalls || expected : %0d || received : %0d",expected_stalls,stalls); end

        assert(redirects==expected_redirects)
            else begin errors++; $error("Redirects || expected : %0d || received : %0d",expected_redirects,redirects); end

    endtask


    //the processor stopped on expected_pc because of an exception
    task automatic check_exception(
        input word_t expected_pc,
        input logic  expected_illegal,
        input logic  expected_misaligned
    );

        assert(halt)
            else begin errors++; $error("CPU failed to halt after exception"); end

        assert(wb_pc==expected_pc)
            else begin errors++; $error("Incorrect exception address || expected : %h || received : %h",expected_pc,wb_pc); end

        assert(illegal_instr==expected_illegal)
            else begin errors++; $error("Illegal flag || expected : %b || received : %b",expected_illegal,illegal_instr); end

        assert(misaligned==expected_misaligned)
            else begin errors++; $error("Misaligned flag || expected : %b || received : %b",expected_misaligned,misaligned); end

        assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
            else begin errors++; $error("Unexpected write during exception"); end

    endtask


    //PC and the four pipeline registers keep their content for n cycles
    task automatic check_frozen(input int n);

        word_t   saved_pc;
        if_id_t  saved_if_id;
        id_ex_t  saved_id_ex;
        ex_mem_t saved_ex_mem;
        mem_wb_t saved_mem_wb;

        saved_pc     = pc;
        saved_if_id  = if_id;
        saved_id_ex  = id_ex;
        saved_ex_mem = ex_mem;
        saved_mem_wb = mem_wb;

        repeat(n) @(posedge clk);
        #1;

        assert(pc===saved_pc && if_id===saved_if_id && id_ex===saved_id_ex && ex_mem===saved_ex_mem && mem_wb===saved_mem_wb)
            else begin errors++; $error("Pipeline changed during halt || PC : %h || received : %h",saved_pc,pc); end

    endtask


    //================ SYSTEMVERILOG ASSERTIONS ================
    // Checked at every clock edge of every test

    // Instruction in EX and its source registers
    // (ID/EX does not store the register numbers, they are read in the instruction)
    word_t      ex_instr;
    reg_addr_t  ex_rs1, ex_rs2;
    logic       mem_hit_a, mem_hit_b, wb_hit_a, wb_hit_b;
    word_t      reg_rs1, reg_rs2;

    assign ex_instr = UUT.u_instruction_memory.memory[id_ex.pc[9:2]];
    assign ex_rs1   = ex_instr[19:15];
    assign ex_rs2   = ex_instr[24:20];

    // The instruction in MEM or WB writes a register read by the instruction in EX
    assign mem_hit_a = ex_mem.valid && ex_mem.reg_write && (ex_mem.rd_addr!=0) && (ex_mem.rd_addr==ex_rs1);
    assign mem_hit_b = ex_mem.valid && ex_mem.reg_write && (ex_mem.rd_addr!=0) && (ex_mem.rd_addr==ex_rs2);
    assign wb_hit_a  = mem_wb.valid && mem_wb.reg_write && (mem_wb.rd_addr!=0) && (mem_wb.rd_addr==ex_rs1);
    assign wb_hit_b  = mem_wb.valid && mem_wb.reg_write && (mem_wb.rd_addr!=0) && (mem_wb.rd_addr==ex_rs2);

    assign reg_rs1 = (ex_rs1==0) ? 32'd0 : UUT.u_riscv_core.u_register_file.registers[ex_rs1];
    assign reg_rs2 = (ex_rs2==0) ? 32'd0 : UUT.u_riscv_core.u_register_file.registers[ex_rs2];


    // Reset
    a_reset : assert property (@(posedge clk)
        rst |=> (pc==32'd0) && !if_id.valid && !id_ex.valid && !ex_mem.valid && !mem_wb.valid)
        else begin errors++; $error("SVA a_reset : reset did not clear the PC or a valid bit"); end

    // x0 always reads zero
    a_x0_rs1 : assert property (@(posedge clk) disable iff (rst)
        (UUT.u_riscv_core.rs1_addr==0) |-> (UUT.u_riscv_core.rs1_data==0))
        else begin errors++; $error("SVA a_x0_rs1 : x0 read a value different from zero"); end

    a_x0_rs2 : assert property (@(posedge clk) disable iff (rst)
        (UUT.u_riscv_core.rs2_addr==0) |-> (UUT.u_riscv_core.rs2_data==0))
        else begin errors++; $error("SVA a_x0_rs2 : x0 read a value different from zero"); end

    // Writes
    a_bubble_reg : assert property (@(posedge clk) disable iff (rst)
        !mem_wb.valid |-> !UUT.u_riscv_core.reg_write_en)
        else begin errors++; $error("SVA a_bubble_reg : invalid instruction writes a register"); end

    a_bubble_mem : assert property (@(posedge clk) disable iff (rst)
        !ex_mem.valid |-> !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("SVA a_bubble_mem : invalid instruction writes the memory"); end

    a_misaligned_store : assert property (@(posedge clk) disable iff (rst)
        (ex_mem.valid && ex_mem.mem_write && UUT.u_riscv_core.misaligned) |-> !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("SVA a_misaligned_store : misaligned store writes the memory"); end

    // Halt
    a_halt_valid : assert property (@(posedge clk) disable iff (rst)
        halt |-> mem_wb.valid)
        else begin errors++; $error("SVA a_halt_valid : halt raised by an invalid instruction"); end

    a_halt_write : assert property (@(posedge clk) disable iff (rst)
        halt |-> (!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en))
        else begin errors++; $error("SVA a_halt_write : write during halt"); end

    a_halt_frozen : assert property (@(posedge clk) disable iff (rst)
        halt |=> halt && $stable(pc) && $stable(if_id) && $stable(id_ex) && $stable(ex_mem) && $stable(mem_wb))
        else begin errors++; $error("SVA a_halt_frozen : pipeline moved during halt"); end

    // Load-use hazard : computed again here from the opcode, without using the RTL result
    logic [6:0] id_opcode;
    logic       id_uses_rs1, id_uses_rs2, stall_needed;

    assign id_opcode    = if_id.instr[6:0];
    assign id_uses_rs1  = ((id_opcode==OPCODE_OP) || (id_opcode==OPCODE_OP_IMM) || (id_opcode==OPCODE_LOAD) ||
                           (id_opcode==OPCODE_STORE) || (id_opcode==OPCODE_BRANCH) || (id_opcode==OPCODE_JALR));
    assign id_uses_rs2  = ((id_opcode==OPCODE_OP) || (id_opcode==OPCODE_STORE) || (id_opcode==OPCODE_BRANCH));
    assign stall_needed = if_id.valid && id_ex.valid && id_ex.mem_read && (id_ex.rd_addr!=0) &&
                          ((id_uses_rs1 && id_ex.rd_addr==if_id.instr[19:15]) ||
                           (id_uses_rs2 && id_ex.rd_addr==if_id.instr[24:20]));

    a_stall_exact : assert property (@(posedge clk) disable iff (rst)
        load_use_hazard==stall_needed)
        else begin errors++; $error("SVA a_stall_exact : stall missing or useless"); end

    // PC and IF/ID wait, a bubble enters EX, one cycle only
    a_stall : assert property (@(posedge clk) disable iff (rst)
        (load_use_hazard && !halt) |=> $stable(pc) && $stable(if_id) && !id_ex.valid)
        else begin errors++; $error("SVA a_stall : load-use stall not respected"); end

    a_stall_once : assert property (@(posedge clk) disable iff (rst)
        (load_use_hazard && !halt) |=> !load_use_hazard)
        else begin errors++; $error("SVA a_stall_once : load-use stall longer than one cycle"); end

    a_stall_redirect : assert property (@(posedge clk) disable iff (rst)
        !(load_use_hazard && redirect))
        else begin errors++; $error("SVA a_stall_redirect : stall and redirect in the same cycle"); end

    // Redirect : the two younger instructions become bubbles
    a_redirect : assert property (@(posedge clk) disable iff (rst)
        (redirect && !halt) |=> !if_id.valid && !id_ex.valid && (pc==$past(UUT.u_riscv_core.branch_target)))
        else begin errors++; $error("SVA a_redirect : incorrect flush or target"); end

    // Operands in EX : the most recent result wins (MEM, then WB, then register file)
    a_operand_a_mem : assert property (@(posedge clk) disable iff (rst)
        (id_ex.valid && !halt && mem_hit_a && !ex_mem.mem_read) |-> (UUT.u_riscv_core.forwarded_rs1===ex_mem.alu_result))
        else begin errors++; $error("SVA a_operand_a_mem : rs1 should come from EX/MEM"); end

    a_operand_a_wb : assert property (@(posedge clk) disable iff (rst)
        (id_ex.valid && !halt && !mem_hit_a && wb_hit_a) |-> (UUT.u_riscv_core.forwarded_rs1===mem_wb.wb_data))
        else begin errors++; $error("SVA a_operand_a_wb : rs1 should come from MEM/WB"); end

    a_operand_a_reg : assert property (@(posedge clk) disable iff (rst)
        (id_ex.valid && !halt && !mem_hit_a && !wb_hit_a) |-> (UUT.u_riscv_core.forwarded_rs1===reg_rs1))
        else begin errors++; $error("SVA a_operand_a_reg : rs1 should be the register value"); end

    a_operand_b_mem : assert property (@(posedge clk) disable iff (rst)
        (id_ex.valid && !halt && mem_hit_b && !ex_mem.mem_read) |-> (UUT.u_riscv_core.forwarded_rs2===ex_mem.alu_result))
        else begin errors++; $error("SVA a_operand_b_mem : rs2 should come from EX/MEM"); end

    a_operand_b_wb : assert property (@(posedge clk) disable iff (rst)
        (id_ex.valid && !halt && !mem_hit_b && wb_hit_b) |-> (UUT.u_riscv_core.forwarded_rs2===mem_wb.wb_data))
        else begin errors++; $error("SVA a_operand_b_wb : rs2 should come from MEM/WB"); end

    a_operand_b_reg : assert property (@(posedge clk) disable iff (rst)
        (id_ex.valid && !halt && !mem_hit_b && !wb_hit_b) |-> (UUT.u_riscv_core.forwarded_rs2===reg_rs2))
        else begin errors++; $error("SVA a_operand_b_reg : rs2 should be the register value"); end


    always #5 clk=~clk;
    
    
    
    initial begin

    //================ INSTRUCTION FORMATS ================

    //R-TYPE : load_instruction(index,make_r_type_instr(funct7,rs1,rs2,funct3,rd))
    //I-TYPE : load_instruction(index,make_i_type_instr(imm,rs1,funct3,rd,opcode))
    //S-TYPE : load_instruction(index,make_s_type_instr(imm,rs2,rs1,funct3))
    //B-TYPE : load_instruction(index,make_b_type_instr(imm,rs2,rs1,funct3))
    //U-TYPE : load_instruction(index,make_u_type_instr(imm,rd,opcode))
    //J-TYPE : load_instruction(index,make_j_type_instr(imm,rd))


    //================ TEST 1 : ARITHMETIC OPERATIONS ================
    
        start_test("1 arithmetic");
    
        //ADDI x1,x0,5
        load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));
    
        //ADDI x2,x0,10
        load_instruction(1,make_i_type_instr(12'd10,5'd0,3'b000,5'd2,OPCODE_OP_IMM));
    
        //ADD x3,x1,x2
        load_instruction(2,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b000,5'd3));
    
        //SUB x4,x2,x1
        load_instruction(3,make_r_type_instr(7'b0100000,5'd2,5'd1,3'b000,5'd4));
    
        //SUB x5,x1,x2
        load_instruction(4,make_r_type_instr(7'b0100000,5'd1,5'd2,3'b000,5'd5));
    
        //ADDI x6,x1,-10
        load_instruction(5,make_i_type_instr(-12'd10,5'd1,3'b000,5'd6,OPCODE_OP_IMM));
    
        //SUB x7,x1,x1
        load_instruction(6,make_r_type_instr(7'b0100000,5'd1,5'd1,3'b000,5'd7));
    
        //ADDI x0,x0,15 - test x0 write protection
        load_instruction(7,make_i_type_instr(12'd15,5'd0,3'b000,5'd0,OPCODE_OP_IMM));
    
        //ADDI x8,x0,0 - verify x0 still reads zero
        load_instruction(8,make_i_type_instr(12'd0,5'd0,3'b000,5'd8,OPCODE_OP_IMM));
    
        //EBREAK
        load_instruction(9,32'h00100073);
    
    
        //execute program
        run_program(100);
    
    
        //check register values
        check_register(5'd1,32'd5);
        check_register(5'd2,32'd10);
        check_register(5'd3,32'd15);
        check_register(5'd4,32'd5);
        check_register(5'd5,-32'd5);
        check_register(5'd6,-32'd5);
        check_register(5'd7,32'd0);
        check_register(5'd8,32'd0);
    
        //check exceptions and halt address
        check_ebreak(32'h00000024);
        
            //================ TEST 2 : LOGICAL OPERATIONS ================
    
        start_test("2 logical");
    
        //ADDI x1,x0,12
        load_instruction(0,make_i_type_instr(12'd12,5'd0,3'b000,5'd1,OPCODE_OP_IMM));
    
        //ADDI x2,x0,10
        load_instruction(1,make_i_type_instr(12'd10,5'd0,3'b000,5'd2,OPCODE_OP_IMM));
    
        //AND x3,x1,x2
        load_instruction(2,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b111,5'd3));
    
        //OR x4,x1,x2
        load_instruction(3,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b110,5'd4));
    
        //XOR x5,x1,x2
        load_instruction(4,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b100,5'd5));
    
        //ANDI x6,x1,5
        load_instruction(5,make_i_type_instr(12'd5,5'd1,3'b111,5'd6,OPCODE_OP_IMM));
    
        //ORI x7,x1,5
        load_instruction(6,make_i_type_instr(12'd5,5'd1,3'b110,5'd7,OPCODE_OP_IMM));
    
        //XORI x8,x1,5
        load_instruction(7,make_i_type_instr(12'd5,5'd1,3'b100,5'd8,OPCODE_OP_IMM));
    
        //XORI x9,x1,-1 - bitwise inversion
        load_instruction(8,make_i_type_instr(-12'd1,5'd1,3'b100,5'd9,OPCODE_OP_IMM));
    
        //EBREAK
        load_instruction(9,32'h00100073);
    
    
        //execute program
        run_program(100);
    
    
        //check register values
        check_register(5'd1,32'd12);
        check_register(5'd2,32'd10);
        check_register(5'd3,32'd8);
        check_register(5'd4,32'd14);
        check_register(5'd5,32'd6);
        check_register(5'd6,32'd4);
        check_register(5'd7,32'd13);
        check_register(5'd8,32'd9);
        check_register(5'd9,32'hFFFFFFF3);
    
        //check exceptions and halt address
        check_ebreak(32'h00000024);
        
            //================ TEST 3 : SHIFTS AND COMPARISONS ================

        start_test("3 shifts and comparisons");
    
        //ADDI x1,x0,16
        load_instruction(0,make_i_type_instr(12'd16,5'd0,3'b000,5'd1,OPCODE_OP_IMM));
    
        //ADDI x2,x0,2
        load_instruction(1,make_i_type_instr(12'd2,5'd0,3'b000,5'd2,OPCODE_OP_IMM));
    
        //ADDI x3,x0,-16
        load_instruction(2,make_i_type_instr(-12'd16,5'd0,3'b000,5'd3,OPCODE_OP_IMM));
    
    
        //register shifts
    
        //SLL x4,x1,x2
        load_instruction(3,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b001,5'd4));
    
        //SRL x5,x1,x2
        load_instruction(4,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b101,5'd5));
    
        //SRA x6,x3,x2
        load_instruction(5,make_r_type_instr(7'b0100000,5'd3,5'd2,3'b101,5'd6));
    
        //SRL x7,x3,x2 - logical shift of negative value
        load_instruction(6,make_r_type_instr(7'b0000000,5'd3,5'd2,3'b101,5'd7));
    
    
        //immediate shifts
    
        //SLLI x8,x1,3
        load_instruction(7,make_i_type_instr(12'b0000000_00011,5'd1,3'b001,5'd8,OPCODE_OP_IMM));
    
        //SRLI x9,x1,3
        load_instruction(8,make_i_type_instr(12'b0000000_00011,5'd1,3'b101,5'd9,OPCODE_OP_IMM));
    
        //SRAI x10,x3,3
        load_instruction(9,make_i_type_instr(12'b0100000_00011,5'd3,3'b101,5'd10,OPCODE_OP_IMM));
    
    
        //signed and unsigned comparisons
    
        //SLT x11,x3,x1
        load_instruction(10,make_r_type_instr(7'b0000000,5'd3,5'd1,3'b010,5'd11));
    
        //SLTU x12,x3,x1
        load_instruction(11,make_r_type_instr(7'b0000000,5'd3,5'd1,3'b011,5'd12));
    
        //SLTI x13,x3,5
        load_instruction(12,make_i_type_instr(12'd5,5'd3,3'b010,5'd13,OPCODE_OP_IMM));
    
        //SLTIU x14,x3,5
        load_instruction(13,make_i_type_instr(12'd5,5'd3,3'b011,5'd14,OPCODE_OP_IMM));
    
        //SLT x15,x1,x3
        load_instruction(14,make_r_type_instr(7'b0000000,5'd1,5'd3,3'b010,5'd15));
    
        //SLTU x16,x1,x3
        load_instruction(15,make_r_type_instr(7'b0000000,5'd1,5'd3,3'b011,5'd16));
    
        //EBREAK
        load_instruction(16,32'h00100073);
    
    
        //execute program
        run_program(100);
    
    
        //check register values
        check_register(5'd1,32'd16);
        check_register(5'd2,32'd2);
        check_register(5'd3,-32'd16);
    
        check_register(5'd4,32'd64);
        check_register(5'd5,32'd4);
        check_register(5'd6,-32'd4);
        check_register(5'd7,32'h3FFFFFFC);
    
        check_register(5'd8,32'd128);
        check_register(5'd9,32'd2);
        check_register(5'd10,-32'd2);
    
        check_register(5'd11,32'd1);
        check_register(5'd12,32'd0);
        check_register(5'd13,32'd1);
        check_register(5'd14,32'd0);
        check_register(5'd15,32'd0);
        check_register(5'd16,32'd1);
    
        //check exceptions and halt address
        check_ebreak(32'h00000040);
        
        
            //================ TEST 4 : MEMORY OPERATIONS ================
    
        start_test("4 memory");
    
        //ADDI x1,x0,64 - base memory address
        load_instruction(0,make_i_type_instr(12'd64,5'd0,3'b000,5'd1,OPCODE_OP_IMM));
    
        //LUI x2,0xAABBD
        load_instruction(1,make_u_type_instr(20'hAABBD,5'd2,OPCODE_LUI));
    
        //ADDI x2,x2,-803 - x2 = AABBCCDD
        load_instruction(2,make_i_type_instr(12'hCDD,5'd2,3'b000,5'd2,OPCODE_OP_IMM));
    
    
        //store word
    
        //SW x2,0(x1)
        load_instruction(3,make_s_type_instr(12'd0,5'd2,5'd1,3'b010));
    
    
        //load operations
    
        //LW x3,0(x1)
        load_instruction(4,make_i_type_instr(12'd0,5'd1,3'b010,5'd3,OPCODE_LOAD));
    
        //LB x4,0(x1)
        load_instruction(5,make_i_type_instr(12'd0,5'd1,3'b000,5'd4,OPCODE_LOAD));
    
        //LBU x5,0(x1)
        load_instruction(6,make_i_type_instr(12'd0,5'd1,3'b100,5'd5,OPCODE_LOAD));
    
        //LB x6,1(x1)
        load_instruction(7,make_i_type_instr(12'd1,5'd1,3'b000,5'd6,OPCODE_LOAD));
    
        //LBU x7,2(x1)
        load_instruction(8,make_i_type_instr(12'd2,5'd1,3'b100,5'd7,OPCODE_LOAD));
    
        //LBU x8,3(x1)
        load_instruction(9,make_i_type_instr(12'd3,5'd1,3'b100,5'd8,OPCODE_LOAD));
    
        //LH x9,0(x1)
        load_instruction(10,make_i_type_instr(12'd0,5'd1,3'b001,5'd9,OPCODE_LOAD));
    
        //LHU x10,0(x1)
        load_instruction(11,make_i_type_instr(12'd0,5'd1,3'b101,5'd10,OPCODE_LOAD));
    
        //LH x11,2(x1)
        load_instruction(12,make_i_type_instr(12'd2,5'd1,3'b001,5'd11,OPCODE_LOAD));
    
        //LHU x12,2(x1)
        load_instruction(13,make_i_type_instr(12'd2,5'd1,3'b101,5'd12,OPCODE_LOAD));
    
    
        //store byte
    
        //ADDI x13,x0,0x55
        load_instruction(14,make_i_type_instr(12'h055,5'd0,3'b000,5'd13,OPCODE_OP_IMM));
    
        //SB x13,1(x1)
        load_instruction(15,make_s_type_instr(12'd1,5'd13,5'd1,3'b000));
    
        //LW x14,0(x1)
        load_instruction(16,make_i_type_instr(12'd0,5'd1,3'b010,5'd14,OPCODE_LOAD));
    
    
        //store half word
    
        //ADDI x15,x0,0x123
        load_instruction(17,make_i_type_instr(12'h123,5'd0,3'b000,5'd15,OPCODE_OP_IMM));
    
        //SH x15,2(x1)
        load_instruction(18,make_s_type_instr(12'd2,5'd15,5'd1,3'b001));
    
        //LW x16,0(x1)
        load_instruction(19,make_i_type_instr(12'd0,5'd1,3'b010,5'd16,OPCODE_LOAD));
    
        //EBREAK
        load_instruction(20,32'h00100073);
    
    
        //execute program
        run_program(100);
    
    
        //check register values
        check_register(5'd1,32'd64);
        check_register(5'd2,32'hAABBCCDD);
    
        //LW
        check_register(5'd3,32'hAABBCCDD);
    
        //LB and LBU
        check_register(5'd4,32'hFFFFFFDD);
        check_register(5'd5,32'h000000DD);
        check_register(5'd6,32'hFFFFFFCC);
        check_register(5'd7,32'h000000BB);
        check_register(5'd8,32'h000000AA);
    
        //LH and LHU
        check_register(5'd9,32'hFFFFCCDD);
        check_register(5'd10,32'h0000CCDD);
        check_register(5'd11,32'hFFFFAABB);
        check_register(5'd12,32'h0000AABB);
    
        //SB
        check_register(5'd13,32'h00000055);
        check_register(5'd14,32'hAABB55DD);
    
        //SH
        check_register(5'd15,32'h00000123);
        check_register(5'd16,32'h012355DD);
    
        //check final memory content
        check_memory(32'h00000040,32'h012355DD);
    
        //check exceptions and halt address
        check_ebreak(32'h00000050);
        
        
        
        
            //================ TEST 5 : CONDITIONAL BRANCHES ================
    
        start_test("5 branches");
    
        //ADDI x1,x0,5
        load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));
    
        //ADDI x2,x0,10
        load_instruction(1,make_i_type_instr(12'd10,5'd0,3'b000,5'd2,OPCODE_OP_IMM));
    
        //ADDI x3,x0,-5
        load_instruction(2,make_i_type_instr(-12'd5,5'd0,3'b000,5'd3,OPCODE_OP_IMM));
    
    
        //BEQ
    
        //ADDI x4,x0,0
        load_instruction(3,make_i_type_instr(12'd0,5'd0,3'b000,5'd4,OPCODE_OP_IMM));
    
        //BEQ x1,x1,8 - taken
        load_instruction(4,make_b_type_instr(13'd8,5'd1,5'd1,3'b000));
    
        //ADDI x4,x4,10 - skipped
        load_instruction(5,make_i_type_instr(12'd10,5'd4,3'b000,5'd4,OPCODE_OP_IMM));
    
        //BEQ x1,x2,8 - not taken
        load_instruction(6,make_b_type_instr(13'd8,5'd2,5'd1,3'b000));
    
        //ADDI x4,x4,1
        load_instruction(7,make_i_type_instr(12'd1,5'd4,3'b000,5'd4,OPCODE_OP_IMM));
    
    
        //BNE
    
        //ADDI x5,x0,0
        load_instruction(8,make_i_type_instr(12'd0,5'd0,3'b000,5'd5,OPCODE_OP_IMM));
    
        //BNE x1,x2,8 - taken
        load_instruction(9,make_b_type_instr(13'd8,5'd2,5'd1,3'b001));
    
        //ADDI x5,x5,10 - skipped
        load_instruction(10,make_i_type_instr(12'd10,5'd5,3'b000,5'd5,OPCODE_OP_IMM));
    
        //BNE x1,x1,8 - not taken
        load_instruction(11,make_b_type_instr(13'd8,5'd1,5'd1,3'b001));
    
        //ADDI x5,x5,1
        load_instruction(12,make_i_type_instr(12'd1,5'd5,3'b000,5'd5,OPCODE_OP_IMM));
    
    
        //BLT
    
        //ADDI x6,x0,0
        load_instruction(13,make_i_type_instr(12'd0,5'd0,3'b000,5'd6,OPCODE_OP_IMM));
    
        //BLT x3,x1,8 - taken
        load_instruction(14,make_b_type_instr(13'd8,5'd1,5'd3,3'b100));
    
        //ADDI x6,x6,10 - skipped
        load_instruction(15,make_i_type_instr(12'd10,5'd6,3'b000,5'd6,OPCODE_OP_IMM));
    
        //BLT x1,x3,8 - not taken
        load_instruction(16,make_b_type_instr(13'd8,5'd3,5'd1,3'b100));
    
        //ADDI x6,x6,1
        load_instruction(17,make_i_type_instr(12'd1,5'd6,3'b000,5'd6,OPCODE_OP_IMM));
    
    
        //BGE
    
        //ADDI x7,x0,0
        load_instruction(18,make_i_type_instr(12'd0,5'd0,3'b000,5'd7,OPCODE_OP_IMM));
    
        //BGE x1,x1,8 - taken
        load_instruction(19,make_b_type_instr(13'd8,5'd1,5'd1,3'b101));
    
        //ADDI x7,x7,10 - skipped
        load_instruction(20,make_i_type_instr(12'd10,5'd7,3'b000,5'd7,OPCODE_OP_IMM));
    
        //BGE x3,x1,8 - not taken
        load_instruction(21,make_b_type_instr(13'd8,5'd1,5'd3,3'b101));
    
        //ADDI x7,x7,1
        load_instruction(22,make_i_type_instr(12'd1,5'd7,3'b000,5'd7,OPCODE_OP_IMM));
    
    
        //BLTU
    
        //ADDI x8,x0,0
        load_instruction(23,make_i_type_instr(12'd0,5'd0,3'b000,5'd8,OPCODE_OP_IMM));
    
        //BLTU x1,x3,8 - taken
        load_instruction(24,make_b_type_instr(13'd8,5'd3,5'd1,3'b110));
    
        //ADDI x8,x8,10 - skipped
        load_instruction(25,make_i_type_instr(12'd10,5'd8,3'b000,5'd8,OPCODE_OP_IMM));
    
        //BLTU x3,x1,8 - not taken
        load_instruction(26,make_b_type_instr(13'd8,5'd1,5'd3,3'b110));
    
        //ADDI x8,x8,1
        load_instruction(27,make_i_type_instr(12'd1,5'd8,3'b000,5'd8,OPCODE_OP_IMM));
    
    
        //BGEU
    
        //ADDI x9,x0,0
        load_instruction(28,make_i_type_instr(12'd0,5'd0,3'b000,5'd9,OPCODE_OP_IMM));
    
        //BGEU x3,x1,8 - taken
        load_instruction(29,make_b_type_instr(13'd8,5'd1,5'd3,3'b111));
    
        //ADDI x9,x9,10 - skipped
        load_instruction(30,make_i_type_instr(12'd10,5'd9,3'b000,5'd9,OPCODE_OP_IMM));
    
        //BGEU x1,x3,8 - not taken
        load_instruction(31,make_b_type_instr(13'd8,5'd3,5'd1,3'b111));
    
        //ADDI x9,x9,1
        load_instruction(32,make_i_type_instr(12'd1,5'd9,3'b000,5'd9,OPCODE_OP_IMM));
    
    
        //backward branch - loop test
    
        //ADDI x10,x0,3
        load_instruction(33,make_i_type_instr(12'd3,5'd0,3'b000,5'd10,OPCODE_OP_IMM));
    
        //ADDI x10,x10,-1
        load_instruction(34,make_i_type_instr(-12'd1,5'd10,3'b000,5'd10,OPCODE_OP_IMM));
    
        //BNE x10,x0,-4
        load_instruction(35,make_b_type_instr(-13'd4,5'd0,5'd10,3'b001));
    
        //EBREAK
        load_instruction(36,32'h00100073);
    
    
        //execute program
        run_program(100);
    
    
        //check register values
        check_register(5'd1,32'd5);
        check_register(5'd2,32'd10);
        check_register(5'd3,-32'd5);
    
        check_register(5'd4,32'd1); //BEQ
        check_register(5'd5,32'd1); //BNE
        check_register(5'd6,32'd1); //BLT
        check_register(5'd7,32'd1); //BGE
        check_register(5'd8,32'd1); //BLTU
        check_register(5'd9,32'd1); //BGEU
    
        check_register(5'd10,32'd0); //backward branch
    
        //check exceptions and halt address
        check_ebreak(32'h00000090);
        
        
            //================ TEST 6 : JUMPS AND UPPER IMMEDIATES ================
    
        start_test("6 jumps, LUI, AUIPC");
    
    
        //LUI x1,0x12345
        load_instruction(0,make_u_type_instr(20'h12345,5'd1,OPCODE_LUI));
    
        //AUIPC x2,0x00001 - PC = 4
        load_instruction(1,make_u_type_instr(20'h00001,5'd2,OPCODE_AUIPC));
    
    
        //JAL
    
        //ADDI x3,x0,0
        load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b000,5'd3,OPCODE_OP_IMM));
    
        //JAL x4,8 - PC = 12 -> 20
        load_instruction(3,make_j_type_instr(21'd8,5'd4));
    
        //ADDI x3,x0,100 - skipped
        load_instruction(4,make_i_type_instr(12'd100,5'd0,3'b000,5'd3,OPCODE_OP_IMM));
    
        //ADDI x5,x0,15
        load_instruction(5,make_i_type_instr(12'd15,5'd0,3'b000,5'd5,OPCODE_OP_IMM));
    
    
        //JALR
    
        //ADDI x6,x0,37
        load_instruction(6,make_i_type_instr(12'd37,5'd0,3'b000,5'd6,OPCODE_OP_IMM));
    
        //ADDI x7,x0,0
        load_instruction(7,make_i_type_instr(12'd0,5'd0,3'b000,5'd7,OPCODE_OP_IMM));
    
        //JALR x8,4(x6) - 37+4=41 -> clear bit 0 -> 40
        load_instruction(8,make_i_type_instr(12'd4,5'd6,3'b000,5'd8,OPCODE_JALR));
    
        //ADDI x7,x0,100 - skipped
        load_instruction(9,make_i_type_instr(12'd100,5'd0,3'b000,5'd7,OPCODE_OP_IMM));
    
        //ADDI x9,x0,25
        load_instruction(10,make_i_type_instr(12'd25,5'd0,3'b000,5'd9,OPCODE_OP_IMM));
    
        //EBREAK
        load_instruction(11,32'h00100073);
    
    
        //execute program
        run_program(100);
    
    
        //check register values
    
        //LUI and AUIPC
        check_register(5'd1,32'h12345000);
        check_register(5'd2,32'h00001004);
    
        //JAL
        check_register(5'd3,32'd0);
        check_register(5'd4,32'd16); //return address
        check_register(5'd5,32'd15);
    
        //JALR
        check_register(5'd6,32'd37);
        check_register(5'd7,32'd0);
        check_register(5'd8,32'd36); //return address
        check_register(5'd9,32'd25);
    
        //check exceptions and halt address
        check_ebreak(32'h0000002C);
        
        
            //================ TEST 7 : SYSTEM AND EXCEPTIONS ================


    //================ TEST 7.1 : FENCE AND EBREAK ================

    start_test("7.1 FENCE and EBREAK");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //FENCE
    load_instruction(1,32'h0FF0000F);

    //ADDI x2,x1,10
    load_instruction(2,make_i_type_instr(12'd10,5'd1,3'b000,5'd2,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(3,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd5);
    check_register(5'd2,32'd15);

    check_ebreak(32'h0000000C);



    //================ TEST 7.2 : ECALL ================

    start_test("7.2 ECALL");

    //ECALL
    load_instruction(0,32'h00000073);

    run_program(100);

    assert(UUT.u_riscv_core.halt)
        else begin errors++; $error("ECALL failed to halt CPU"); end

    assert(wb_sys_op==SYS_ECALL)
        else begin errors++; $error("ECALL incorrectly decoded"); end

    assert(wb_pc==32'd0)
        else begin errors++; $error("Incorrect ECALL address || received : %h",wb_pc); end

    assert(!illegal_instr)
        else begin errors++; $error("ECALL detected as illegal instruction"); end

    assert(!misaligned)
        else begin errors++; $error("Unexpected misalignment during ECALL"); end

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Unexpected write during ECALL"); end



    //================ TEST 7.3 : ILLEGAL INSTRUCTION ================

    start_test("7.3 illegal instruction");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //illegal instruction
    load_instruction(1,32'hFFFFFFFF);

    //ADDI x1,x0,100 - should not execute
    load_instruction(2,make_i_type_instr(12'd100,5'd0,3'b000,5'd1,OPCODE_OP_IMM));


    run_program(100);

    assert(illegal_instr)
        else begin errors++; $error("Illegal instruction not detected"); end

    assert(UUT.u_riscv_core.halt)
        else begin errors++; $error("CPU failed to halt after illegal instruction"); end

    assert(wb_pc==32'h00000004)
        else begin errors++; $error("Incorrect illegal instruction address || received : %h",wb_pc); end

    assert(wb_instr==32'hFFFFFFFF)
        else begin errors++; $error("Incorrect illegal instruction || received : %h",wb_instr); end

    assert(!misaligned)
        else begin errors++; $error("Unexpected misalignment"); end

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Unexpected write during illegal instruction"); end

    check_register(5'd1,32'd5);



    //================ TEST 7.4 : MISALIGNED LOAD ================

    start_test("7.4 misaligned load");

    //ADDI x1,x0,25
    load_instruction(0,make_i_type_instr(12'd25,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //LW x1,1(x0) - misaligned word
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b010,5'd1,OPCODE_LOAD));


    run_program(100);

    assert(misaligned)
        else begin errors++; $error("Misaligned load not detected"); end

    assert(wb_misaligned)
        else begin errors++; $error("LSU failed to detect misaligned load"); end

    assert(!illegal_instr)
        else begin errors++; $error("LW incorrectly detected as illegal"); end

    assert(wb_pc==32'h00000004)
        else begin errors++; $error("Incorrect misaligned load address || received : %h",wb_pc); end

    assert(!UUT.u_riscv_core.reg_write_en)
        else begin errors++; $error("Register write enabled during misaligned load"); end

    assert(!UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Unexpected memory write"); end

    //verify register remains unchanged after a clock edge
    @(posedge clk);
    #1;

    check_register(5'd1,32'd25);

    assert(wb_pc==32'h00000004)
        else begin errors++; $error("PC changed during halt"); end



    //================ TEST 7.5 : MISALIGNED STORE ================

    start_test("7.5 misaligned store");

    //ADDI x1,x0,25
    load_instruction(0,make_i_type_instr(12'd25,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0) - initialize memory
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //ADDI x2,x0,100
    load_instruction(2,make_i_type_instr(12'd100,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SW x2,2(x0) - misaligned word
    load_instruction(3,make_s_type_instr(12'd2,5'd2,5'd0,3'b010));


    run_program(100);

    assert(misaligned)
        else begin errors++; $error("Misaligned store not detected"); end

    assert(wb_misaligned)
        else begin errors++; $error("LSU failed to detect misaligned store"); end

    assert(!illegal_instr)
        else begin errors++; $error("SW incorrectly detected as illegal"); end

    assert(wb_pc==32'h0000000C)
        else begin errors++; $error("Incorrect misaligned store address || received : %h",wb_pc); end

    assert(!UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Memory write enabled during misaligned store"); end

    assert(!UUT.u_riscv_core.reg_write_en)
        else begin errors++; $error("Unexpected register write"); end

    assert(UUT.byte_enable==4'b0000)
        else begin errors++; $error("Byte enable active during misaligned store"); end

    //verify memory remains unchanged after a clock edge
    @(posedge clk);
    #1;

    check_memory(32'h00000000,32'd25);



    //================ TEST 7.6 : MISALIGNED JAL ================

    start_test("7.6 misaligned JAL");

    //ADDI x1,x0,50
    load_instruction(0,make_i_type_instr(12'd50,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //JAL x1,2 - target address = 6
    load_instruction(1,make_j_type_instr(21'd2,5'd1));


    run_program(100);

    assert(misaligned)
        else begin errors++; $error("Misaligned JAL not detected"); end

    assert(wb_instr_misaligned)
        else begin errors++; $error("Instruction misalignment not detected"); end

    assert(!illegal_instr)
        else begin errors++; $error("JAL incorrectly detected as illegal"); end

    assert(wb_pc==32'h00000004)
        else begin errors++; $error("Incorrect JAL exception address || received : %h",wb_pc); end

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Unexpected write during misaligned JAL"); end

    @(posedge clk);
    #1;

    //return address should not be written
    check_register(5'd1,32'd50);



    //================ TEST 7.7 : MISALIGNED JALR ================

    start_test("7.7 misaligned JALR");

    //ADDI x1,x0,6
    load_instruction(0,make_i_type_instr(12'd6,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,50
    load_instruction(1,make_i_type_instr(12'd50,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //JALR x2,0(x1) - target address = 6
    load_instruction(2,make_i_type_instr(12'd0,5'd1,3'b000,5'd2,OPCODE_JALR));


    run_program(100);

    assert(misaligned)
        else begin errors++; $error("Misaligned JALR not detected"); end

    assert(wb_instr_misaligned)
        else begin errors++; $error("Instruction misalignment not detected"); end

    assert(!illegal_instr)
        else begin errors++; $error("JALR incorrectly detected as illegal"); end

    assert(wb_pc==32'h00000008)
        else begin errors++; $error("Incorrect JALR exception address || received : %h",wb_pc); end

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Unexpected write during misaligned JALR"); end

    @(posedge clk);
    #1;

    check_register(5'd2,32'd50);



    //================ TEST 7.8 : MISALIGNED TAKEN BRANCH ================

    start_test("7.8 misaligned taken branch");

    //BEQ x0,x0,2 - taken, target address = 2
    load_instruction(0,make_b_type_instr(13'd2,5'd0,5'd0,3'b000));


    run_program(100);

    assert(misaligned)
        else begin errors++; $error("Misaligned branch not detected"); end

    assert(wb_instr_misaligned)
        else begin errors++; $error("Instruction misalignment not detected"); end

    assert(wb_pc==32'd0)
        else begin errors++; $error("Incorrect branch exception address || received : %h",wb_pc); end

    assert(!illegal_instr)
        else begin errors++; $error("BEQ incorrectly detected as illegal"); end

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else begin errors++; $error("Unexpected write during misaligned branch"); end



    //================ TEST 7.9 : MISALIGNED NOT TAKEN BRANCH ================

    start_test("7.9 misaligned branch not taken");

    //BNE x0,x0,2 - not taken, should continue normally
    load_instruction(0,make_b_type_instr(13'd2,5'd0,5'd0,3'b001));

    //ADDI x1,x0,10
    load_instruction(1,make_i_type_instr(12'd10,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(2,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd10);

    check_ebreak(32'h00000008);



    //============================================================
    //                 PHASE 2 : RV32I EDGE CASES
    //============================================================


    //================ TEST 8 : SHIFT AND OVERFLOW EDGE CASES ================

    start_test("8 shifts and overflow");

    //ADDI x1,x0,-1
    load_instruction(0,make_i_type_instr(-12'd1,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,1
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,31
    load_instruction(2,make_i_type_instr(12'd31,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //SLL x4,x1,x3
    load_instruction(3,make_r_type_instr(7'b0000000,5'd1,5'd3,3'b001,5'd4));

    //SRL x5,x1,x3
    load_instruction(4,make_r_type_instr(7'b0000000,5'd1,5'd3,3'b101,5'd5));

    //SRA x6,x4,x3
    load_instruction(5,make_r_type_instr(7'b0100000,5'd4,5'd3,3'b101,5'd6));

    //SLLI x7,x1,0 - shift by 0
    load_instruction(6,make_i_type_instr(12'b0000000_00000,5'd1,3'b001,5'd7,OPCODE_OP_IMM));

    //SLLI x12,x2,31
    load_instruction(7,make_i_type_instr(12'b0000000_11111,5'd2,3'b001,5'd12,OPCODE_OP_IMM));

    //SRLI x13,x1,31
    load_instruction(8,make_i_type_instr(12'b0000000_11111,5'd1,3'b101,5'd13,OPCODE_OP_IMM));

    //SRAI x14,x4,31
    load_instruction(9,make_i_type_instr(12'b0100000_11111,5'd4,3'b101,5'd14,OPCODE_OP_IMM));

    //ADDI x15,x0,33
    load_instruction(10,make_i_type_instr(12'd33,5'd0,3'b000,5'd15,OPCODE_OP_IMM));

    //SLL x16,x2,x15 - only the 5 low bits of the amount count
    load_instruction(11,make_r_type_instr(7'b0000000,5'd2,5'd15,3'b001,5'd16));

    //ADD x8,x1,x2 - wraparound
    load_instruction(12,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b000,5'd8));

    //SUB x9,x4,x2 - signed overflow
    load_instruction(13,make_r_type_instr(7'b0100000,5'd4,5'd2,3'b000,5'd9));

    //ADD x17,x9,x2 - signed overflow
    load_instruction(14,make_r_type_instr(7'b0000000,5'd9,5'd2,3'b000,5'd17));

    //SLT x10,x4,x2
    load_instruction(15,make_r_type_instr(7'b0000000,5'd4,5'd2,3'b010,5'd10));

    //SLTU x11,x4,x2
    load_instruction(16,make_r_type_instr(7'b0000000,5'd4,5'd2,3'b011,5'd11));

    //EBREAK
    load_instruction(17,32'h00100073);


    run_program(100);

    check_register(5'd4,32'h80000000);
    check_register(5'd5,32'd1);
    check_register(5'd6,32'hFFFFFFFF);
    check_register(5'd7,32'hFFFFFFFF);
    check_register(5'd12,32'h80000000);
    check_register(5'd13,32'd1);
    check_register(5'd14,32'hFFFFFFFF);
    check_register(5'd16,32'd2);

    check_register(5'd8,32'd0);
    check_register(5'd9,32'h7FFFFFFF);
    check_register(5'd17,32'h80000000);
    check_register(5'd10,32'd1);
    check_register(5'd11,32'd0);

    check_stats(22,0,0);
    check_ebreak(32'h00000044);



    //================ TEST 9 : BYTE AND HALF-WORD POSITIONS ================

    start_test("9 byte positions");

    //ADDI x1,x0,127 - 0x7F
    load_instruction(0,make_i_type_instr(12'd127,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,-128 - 0xFFFFFF80
    load_instruction(1,make_i_type_instr(-12'd128,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SW x0,0(x0) - clear the word
    load_instruction(2,make_s_type_instr(12'd0,5'd0,5'd0,3'b010));

    //SB x1,0(x0)
    load_instruction(3,make_s_type_instr(12'd0,5'd1,5'd0,3'b000));

    //SB x2,2(x0)
    load_instruction(4,make_s_type_instr(12'd2,5'd2,5'd0,3'b000));

    //SB x1,3(x0)
    load_instruction(5,make_s_type_instr(12'd3,5'd1,5'd0,3'b000));

    //LW x3,0(x0)
    load_instruction(6,make_i_type_instr(12'd0,5'd0,3'b010,5'd3,OPCODE_LOAD));

    //LB x4,3(x0) - positive byte
    load_instruction(7,make_i_type_instr(12'd3,5'd0,3'b000,5'd4,OPCODE_LOAD));

    //LB x5,2(x0) - negative byte
    load_instruction(8,make_i_type_instr(12'd2,5'd0,3'b000,5'd5,OPCODE_LOAD));

    //LH x6,2(x0) - positive half word
    load_instruction(9,make_i_type_instr(12'd2,5'd0,3'b001,5'd6,OPCODE_LOAD));

    //SH x2,0(x0)
    load_instruction(10,make_s_type_instr(12'd0,5'd2,5'd0,3'b001));

    //LW x7,0(x0)
    load_instruction(11,make_i_type_instr(12'd0,5'd0,3'b010,5'd7,OPCODE_LOAD));

    //EBREAK
    load_instruction(12,32'h00100073);


    run_program(100);

    check_register(5'd3,32'h7F80007F);
    check_register(5'd4,32'h0000007F);
    check_register(5'd5,32'hFFFFFF80);
    check_register(5'd6,32'h00007F80);
    check_register(5'd7,32'h7F80FF80);
    check_memory(32'h00000000,32'h7F80FF80);

    check_stats(17,0,0);
    check_ebreak(32'h00000030);



    //================ TEST 10.1 : MISALIGNED LH ================

    start_test("10.1 misaligned LH");

    //ADDI x1,x0,25
    load_instruction(0,make_i_type_instr(12'd25,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //LH x1,1(x0) - misaligned half word
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b001,5'd1,OPCODE_LOAD));


    run_program(100);

    check_exception(32'h00000004,1'b0,1'b1);
    check_stats(6,0,0);

    check_frozen(2);
    check_register(5'd1,32'd25); //unchanged



    //================ TEST 10.2 : MISALIGNED SH ================

    start_test("10.2 misaligned SH");

    //ADDI x1,x0,25
    load_instruction(0,make_i_type_instr(12'd25,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //ADDI x2,x0,100
    load_instruction(2,make_i_type_instr(12'd100,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SH x2,3(x0) - misaligned half word
    load_instruction(3,make_s_type_instr(12'd3,5'd2,5'd0,3'b001));


    run_program(100);

    check_exception(32'h0000000C,1'b0,1'b1);
    check_stats(8,0,0);

    check_frozen(2);
    check_memory(32'h00000000,32'd25); //unchanged



    //============================================================
    //            PHASE 3 : PIPELINE-SPECIFIC BEHAVIOR
    //============================================================


    //================ TEST 11 : FORWARDING FROM EX/MEM ================

    start_test("11 EX/MEM forwarding");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADD x2,x1,x1
    load_instruction(1,make_r_type_instr(7'b0000000,5'd1,5'd1,3'b000,5'd2));

    //EBREAK
    load_instruction(2,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd5);
    check_register(5'd2,32'd10);
    check_forward(1,2'b10,2'b10);
    check_stats(7,0,0);
    check_ebreak(32'h00000008);



    //================ TEST 12 : FORWARDING FROM MEM/WB ================

    start_test("12 MEM/WB forwarding");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x3,x0,10
    load_instruction(1,make_i_type_instr(12'd10,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //ADD x2,x1,x3
    load_instruction(2,make_r_type_instr(7'b0000000,5'd1,5'd3,3'b000,5'd2));

    //EBREAK
    load_instruction(3,32'h00100073);


    run_program(100);

    check_register(5'd2,32'd15);
    check_forward(2,2'b01,2'b10);
    check_stats(8,0,0);
    check_ebreak(32'h0000000C);



    //================ TEST 13.1 : FORWARDING PRIORITY, RS1 ================

    start_test("13.1 forwarding priority rs1");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x1,x1,3
    load_instruction(1,make_i_type_instr(12'd3,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x1,x1,2
    load_instruction(2,make_i_type_instr(12'd2,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //ADD x2,x1,x0 - x1 is in MEM and in WB
    load_instruction(3,make_r_type_instr(7'b0000000,5'd1,5'd0,3'b000,5'd2));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd10);
    check_register(5'd2,32'd10);
    check_forward(3,2'b10,2'b00);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 13.2 : FORWARDING PRIORITY, RS2 ================

    start_test("13.2 forwarding priority rs2");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x1,x1,3
    load_instruction(1,make_i_type_instr(12'd3,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x1,x1,2
    load_instruction(2,make_i_type_instr(12'd2,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //ADD x2,x0,x1 - x1 is in MEM and in WB
    load_instruction(3,make_r_type_instr(7'b0000000,5'd0,5'd1,3'b000,5'd2));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd2,32'd10);
    check_forward(3,2'b00,2'b10);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 14.1 : WB TO ID BYPASS ================

    start_test("14.1 WB to ID bypass");

    //ADDI x1,x0,7
    load_instruction(0,make_i_type_instr(12'd7,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x0,x0,0
    load_instruction(1,make_i_type_instr(12'd0,5'd0,3'b000,5'd0,OPCODE_OP_IMM));

    //ADDI x0,x0,0
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b000,5'd0,OPCODE_OP_IMM));

    //ADD x2,x1,x1 - in ID when x1 is written
    load_instruction(3,make_r_type_instr(7'b0000000,5'd1,5'd1,3'b000,5'd2));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd2,32'd14);
    check_forward(3,2'b00,2'b00);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 14.2 : X0 IS NEVER FORWARDED ================

    start_test("14.2 x0 never forwarded");

    //ADDI x0,x0,15
    load_instruction(0,make_i_type_instr(12'd15,5'd0,3'b000,5'd0,OPCODE_OP_IMM));

    //ADD x2,x0,x0
    load_instruction(1,make_r_type_instr(7'b0000000,5'd0,5'd0,3'b000,5'd2));

    //EBREAK
    load_instruction(2,32'h00100073);


    run_program(100);

    check_register(5'd2,32'd0);
    check_forward(1,2'b00,2'b00);
    check_stats(7,0,0);
    check_ebreak(32'h00000008);



    //================ TEST 15.1 : LOAD-USE HAZARD ON BOTH OPERANDS ================

    start_test("15.1 load-use hazard");

    //ADDI x1,x0,10
    load_instruction(0,make_i_type_instr(12'd10,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x2,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd2,OPCODE_LOAD));

    //ADD x3,x2,x2 - needs x2 one cycle too early
    load_instruction(3,make_r_type_instr(7'b0000000,5'd2,5'd2,3'b000,5'd3));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd2,32'd10);
    check_register(5'd3,32'd20);
    check_forward(3,2'b01,2'b01);
    check_stats(10,1,0);
    check_ebreak(32'h00000010);



    //================ TEST 15.2 : LOAD-USE HAZARD ON RS2 ONLY ================

    start_test("15.2 load-use hazard rs2");

    //ADDI x1,x0,10
    load_instruction(0,make_i_type_instr(12'd10,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x2,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd2,OPCODE_LOAD));

    //ADD x3,x0,x2
    load_instruction(3,make_r_type_instr(7'b0000000,5'd0,5'd2,3'b000,5'd3));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd3,32'd10);
    check_forward(3,2'b00,2'b01);
    check_stats(10,1,0);
    check_ebreak(32'h00000010);



    //================ TEST 15.3 : LOAD USED TWO INSTRUCTIONS LATER ================

    start_test("15.3 load without stall");

    //ADDI x1,x0,10
    load_instruction(0,make_i_type_instr(12'd10,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x2,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd2,OPCODE_LOAD));

    //ADDI x4,x0,1
    load_instruction(3,make_i_type_instr(12'd1,5'd0,3'b000,5'd4,OPCODE_OP_IMM));

    //ADD x3,x2,x2
    load_instruction(4,make_r_type_instr(7'b0000000,5'd2,5'd2,3'b000,5'd3));

    //EBREAK
    load_instruction(5,32'h00100073);


    run_program(100);

    check_register(5'd3,32'd20);
    check_forward(4,2'b01,2'b01);
    check_stats(10,0,0);
    check_ebreak(32'h00000014);



    //================ TEST 16.1 : FALSE HAZARD, I-TYPE ================

    start_test("16.1 false hazard I-type");

    //ADDI x2,x0,7
    load_instruction(0,make_i_type_instr(12'd7,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SW x2,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd2,5'd0,3'b010));

    //LW x5,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd5,OPCODE_LOAD));

    //ADDI x3,x2,5 - the immediate 5 looks like rs2 = x5
    load_instruction(3,make_i_type_instr(12'd5,5'd2,3'b000,5'd3,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd3,32'd12);
    check_register(5'd5,32'd7);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 16.2 : FALSE HAZARD, U-TYPE ================

    start_test("16.2 false hazard U-type");

    //ADDI x2,x0,7
    load_instruction(0,make_i_type_instr(12'd7,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SW x2,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd2,5'd0,3'b010));

    //LW x5,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd5,OPCODE_LOAD));

    //LUI x3,0x528 - bits of rs1 and rs2 are both 5
    load_instruction(3,make_u_type_instr(20'h00528,5'd3,OPCODE_LUI));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd3,32'h00528000);
    check_register(5'd5,32'd7);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 16.3 : LOAD TO X0 ================

    start_test("16.3 load to x0");

    //ADDI x2,x0,7
    load_instruction(0,make_i_type_instr(12'd7,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SW x2,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd2,5'd0,3'b010));

    //LW x0,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd0,OPCODE_LOAD));

    //ADD x3,x0,x0
    load_instruction(3,make_r_type_instr(7'b0000000,5'd0,5'd0,3'b000,5'd3));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd3,32'd0);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 17.1 : BRANCH OPERANDS FORWARDED ================

    start_test("17.1 branch forwarding");

    //ADDI x1,x0,0
    load_instruction(0,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //BEQ x1,x0,8 - taken only with the new x1
    load_instruction(1,make_b_type_instr(13'd8,5'd0,5'd1,3'b000));

    //ADDI x2,x0,99 - skipped
    load_instruction(2,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x4,x0,0
    load_instruction(3,make_i_type_instr(12'd0,5'd0,3'b000,5'd4,OPCODE_OP_IMM));

    //BEQ x0,x4,8 - taken only with the new x4
    load_instruction(4,make_b_type_instr(13'd8,5'd4,5'd0,3'b000));

    //ADDI x5,x0,99 - skipped
    load_instruction(5,make_i_type_instr(12'd99,5'd0,3'b000,5'd5,OPCODE_OP_IMM));

    //ADDI x3,x0,1
    load_instruction(6,make_i_type_instr(12'd1,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(7,32'h00100073);


    run_program(100);

    check_register(5'd2,32'h000005A5); //unchanged
    check_register(5'd5,32'h000005A5); //unchanged
    check_register(5'd3,32'd1);
    check_forward(1,2'b10,2'b00);
    check_forward(4,2'b00,2'b10);
    check_stats(14,0,2);
    check_ebreak(32'h0000001C);



    //================ TEST 17.2 : LOAD FOLLOWED BY A BRANCH ================

    start_test("17.2 load then branch");

    //ADDI x1,x0,0
    load_instruction(0,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x6,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd6,OPCODE_LOAD));

    //BEQ x6,x0,8 - waits one cycle, then taken
    load_instruction(3,make_b_type_instr(13'd8,5'd0,5'd6,3'b000));

    //ADDI x2,x0,99 - skipped
    load_instruction(4,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(5,32'h00100073);


    run_program(100);

    check_register(5'd2,32'h000005A5); //unchanged
    check_forward(3,2'b01,2'b00);
    check_stats(12,1,1);
    check_ebreak(32'h00000014);



    //================ TEST 18.1 : BRANCH TAKEN, TWO INSTRUCTIONS REMOVED ================

    start_test("18.1 branch flush");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //BEQ x1,x1,12
    load_instruction(1,make_b_type_instr(13'd12,5'd1,5'd1,3'b000));

    //ADDI x2,x0,99 - fetched then removed
    load_instruction(2,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,99 - fetched then removed
    load_instruction(3,make_i_type_instr(12'd99,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //ADDI x4,x0,10
    load_instruction(4,make_i_type_instr(12'd10,5'd0,3'b000,5'd4,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(5,32'h00100073);


    run_program(100);

    check_register(5'd2,32'h000005A5); //unchanged
    check_register(5'd3,32'h000005A5); //unchanged
    check_register(5'd4,32'd10);
    check_forward(2,2'b11,2'b11); //never reached EX
    check_forward(3,2'b11,2'b11); //never reached EX
    check_stats(10,0,1);
    check_ebreak(32'h00000014);



    //================ TEST 18.2 : FLUSHED STORE AND FLUSHED ILLEGAL INSTRUCTION ================

    start_test("18.2 flushed store and illegal");

    //BEQ x0,x0,12
    load_instruction(0,make_b_type_instr(13'd12,5'd0,5'd0,3'b000));

    //SW x0,0(x0) - fetched then removed
    load_instruction(1,make_s_type_instr(12'd0,5'd0,5'd0,3'b010));

    //illegal instruction - fetched then removed
    load_instruction(2,32'hFFFFFFFF);

    //ADDI x4,x0,1
    load_instruction(3,make_i_type_instr(12'd1,5'd0,3'b000,5'd4,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd4,32'd1);
    check_memory(32'h00000000,32'h000005A5); //unchanged
    check_stats(9,0,1);
    check_ebreak(32'h00000010);



    //================ TEST 18.3 : JAL FLUSHES AN EBREAK ================

    start_test("18.3 flushed EBREAK");

    //JAL x1,12
    load_instruction(0,make_j_type_instr(21'd12,5'd1));

    //EBREAK - fetched then removed
    load_instruction(1,32'h00100073);

    //LW x2,1(x0) - misaligned, fetched then removed
    load_instruction(2,make_i_type_instr(12'd1,5'd0,3'b010,5'd2,OPCODE_LOAD));

    //ADDI x4,x0,1
    load_instruction(3,make_i_type_instr(12'd1,5'd0,3'b000,5'd4,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd4);
    check_register(5'd2,32'h000005A5); //unchanged
    check_register(5'd4,32'd1);
    check_stats(9,0,1);
    check_ebreak(32'h00000010);



    //================ TEST 18.4 : BRANCH NOT TAKEN, NO LOST CYCLE ================

    start_test("18.4 branch not taken");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //BNE x1,x1,12
    load_instruction(1,make_b_type_instr(13'd12,5'd1,5'd1,3'b001));

    //ADDI x2,x0,1
    load_instruction(2,make_i_type_instr(12'd1,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,2
    load_instruction(3,make_i_type_instr(12'd2,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_register(5'd2,32'd1);
    check_register(5'd3,32'd2);
    check_stats(9,0,0);
    check_ebreak(32'h00000010);



    //================ TEST 19.1 : STORE DATA FROM EX/MEM ================

    start_test("19.1 store data EX/MEM");

    //ADDI x1,x0,42
    load_instruction(0,make_i_type_instr(12'd42,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x2,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd2,OPCODE_LOAD));

    //EBREAK
    load_instruction(3,32'h00100073);


    run_program(100);

    check_memory(32'h00000000,32'd42);
    check_register(5'd2,32'd42);
    check_forward(1,2'b00,2'b10);
    check_stats(8,0,0);
    check_ebreak(32'h0000000C);



    //================ TEST 19.2 : STORE DATA FROM MEM/WB, ADDRESS FROM EX/MEM ================

    start_test("19.2 store data and address");

    //ADDI x1,x0,42
    load_instruction(0,make_i_type_instr(12'd42,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x3,x0,8
    load_instruction(1,make_i_type_instr(12'd8,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //SW x1,4(x3) - address 12
    load_instruction(2,make_s_type_instr(12'd4,5'd1,5'd3,3'b010));

    //EBREAK
    load_instruction(3,32'h00100073);


    run_program(100);

    check_memory(32'h0000000C,32'd42);
    check_forward(2,2'b10,2'b01);
    check_stats(8,0,0);
    check_ebreak(32'h0000000C);



    //================ TEST 19.3 : LOAD FOLLOWED BY A STORE OF THE SAME REGISTER ================

    start_test("19.3 load then store");

    //ADDI x1,x0,42
    load_instruction(0,make_i_type_instr(12'd42,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x4,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd4,OPCODE_LOAD));

    //SW x4,8(x0)
    load_instruction(3,make_s_type_instr(12'd8,5'd4,5'd0,3'b010));

    //EBREAK
    load_instruction(4,32'h00100073);


    run_program(100);

    check_memory(32'h00000008,32'd42);
    check_forward(3,2'b00,2'b01);
    check_stats(10,1,0);
    check_ebreak(32'h00000010);



    //================ TEST 20.1 : JALR ADDRESS FROM THE ALU ================

    start_test("20.1 ALU then JALR");

    //ADDI x1,x0,16
    load_instruction(0,make_i_type_instr(12'd16,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //JALR x5,0(x1)
    load_instruction(1,make_i_type_instr(12'd0,5'd1,3'b000,5'd5,OPCODE_JALR));

    //ADDI x2,x0,99 - skipped
    load_instruction(2,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x2,x0,99 - skipped
    load_instruction(3,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,1
    load_instruction(4,make_i_type_instr(12'd1,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(5,32'h00100073);


    run_program(100);

    check_register(5'd5,32'd8); //return address
    check_register(5'd2,32'h000005A5); //unchanged
    check_register(5'd3,32'd1);
    check_forward(1,2'b10,2'b00);
    check_stats(10,0,1);
    check_ebreak(32'h00000014);



    //================ TEST 20.2 : JALR ADDRESS FROM A LOAD ================

    start_test("20.2 load then JALR");

    //ADDI x1,x0,20
    load_instruction(0,make_i_type_instr(12'd20,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x1,0(x0)
    load_instruction(1,make_s_type_instr(12'd0,5'd1,5'd0,3'b010));

    //LW x6,0(x0)
    load_instruction(2,make_i_type_instr(12'd0,5'd0,3'b010,5'd6,OPCODE_LOAD));

    //JALR x5,0(x6)
    load_instruction(3,make_i_type_instr(12'd0,5'd6,3'b000,5'd5,OPCODE_JALR));

    //ADDI x2,x0,99 - skipped
    load_instruction(4,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,1
    load_instruction(5,make_i_type_instr(12'd1,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(6,32'h00100073);


    run_program(100);

    check_register(5'd5,32'd16); //return address
    check_register(5'd2,32'h000005A5); //unchanged
    check_register(5'd3,32'd1);
    check_forward(3,2'b01,2'b00);
    check_stats(13,1,1);
    check_ebreak(32'h00000018);



    //================ TEST 20.3 : NESTED FUNCTION CALLS ================

    start_test("20.3 nested calls");

    //ADDI x10,x0,1
    load_instruction(0,make_i_type_instr(12'd1,5'd0,3'b000,5'd10,OPCODE_OP_IMM));

    //JAL x1,12 - call f
    load_instruction(1,make_j_type_instr(21'd12,5'd1));

    //ADDI x10,x10,100 - after the return of f
    load_instruction(2,make_i_type_instr(12'd100,5'd10,3'b000,5'd10,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(3,32'h00100073);

    //ADDI x20,x1,0 - f : save the return address
    load_instruction(4,make_i_type_instr(12'd0,5'd1,3'b000,5'd20,OPCODE_OP_IMM));

    //JAL x1,16 - call g
    load_instruction(5,make_j_type_instr(21'd16,5'd1));

    //ADDI x10,x10,10 - after the return of g
    load_instruction(6,make_i_type_instr(12'd10,5'd10,3'b000,5'd10,OPCODE_OP_IMM));

    //JALR x0,0(x20) - return from f
    load_instruction(7,make_i_type_instr(12'd0,5'd20,3'b000,5'd0,OPCODE_JALR));

    //ADDI x10,x0,0 - never executed
    load_instruction(8,make_i_type_instr(12'd0,5'd0,3'b000,5'd10,OPCODE_OP_IMM));

    //ADDI x10,x10,1 - g
    load_instruction(9,make_i_type_instr(12'd1,5'd10,3'b000,5'd10,OPCODE_OP_IMM));

    //JALR x0,0(x1) - return from g
    load_instruction(10,make_i_type_instr(12'd0,5'd1,3'b000,5'd0,OPCODE_JALR));

    //ADDI x10,x0,0 - never executed
    load_instruction(11,make_i_type_instr(12'd0,5'd0,3'b000,5'd10,OPCODE_OP_IMM));


    run_program(100);

    check_register(5'd10,32'd112); //1 + 1 + 10 + 100
    check_register(5'd20,32'd8);
    check_register(5'd1,32'd24);
    check_stats(22,0,4);
    check_ebreak(32'h0000000C);



    //================ TEST 21.1 : INSTRUCTIONS AROUND EBREAK ================

    start_test("21.1 protection after EBREAK");

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,6
    load_instruction(1,make_i_type_instr(12'd6,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(2,32'h00100073);

    //SW x2,0(x0) - must not write
    load_instruction(3,make_s_type_instr(12'd0,5'd2,5'd0,3'b010));

    //ADDI x1,x0,99 - must not write
    load_instruction(4,make_i_type_instr(12'd99,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,99 - must not write
    load_instruction(5,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));


    run_program(100);

    check_ebreak(32'h00000008);
    check_stats(7,0,0);
    check_frozen(5);

    check_register(5'd1,32'd5); //older instructions completed
    check_register(5'd2,32'd6);
    check_memory(32'h00000000,32'h000005A5); //unchanged



    //================ TEST 21.2 : MISALIGNED LOAD FOLLOWED BY AN ILLEGAL INSTRUCTION ================

    start_test("21.2 oldest exception first (MEM)");

    //LW x1,1(x0) - detected in MEM
    load_instruction(0,make_i_type_instr(12'd1,5'd0,3'b010,5'd1,OPCODE_LOAD));

    //illegal instruction - detected in ID, before the load
    load_instruction(1,32'hFFFFFFFF);


    run_program(100);

    check_exception(32'h00000000,1'b0,1'b1);
    check_stats(5,0,0);
    check_frozen(5);
    check_register(5'd1,32'h000005A5); //unchanged



    //================ TEST 21.3 : ILLEGAL INSTRUCTION FOLLOWED BY A MISALIGNED LOAD ================

    start_test("21.3 oldest exception first (ID)");

    //illegal instruction
    load_instruction(0,32'hFFFFFFFF);

    //LW x1,1(x0)
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b010,5'd1,OPCODE_LOAD));


    run_program(100);

    check_exception(32'h00000000,1'b1,1'b0);
    check_stats(5,0,0);
    check_frozen(5);
    check_register(5'd1,32'h000005A5); //unchanged



    //================ TEST 21.4 : STORE AFTER A MISALIGNED LOAD ================

    start_test("21.4 store after exception");

    //LW x1,1(x0)
    load_instruction(0,make_i_type_instr(12'd1,5'd0,3'b010,5'd1,OPCODE_LOAD));

    //SW x0,0(x0) - must not write
    load_instruction(1,make_s_type_instr(12'd0,5'd0,5'd0,3'b010));

    //ADDI x2,x0,99 - must not write
    load_instruction(2,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));


    run_program(100);

    check_exception(32'h00000000,1'b0,1'b1);
    check_frozen(5);

    check_register(5'd1,32'h000005A5); //unchanged
    check_register(5'd2,32'h000005A5); //unchanged
    check_memory(32'h00000000,32'h000005A5); //unchanged



    //================ TEST 21.5 : RESET AFTER A HALT ================

    start_test("21.5 reset after halt");

    //EBREAK
    load_instruction(0,32'h00100073);


    run_program(100);

    check_ebreak(32'h00000000);

    reset_cpu();

    assert(!halt)
        else begin errors++; $error("Reset did not release the processor"); end

    //second program
    //ADDI x1,x0,7
    load_instruction(0,make_i_type_instr(12'd7,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(1,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd7);
    check_stats(6,0,0);
    check_ebreak(32'h00000004);



    //================ TEST 21.6 : RESET DURING A PROGRAM ================

    start_test("21.6 reset during a program");

    //ADDI x1,x0,99 - in WB when reset arrives
    load_instruction(0,make_i_type_instr(12'd99,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //SW x0,0(x0) - in MEM when reset arrives
    load_instruction(1,make_s_type_instr(12'd0,5'd0,5'd0,3'b010));

    //ADDI x2,x0,99 - in EX when reset arrives
    load_instruction(2,make_i_type_instr(12'd99,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(3,32'h00100073);

    //four cycles, then reset
    rst=0;
    repeat(4) @(posedge clk);
    #1;
    reset_cpu();

    //second program
    //ADDI x3,x0,3
    load_instruction(0,make_i_type_instr(12'd3,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(1,32'h00100073);


    run_program(100);

    check_register(5'd1,32'h000005A5); //unchanged
    check_register(5'd2,32'h000005A5); //unchanged
    check_register(5'd3,32'd3);
    check_memory(32'h00000000,32'h000005A5); //unchanged
    check_stats(6,0,0);
    check_ebreak(32'h00000004);



    //================ END OF TESTS ================

    summary();

    $finish;

end

endmodule
