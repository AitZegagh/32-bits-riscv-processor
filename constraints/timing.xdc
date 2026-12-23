#------------------------------------------------------------------------------
# Author      : Riadh Ait Zegagh
# Project     : RV32I RISC-V Processor
# File        : timing.xdc
# Description : Primary clock constraint for synthesis and implementation
#               of the single-cycle RISC-V processor core.
#------------------------------------------------------------------------------

# Main processor clock - 100 MHz
create_clock -name clk -period 10.000 [get_ports clk_i]
 