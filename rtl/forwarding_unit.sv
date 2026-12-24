`timescale 1ns / 1ps

//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : forwarding_unit
// Description : Detects register data dependencies between pipeline stages
//               and generates forwarding control signals to resolve
//               read-after-write (RAW) data hazards.
//------------------------------------------------------------------------------

module forwarding_unit
import riscv_pkg::*;
(
    // Source register addresses from ID/EX
    input  reg_addr_t  rs1_addr_i,
    input  reg_addr_t  rs2_addr_i,

    // Destination register and control signals from EX/MEM
    input  reg_addr_t  ex_mem_rd_addr_i,
    input  logic       ex_mem_reg_write_i,
    input  logic       ex_mem_valid_i,
    input  logic       ex_mem_mem_read_i,

    // Destination register and control signals from MEM/WB
    input  reg_addr_t  mem_wb_rd_addr_i,
    input  logic       mem_wb_reg_write_i,
    input  logic       mem_wb_valid_i,

    // Forwarding selection signals
    output logic [1:0] forward_a_o,
    output logic [1:0] forward_b_o
);

    // Forwarding encoding
    // 2'b00 : Original register data from ID/EX
    // 2'b01 : Forward write-back data from MEM/WB
    // 2'b10 : Forward execution result from EX/MEM
    // 2'b11 : Reserved


    //================ FORWARDING LOGIC ================

    always_comb begin

        // Default selection : use original register operands
        forward_a_o = 2'b00;
        forward_b_o = 2'b00;


        //================ OPERAND A ================

        // EX/MEM forwarding has priority over MEM/WB forwarding
        if (ex_mem_valid_i                  &&
            ex_mem_reg_write_i              &&
            (ex_mem_rd_addr_i != 5'd0)      &&
            (ex_mem_rd_addr_i == rs1_addr_i)) begin

            // Load data is unavailable through the EX/MEM result
            if (!ex_mem_mem_read_i)
                forward_a_o = 2'b10;

        end

        // Forward the write-back result from MEM/WB
        else if (mem_wb_valid_i                  &&
                 mem_wb_reg_write_i              &&
                 (mem_wb_rd_addr_i != 5'd0)      &&
                 (mem_wb_rd_addr_i == rs1_addr_i)) begin

            forward_a_o = 2'b01;

        end


        //================ OPERAND B ================

        // EX/MEM forwarding has priority over MEM/WB forwarding
        if (ex_mem_valid_i                  &&
            ex_mem_reg_write_i              &&
            (ex_mem_rd_addr_i != 5'd0)      &&
            (ex_mem_rd_addr_i == rs2_addr_i)) begin

            // Load data is unavailable through the EX/MEM result
            if (!ex_mem_mem_read_i)
                forward_b_o = 2'b10;

        end

        // Forward the write-back result from MEM/WB
        else if (mem_wb_valid_i                  &&
                 mem_wb_reg_write_i              &&
                 (mem_wb_rd_addr_i != 5'd0)      &&
                 (mem_wb_rd_addr_i == rs2_addr_i)) begin

            forward_b_o = 2'b01;

        end

    end

endmodule