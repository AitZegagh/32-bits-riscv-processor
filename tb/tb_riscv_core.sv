`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_riscv_core
// Description : Self-checking integration testbench for the single-cycle
//               RISC-V processor and its instruction and data memories.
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
    
    
    task automatic check_register(
        input reg_addr_t addr,
        input word_t expected
    );
    
    assert(UUT.u_riscv_core.u_register_file.registers[addr]==expected)
        else $error("Register address : %h || expected value : %h || received : %h ",addr,expected,UUT.u_riscv_core.u_register_file.registers[addr]);
        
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
            else $error("Reset failed || expected PC : 0 || received : %h",pc);
    endtask
    
    
    task automatic run_program(
        input int max_cycles
        );
        int cycle=0;
        rst=0;
        #1;
        
        while((cycle < max_cycles) && !UUT.u_riscv_core.halt) begin
             @(posedge clk);
             #1;
             cycle=cycle+1;
        end
        
        assert(UUT.u_riscv_core.halt)
            else $fatal(1,"Timeout after %0d cycles || PC : %h || instruction : %h",cycle,pc,instr);
    
       
    
    endtask
    
        task automatic check_execution(
        input word_t expected_pc
    );

        assert(!illegal_instr)
            else $error("Illegal instruction detected at PC : %h || instruction : %h",pc,instr);

        assert(!misaligned)
            else $error("Misaligned access detected at PC : %h || instruction : %h",pc,instr);

        assert(pc==expected_pc)
            else $error("Incorrect halt address || expected : %h || received : %h",expected_pc,pc);

        assert(instr==32'h00100073)
            else $error("Expected EBREAK || received : %h",instr);

        assert(UUT.u_riscv_core.sys_op==SYS_EBREAK)
            else $error("Incorrect system operation");

    endtask


    task automatic check_memory(
        input word_t address,
        input word_t expected
    );

        assert(UUT.u_data_memory.memory[address[9:2]]==expected)
            else $error("Memory address : %h || expected : %h || received : %h", address,expected,UUT.u_data_memory.memory[address[9:2]]);

    endtask
    
    
     task automatic check_ebreak(
        input word_t expected_pc
    );

        assert(!illegal_instr)
            else $error("Illegal instruction detected at PC : %h || instruction : %h",pc,instr);

        assert(!misaligned)
            else $error("Misaligned access detected at PC : %h || instruction : %h",pc,instr);

        assert(pc==expected_pc)
            else $error("Incorrect halt address || expected : %h || received : %h",expected_pc,pc);

        assert(instr==32'h00100073)
            else $error("Expected EBREAK || received : %h",instr);

        assert(UUT.u_riscv_core.sys_op==SYS_EBREAK)
            else $error("EBREAK incorrectly decoded");

        assert(UUT.u_riscv_core.halt)
            else $error("CPU failed to halt");

        assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
            else $error("Unexpected write during halt");

    endtask
    
    
    
    
        
   
   
    
    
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

        $display("TEST 1 : ARITHMETIC OPERATIONS");
    
        reset_cpu();
    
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

        $display("TEST 2 : LOGICAL OPERATIONS");
    
        reset_cpu();
    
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

    $display("TEST 3 : SHIFTS AND COMPARISONS");

        reset_cpu();
    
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

        $display("TEST 4 : MEMORY OPERATIONS");
    
        reset_cpu();
    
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

        $display("TEST 5 : CONDITIONAL BRANCHES");
    
        reset_cpu();
    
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

        $display("TEST 6 : JUMPS AND UPPER IMMEDIATES");
    
        reset_cpu();
    
    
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

    $display("TEST 7 : SYSTEM AND EXCEPTIONS");


    //================ TEST 7.1 : FENCE AND EBREAK ================

    reset_cpu();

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

    reset_cpu();

    //ECALL
    load_instruction(0,32'h00000073);

    run_program(100);

    assert(UUT.u_riscv_core.halt)
        else $error("ECALL failed to halt CPU");

    assert(UUT.u_riscv_core.sys_op==SYS_ECALL)
        else $error("ECALL incorrectly decoded");

    assert(pc==32'd0)
        else $error("Incorrect ECALL address || received : %h",pc);

    assert(!illegal_instr)
        else $error("ECALL detected as illegal instruction");

    assert(!misaligned)
        else $error("Unexpected misalignment during ECALL");

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else $error("Unexpected write during ECALL");



    //================ TEST 7.3 : ILLEGAL INSTRUCTION ================

    reset_cpu();

    //ADDI x1,x0,5
    load_instruction(0,make_i_type_instr(12'd5,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //illegal instruction
    load_instruction(1,32'hFFFFFFFF);

    //ADDI x1,x0,100 - should not execute
    load_instruction(2,make_i_type_instr(12'd100,5'd0,3'b000,5'd1,OPCODE_OP_IMM));


    run_program(100);

    assert(illegal_instr)
        else $error("Illegal instruction not detected");

    assert(UUT.u_riscv_core.halt)
        else $error("CPU failed to halt after illegal instruction");

    assert(pc==32'h00000004)
        else $error("Incorrect illegal instruction address || received : %h",pc);

    assert(instr==32'hFFFFFFFF)
        else $error("Incorrect illegal instruction || received : %h",instr);

    assert(!misaligned)
        else $error("Unexpected misalignment");

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else $error("Unexpected write during illegal instruction");

    check_register(5'd1,32'd5);



    //================ TEST 7.4 : MISALIGNED LOAD ================

    reset_cpu();

    //ADDI x1,x0,25
    load_instruction(0,make_i_type_instr(12'd25,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //LW x1,1(x0) - misaligned word
    load_instruction(1,make_i_type_instr(12'd1,5'd0,3'b010,5'd1,OPCODE_LOAD));


    run_program(100);

    assert(misaligned)
        else $error("Misaligned load not detected");

    assert(UUT.u_riscv_core.misaligned)
        else $error("LSU failed to detect misaligned load");

    assert(!illegal_instr)
        else $error("LW incorrectly detected as illegal");

    assert(pc==32'h00000004)
        else $error("Incorrect misaligned load address || received : %h",pc);

    assert(!UUT.u_riscv_core.reg_write_en)
        else $error("Register write enabled during misaligned load");

    assert(!UUT.u_riscv_core.mem_write_en)
        else $error("Unexpected memory write");

    //verify register remains unchanged after a clock edge
    @(posedge clk);
    #1;

    check_register(5'd1,32'd25);

    assert(pc==32'h00000004)
        else $error("PC changed during halt");



    //================ TEST 7.5 : MISALIGNED STORE ================

    reset_cpu();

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
        else $error("Misaligned store not detected");

    assert(UUT.u_riscv_core.misaligned)
        else $error("LSU failed to detect misaligned store");

    assert(!illegal_instr)
        else $error("SW incorrectly detected as illegal");

    assert(pc==32'h0000000C)
        else $error("Incorrect misaligned store address || received : %h",pc);

    assert(!UUT.u_riscv_core.mem_write_en)
        else $error("Memory write enabled during misaligned store");

    assert(!UUT.u_riscv_core.reg_write_en)
        else $error("Unexpected register write");

    assert(UUT.byte_enable==4'b0000)
        else $error("Byte enable active during misaligned store");

    //verify memory remains unchanged after a clock edge
    @(posedge clk);
    #1;

    check_memory(32'h00000000,32'd25);



    //================ TEST 7.6 : MISALIGNED JAL ================

    reset_cpu();

    //ADDI x1,x0,50
    load_instruction(0,make_i_type_instr(12'd50,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //JAL x1,2 - target address = 6
    load_instruction(1,make_j_type_instr(21'd2,5'd1));


    run_program(100);

    assert(misaligned)
        else $error("Misaligned JAL not detected");

    assert(UUT.u_riscv_core.instr_misaligned)
        else $error("Instruction misalignment not detected");

    assert(!illegal_instr)
        else $error("JAL incorrectly detected as illegal");

    assert(pc==32'h00000004)
        else $error("Incorrect JAL exception address || received : %h",pc);

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else $error("Unexpected write during misaligned JAL");

    @(posedge clk);
    #1;

    //return address should not be written
    check_register(5'd1,32'd50);



    //================ TEST 7.7 : MISALIGNED JALR ================

    reset_cpu();

    //ADDI x1,x0,6
    load_instruction(0,make_i_type_instr(12'd6,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //ADDI x2,x0,50
    load_instruction(1,make_i_type_instr(12'd50,5'd0,3'b000,5'd2,OPCODE_OP_IMM));

    //JALR x2,0(x1) - target address = 6
    load_instruction(2,make_i_type_instr(12'd0,5'd1,3'b000,5'd2,OPCODE_JALR));


    run_program(100);

    assert(misaligned)
        else $error("Misaligned JALR not detected");

    assert(UUT.u_riscv_core.instr_misaligned)
        else $error("Instruction misalignment not detected");

    assert(!illegal_instr)
        else $error("JALR incorrectly detected as illegal");

    assert(pc==32'h00000008)
        else $error("Incorrect JALR exception address || received : %h",pc);

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else $error("Unexpected write during misaligned JALR");

    @(posedge clk);
    #1;

    check_register(5'd2,32'd50);



    //================ TEST 7.8 : MISALIGNED TAKEN BRANCH ================

    reset_cpu();

    //BEQ x0,x0,2 - taken, target address = 2
    load_instruction(0,make_b_type_instr(13'd2,5'd0,5'd0,3'b000));


    run_program(100);

    assert(misaligned)
        else $error("Misaligned branch not detected");

    assert(UUT.u_riscv_core.instr_misaligned)
        else $error("Instruction misalignment not detected");

    assert(pc==32'd0)
        else $error("Incorrect branch exception address || received : %h",pc);

    assert(!illegal_instr)
        else $error("BEQ incorrectly detected as illegal");

    assert(!UUT.u_riscv_core.reg_write_en && !UUT.u_riscv_core.mem_write_en)
        else $error("Unexpected write during misaligned branch");



    //================ TEST 7.9 : MISALIGNED NOT TAKEN BRANCH ================

    reset_cpu();

    //BNE x0,x0,2 - not taken, should continue normally
    load_instruction(0,make_b_type_instr(13'd2,5'd0,5'd0,3'b001));

    //ADDI x1,x0,10
    load_instruction(1,make_i_type_instr(12'd10,5'd0,3'b000,5'd1,OPCODE_OP_IMM));

    //EBREAK
    load_instruction(2,32'h00100073);


    run_program(100);

    check_register(5'd1,32'd10);

    check_ebreak(32'h00000008);



    //================ END OF TESTS ================

    $display("========================================");
    $display("ALL CPU INTEGRATION TESTS COMPLETED");
    $display("========================================");

    $finish;

end

endmodule