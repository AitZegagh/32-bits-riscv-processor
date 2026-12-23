`timescale 1ns / 1ps


//------------------------------------------------------------------------------
// Author      : Riadh Ait Zegagh
// Project     : RV32I RISC-V Processor
// Module      : load_store_unit
// Description : Combinational load/store unit responsible for data
//               alignment, byte-enable generation, sign and zero extension,
//               and misaligned memory access detection.
//------------------------------------------------------------------------------


module load_store_unit
import riscv_pkg::*;
    (
        input word_t addr_i, //memory address calulcated by alu
        input word_t store_data_i, //data we want to store STORE
        input word_t mem_rdata_i, //data retrieved from memory LOAD
        input logic mem_read_i, //enable memory read
        input logic mem_write_i, //enable memory write
        input mem_size_t mem_size_i, //byte, half or word
        input logic mem_unsigned_i, //sign or zero extension for LOAD only

        output word_t load_data_o, //extracted data
        output word_t mem_wdata_o, //data to store
        output logic [3:0] byte_enable_o, //select which bytes to overwrite in the store operations
        output logic misaligned_o ///flag misaligned access : check addr_i[0] for halfword and addr_i[1:0] for word, byte is always aligned
    );
    
    
    logic [7:0] selected_byte;
    logic [15:0] selected_half;
    always_comb begin
        misaligned_o=0;
        
        if(mem_read_i || mem_write_i) begin
            case(mem_size_i)
                MEM_BYTE : misaligned_o=0;
                MEM_HALF : misaligned_o=addr_i[0]; //even number always end in zero
                MEM_WORD : misaligned_o=(addr_i[1:0]!=2'b00); //multiple of four ends in two zeros
                default : misaligned_o = 0;
            endcase
        end
    end
    
    
    always_comb begin
        //select byte
        case(addr_i[1:0]) 
            2'b00 : selected_byte=mem_rdata_i[7:0];
            2'b01 : selected_byte=mem_rdata_i[15:8];
            2'b10 : selected_byte=mem_rdata_i[23:16];
            2'b11 : selected_byte=mem_rdata_i[31:24];
            default : selected_byte='0;
        endcase
    end
    
    
    always_comb begin
        //select half word
        selected_half=(addr_i[1]==0) ? mem_rdata_i[15:0] : mem_rdata_i[31:16]; 
          
    end
    
    
    always_comb begin 
        load_data_o='0;
        
        if(mem_read_i && !misaligned_o) begin   
            case(mem_size_i)
                MEM_BYTE : begin
                    if(mem_unsigned_i)
                        load_data_o={24'b0,selected_byte}; //LBU
                    else 
                        load_data_o={{24{selected_byte[7]}},selected_byte}; //LB
                    
                end
                
                MEM_HALF : begin
                    if(mem_unsigned_i)
                        load_data_o={16'b0,selected_half};
                    else    
                        load_data_o={{16{selected_half[15]}},selected_half};
   
                end
                
                MEM_WORD : begin
                    load_data_o=mem_rdata_i;
                end
                
                default : load_data_o='0;
                
            endcase    
        end            
            
    end        
    
    
    always_comb begin
        mem_wdata_o='0;
        byte_enable_o=4'b0000;
        
        if(mem_write_i && !misaligned_o) begin
            case(mem_size_i)
                
                MEM_BYTE : begin
                    case(addr_i[1:0])
                    
                        2'b00 : begin
                            mem_wdata_o={24'b0,store_data_i[7:0]};
                            byte_enable_o=4'b0001;
                        end
                        
                        2'b01 : begin
                            mem_wdata_o={16'b0,store_data_i[7:0],8'b0};
                            byte_enable_o=4'b0010;
                        end
                        
                        2'b10 : begin
                            mem_wdata_o={8'b0,store_data_i[7:0],16'b0};
                            byte_enable_o=4'b0100;
                        end
                        
                        2'b11 : begin
                            mem_wdata_o={store_data_i[7:0],24'b0};
                            byte_enable_o=4'b1000;
                        end
                    endcase
                end
                        
                MEM_HALF : begin
                    if(addr_i[1]==1) begin
                        mem_wdata_o={store_data_i[15:0],16'b0};
                        byte_enable_o=4'b1100;
                    end
                    else begin
                        mem_wdata_o={16'b0,store_data_i[15:0]};
                        byte_enable_o=4'b0011;
                    end
               end
               
               
               MEM_WORD : begin
                    byte_enable_o=4'b1111;
                    mem_wdata_o=store_data_i;
               end
               
               default : begin
                    mem_wdata_o='0;
                    byte_enable_o=4'b0000;
                end
            endcase
        end                        
    end                            
        
    
    
    
    
            
            
endmodule
