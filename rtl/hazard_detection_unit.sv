`timescale 1ns / 1ps

//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : hazard_detection_unit
// Description : Detects load-use data hazards between the instruction
//               decode and execution stages and requests a pipeline
//               stall when forwarding cannot resolve the dependency.
//------------------------------------------------------------------------------

module hazard_detection_unit
import riscv_pkg::*;
(
 
    input  logic       if_id_valid_i,
    input  reg_addr_t  rs1_addr_i,
    input  reg_addr_t  rs2_addr_i,
    input  logic       uses_rs1_i,
    input  logic       uses_rs2_i,
    input  logic       id_ex_valid_i,
    input  logic       id_ex_mem_read_i,
    input  reg_addr_t  id_ex_rd_addr_i,

    
    output logic       load_use_hazard_o
);

    // Detect load-use hazards when a valid instruction in ID
    // requires a register being loaded by the instruction in EX
    assign load_use_hazard_o=(if_id_valid_i) && 
                             (id_ex_valid_i) && 
                             (id_ex_mem_read_i) && 
                             (id_ex_rd_addr_i != 5'd0) &&
                             ((uses_rs1_i && (rs1_addr_i==id_ex_rd_addr_i)) || (uses_rs2_i && (rs2_addr_i==id_ex_rd_addr_i)));



  


endmodule