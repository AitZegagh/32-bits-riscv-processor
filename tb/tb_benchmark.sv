`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_benchmark
// Description : Runs five programs and measures cycles, instructions, CPI,
//               IPC, stalls and redirects. The same file works with the
//               pipeline and with the single-cycle processor.
//------------------------------------------------------------------------------

// Pipeline (branch final) : keep this line
// Single-cycle (tag v1.0-single-cycle) : put // in front of it
`define PIPELINE


module tb_benchmark;
import riscv_pkg::*;
import tb_pkg::*;

    // Same clock for both processors. To estimate real execution times, use the
    // post-route frequency of each complete riscv_soc, not of riscv_core alone.
    localparam real FREQ_MHZ = 100.0;

    logic  clk = 1'b0;
    logic  rst;
    word_t pc, instr;
    logic  illegal_instr, misaligned;

    riscv_soc UUT(
    .clk_i(clk),
    .rst_i(rst),
    .pc_o(pc),
    .instr_o(instr),
    .illegal_instr_o(illegal_instr),
    .misaligned_o(misaligned)
    );

    always #5 clk=~clk;


    //================ PERFORMANCE COUNTERS ================

    // events of the current cycle
    logic halt, retire, stall, redirect, branch, taken;
    logic forward_rs1, forward_rs2;

    assign halt = UUT.u_riscv_core.halt;

`ifdef PIPELINE

    // opcode of the instruction in EX, to count only the operands it really uses
    word_t      ex_pc;
    logic [6:0] ex_opcode;
    logic       ex_valid, ex_uses_rs1, ex_uses_rs2;

    assign ex_pc       = UUT.u_riscv_core.id_ex_q.pc;
    assign ex_valid    = UUT.u_riscv_core.id_ex_q.valid;
    assign ex_opcode   = UUT.u_instruction_memory.memory[ex_pc[9:2]][6:0];
    assign ex_uses_rs1 = ((ex_opcode==OPCODE_OP) || (ex_opcode==OPCODE_OP_IMM) || (ex_opcode==OPCODE_LOAD) ||
                           (ex_opcode==OPCODE_STORE) || (ex_opcode==OPCODE_BRANCH) || (ex_opcode==OPCODE_JALR));
    assign ex_uses_rs2 = ((ex_opcode==OPCODE_OP) || (ex_opcode==OPCODE_STORE) || (ex_opcode==OPCODE_BRANCH));

    assign retire      = UUT.u_riscv_core.mem_wb_q.valid;
    assign stall       = UUT.u_riscv_core.load_use_hazard;
    assign redirect    = UUT.u_riscv_core.redirect;
    assign branch      = ex_valid && (ex_opcode==OPCODE_BRANCH);
    assign taken       = branch && UUT.u_riscv_core.branch_taken;
    assign forward_rs1 = ex_valid && ex_uses_rs1 && (UUT.u_riscv_core.id_ex_q.forward_a!=2'b00);
    assign forward_rs2 = ex_valid && ex_uses_rs2 && (UUT.u_riscv_core.id_ex_q.forward_b!=2'b00);

`else

    assign retire      = 1'b1;
    assign stall       = 1'b0;
    assign redirect    = 1'b0;
    assign branch      = (instr[6:0]==OPCODE_BRANCH);
    assign taken       = branch && UUT.u_riscv_core.branch_taken;
    assign forward_rs1 = 1'b0;
    assign forward_rs2 = 1'b0;

