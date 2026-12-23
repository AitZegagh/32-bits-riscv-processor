`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : tb_register_file
// Description : Self-checking testbench for the register file, covering
//               dual-port reads, synchronous writes, write enable and
//               hardware protection of register x0.
//------------------------------------------------------------------------------


module tb_register_file;
import riscv_pkg::*;

logic clk=1'b0;
logic we=1'b0;

reg_addr_t rs1_addr;
reg_addr_t rs2_addr;
reg_addr_t rd_addr;

word_t rs1_data;
word_t rs2_data;
word_t rd_data;

register_file UUT(
    .clk_i(clk),
    .we_i(we),
    .rs1_addr_i(rs1_addr),
    .rs2_addr_i(rs2_addr),
    .rd_addr_i(rd_addr),
    .rs1_data_o(rs1_data),
    .rs2_data_o(rs2_data),
    .rd_data_i(rd_data)
    );
    
   
    always #5 clk=~clk;
    
    task automatic write_register(
        input reg_addr_t addr,
        input word_t data
        );
        
        @(negedge clk);
        we = 1'b1;
        rd_addr=addr;
        rd_data=data;
     
        //register_file writes during the posedge
     
     
        @(negedge clk);
        we=1'b0;
     endtask
     
     
     task automatic check_registers(
        input reg_addr_t addr1,
        input word_t expected1,
        input reg_addr_t addr2,
        input word_t expected2
        );
        
        rs1_addr=addr1;
        rs2_addr=addr2;
      
        
        
        #5;
        //asynchronus read
        assert(rs1_data==expected1)
            else $error("read1 failed : %d || expected : %d || received : %d", addr1,expected1,rs1_data);
        assert(rs2_data==expected2)
            else $error("read2 failed : %d || expected : %d || received : %d", addr2,expected2,rs2_data);
      endtask
      
      initial begin
      write_register(5'd0, 32'd15); //verifying x0 by itself
      for(int i=1;i<REG_COUNT;i++) begin
        write_register(reg_addr_t'(i),i*2);
      end
      
      
      for(int i=0;i<REG_COUNT;i++) begin
        check_registers(reg_addr_t'(i),i*2,reg_addr_t'(REG_COUNT-1-i),(REG_COUNT-1-i)*2);
      end
      
      
      $finish;
      
      end
endmodule
