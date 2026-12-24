#------------------------------------------------------------------------------
# Post-route frequency of the complete processor (core + memories),
# for the single-cycle version and for the pipeline.
#
# Does not open or modify any Vivado project and does not change the sources.
# Everything is written in a new folder, soc_timing, next to this script.
#
# In the Vivado Tcl shell:   source C:/path/to/soc_timing.tcl
#------------------------------------------------------------------------------

# Folders that contain rtl/ : adapt them if needed
set versions {
    single_cycle  C:/Users/aitze/Documents/riscv_v1
    pipeline      C:/Users/aitze/Documents/RISCV-P_SV
}

set part   xc7a35tcpg236-1
set period 10.000

set here   [file dirname [file normalize [info script]]]
set out    [file join $here soc_timing]
set result {}

foreach {name dir} $versions {

    set work [file join $out $name]
    file mkdir $work

    # Same 255-instruction program for both versions
    file copy -force [file join $here program_timing.mem] [file join $work program.mem]

    # Clock constraint
    set f [open [file join $work clock.xdc] w]
    puts $f "create_clock -name clk -period $period \[get_ports clk_i\]"
    close $f

    cd $work
    create_project -in_memory -part $part

    # The package must be compiled first
    set pkg [file join $dir rtl riscv_pkg.sv]
    read_verilog -sv $pkg
    foreach src [lsort [glob [file join $dir rtl *.sv]]] {
        if {[file tail $src] ne "riscv_pkg.sv"} { read_verilog -sv $src }
    }
    read_mem [file join $work program.mem]
    read_xdc [file join $work clock.xdc]

    synth_design -top riscv_soc -part $part -mode out_of_context
    opt_design
    place_design
    phys_opt_design
    route_design

    report_timing_summary -file [file join $work timing_summary.rpt]
    report_timing -max_paths 5 -file [file join $work critical_path.rpt]
    report_utilization -file [file join $work utilization.rpt]

    set wns  [get_property SLACK [get_timing_paths -setup -max_paths 1]]
    set fmax [expr {1000.0 / ($period - $wns)}]
    lappend result [format "%-14s WNS = %7.3f ns   Fmax = %6.1f MHz" $name $wns $fmax]

    close_project
    cd $here
}

puts "=============================================="
foreach line $result { puts $line }
puts "=============================================="