`endif

    // cycles and retired start at 1 to include the EBREAK itself
    int cycles, retired, stalls, redirects, branches, taken_branches, forwards;
    int errors = 0;

    always @(posedge clk) begin
        if (rst) begin
            cycles         <= 1;
            retired        <= 1;
            stalls         <= 0;
            redirects      <= 0;
            branches       <= 0;
            taken_branches <= 0;
            forwards       <= 0;
        end
        else if (!halt) begin
            cycles   <= cycles + 1;
            forwards <= forwards + int'(forward_rs1) + int'(forward_rs2);
            if (retire)   retired        <= retired + 1;
            if (stall)    stalls         <= stalls + 1;
            if (redirect) redirects      <= redirects + 1;
            if (branch)   branches       <= branches + 1;
            if (taken)    taken_branches <= taken_branches + 1;
        end
    end


    //================ TASKS ================

    task automatic load_instruction(
        input int index,
        input word_t instruction
    );

        UUT.u_instruction_memory.memory[index]=instruction;

    endtask


    task automatic check_register(
        input reg_addr_t addr,
        input word_t expected
    );

        assert(UUT.u_riscv_core.u_register_file.registers[addr]==expected)
            else begin errors++; $error("Register x%0d || expected : %0d || received : %0d",addr,expected,UUT.u_riscv_core.u_register_file.registers[addr]); end

    endtask


    task automatic check_memory(
        input word_t address,
        input word_t expected
    );

        assert(UUT.u_data_memory.memory[address[9:2]]==expected)
            else begin errors++; $error("Memory address %h || expected : %0d || received : %0d",address,expected,UUT.u_data_memory.memory[address[9:2]]); end

    endtask


    task automatic start_program;

        rst=1;
        for(int i=0;i<256;i++) load_instruction(i,32'h00100073);
        repeat(2) @(posedge clk);
        @(negedge clk);

    endtask


    task automatic run_program(input string name);

        rst=0;
        #1;

        while((cycles < 5000) && !halt) begin
             @(posedge clk);
             #1;
        end

        assert(halt)
            else begin errors++; $error("Timeout after %0d cycles",cycles); end

        assert(!illegal_instr && !misaligned)
            else begin errors++; $error("Unexpected exception"); end

        $display("%-24s %7d %7d %6.3f %6.3f %7d %9d %9d %7d %9d %9.2f",name,cycles,retired,
                 real'(cycles)/real'(retired),real'(retired)/real'(cycles),
                 stalls,redirects,branches,taken_branches,forwards,real'(cycles)/FREQ_MHZ);

`ifdef PIPELINE
        //every lost cycle is explained
        assert(cycles==retired+4+stalls+2*redirects)
            else begin errors++; $error("Cycles || expected : %0d || received : %0d",retired+4+stalls+2*redirects,cycles); end
`endif

    endtask


    initial begin

    $display("");
`ifdef PIPELINE
    $display("Processor : five-stage pipeline");
`else
    $display("Processor : single-cycle");
`endif
    $display("%-24s %7s %7s %6s %6s %7s %9s %9s %7s %9s %9s","Program","Cycles","Instr","CPI","IPC","Stalls","Redirects","Branches","Taken","Forwards","Time(us)");


    //================ BENCHMARK 1 : FIBONACCI ================

    start_program();

    //ADDI x1,x0,0 - a = F(0)
    load_instruction(0,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,1 - b = F(1)
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,20 - number of iterations
    load_instruction(2,make_i_type_instr(12'd20,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //ADD x4,x1,x2 - start of the loop
    load_instruction(3,make_r_type_instr(7'b0000000,5'd1,5'd2,3'b000,5'd4));

    //ADDI x1,x2,0
    load_instruction(4,make_i_type_instr(12'd0,5'd2,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x4,0
    load_instruction(5,make_i_type_instr(12'd0,5'd4,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x3,-1
    load_instruction(6,make_i_type_instr(-12'd1,5'd3,3'b000,5'd3,OPCODE_OP_IMM));

    //BNE x3,x0,-16
    load_instruction(7,make_b_type_instr(-13'd16,5'd0,5'd3,3'b001));

    //EBREAK
    load_instruction(8,32'h00100073);


    run_program("Fibonacci F(20)");

    check_register(5'd1,32'd6765); //F(20)
    check_register(5'd2,32'd10946); //F(21)



    //================ BENCHMARK 2 : ARRAY SUMMATION ================

    start_program();

    //ADDI x1,x0,0 - address
    load_instruction(0,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,1 - value
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //ADDI x3,x0,17
    load_instruction(2,make_i_type_instr(12'd17,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //SW x2,0(x1) - start of the first loop : array = 1, 2, ... 16
    load_instruction(3,make_s_type_instr(12'd0,5'd2,5'd1,3'b010));

    //ADDI x1,x1,4
    load_instruction(4,make_i_type_instr(12'd4,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x2,1
    load_instruction(5,make_i_type_instr(12'd1,5'd2,3'b000,5'd2,OPCODE_OP_IMM));

    //BNE x2,x3,-12
    load_instruction(6,make_b_type_instr(-13'd12,5'd3,5'd2,3'b001));

    //ADDI x1,x0,0 - address
    load_instruction(7,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x4,x0,64 - end of the array
    load_instruction(8,make_i_type_instr(12'd64,5'd0,3'b000,5'd4,OPCODE_OP_IMM));

    //ADDI x5,x0,0 - sum
    load_instruction(9,make_i_type_instr(12'd0,5'd0,3'b000,5'd5,OPCODE_OP_IMM));

    //LW x6,0(x1) - start of the second loop
    load_instruction(10,make_i_type_instr(12'd0,5'd1,3'b010,5'd6,OPCODE_LOAD));

    //ADD x5,x5,x6 - load-use
    load_instruction(11,make_r_type_instr(7'b0000000,5'd5,5'd6,3'b000,5'd5));

    //ADDI x1,x1,4
    load_instruction(12,make_i_type_instr(12'd4,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //BNE x1,x4,-12
    load_instruction(13,make_b_type_instr(-13'd12,5'd4,5'd1,3'b001));

    //EBREAK
    load_instruction(14,32'h00100073);


    run_program("Array sum, 16 words");

    check_register(5'd5,32'd136);



    //================ BENCHMARK 3 : BUBBLE SORT ================

    start_program();

    //ADDI x1,x0,0 - address
    load_instruction(0,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,8 - value
    load_instruction(1,make_i_type_instr(12'd8,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //SW x2,0(x1) - first loop : array = 8, 7, ... 1
    load_instruction(2,make_s_type_instr(12'd0,5'd2,5'd1,3'b010));

    //ADDI x1,x1,4
    load_instruction(3,make_i_type_instr(12'd4,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x2,-1
    load_instruction(4,make_i_type_instr(-12'd1,5'd2,3'b000,5'd2,OPCODE_OP_IMM));

    //BNE x2,x0,-12
    load_instruction(5,make_b_type_instr(-13'd12,5'd0,5'd2,3'b001));

    //ADDI x3,x0,28 - last position to compare
    load_instruction(6,make_i_type_instr(12'd28,5'd0,3'b000,5'd3,OPCODE_OP_IMM));

    //ADDI x1,x0,0 - start of a pass
    load_instruction(7,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //LW x5,0(x1) - start of a comparison
    load_instruction(8,make_i_type_instr(12'd0,5'd1,3'b010,5'd5,OPCODE_LOAD));

    //LW x6,4(x1)
    load_instruction(9,make_i_type_instr(12'd4,5'd1,3'b010,5'd6,OPCODE_LOAD));

    //BGE x6,x5,12 - already in order (load-use)
    load_instruction(10,make_b_type_instr(13'd12,5'd5,5'd6,3'b101));

    //SW x6,0(x1) - exchange
    load_instruction(11,make_s_type_instr(12'd0,5'd6,5'd1,3'b010));

    //SW x5,4(x1)
    load_instruction(12,make_s_type_instr(12'd4,5'd5,5'd1,3'b010));

    //ADDI x1,x1,4
    load_instruction(13,make_i_type_instr(12'd4,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //BNE x1,x3,-24 - next comparison
    load_instruction(14,make_b_type_instr(-13'd24,5'd3,5'd1,3'b001));

    //ADDI x3,x3,-4
    load_instruction(15,make_i_type_instr(-12'd4,5'd3,3'b000,5'd3,OPCODE_OP_IMM));

    //BNE x3,x0,-36 - next pass
    load_instruction(16,make_b_type_instr(-13'd36,5'd0,5'd3,3'b001));

    //EBREAK
    load_instruction(17,32'h00100073);


    run_program("Bubble sort, 8 words");

    for(int i=0;i<8;i++) check_memory(4*i,i+1);



    //================ BENCHMARK 4 : ARITHMETIC DEPENDENCY CHAIN ================

    start_program();

    //ADDI x1,x0,0
    load_instruction(0,make_i_type_instr(12'd0,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x1,x1,1 - 100 times, each one needs the result just before it
    for(int i=1;i<=100;i++)
        load_instruction(i,make_i_type_instr(12'd1,5'd1,3'b000,5'd1,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(101,32'h00100073);


    run_program("Dependency chain, 100");

    check_register(5'd1,32'd100);


    //================ BENCHMARK 5 : INDEPENDENT ALU OPERATIONS ================

    start_program();

    //ADDI x1 to x20, x0, i - no dependency
    for(int i=0;i<100;i++)
        load_instruction(i,make_i_type_instr(12'(i),5'd0,3'b000,reg_addr_t'(1+i%20),OPCODE_OP_IMM));

    //EBREAK
    load_instruction(100,32'h00100073);


    run_program("Independent ALU, 100");

    for(int i=80;i<100;i++) check_register(reg_addr_t'(1+i%20),i);


    //================ END ================

    $display("");
    if(errors==0) $display("Results : all correct");
    else          $display("Results : FAIL (%0d errors)",errors);

    $finish;

    end

endmodule
