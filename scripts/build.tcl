# Optional one-shot build: creates the Vivado project and generates the bitstream.
#
#   Windows:  open "Vivado 20xx.x Tcl Shell", then
#             cd C:/path/to/door_lock
#             source scripts/build.tcl
#   Linux:    cd door_lock && vivado -mode batch -source scripts/build.tcl
#
# Change the part to xc7a50tcsg324-1 if your board is the Nexys A7-50T.

set proj_dir [file normalize ./vivado_proj]
create_project door_lock $proj_dir -part xc7a100tcsg324-1 -force

add_files [glob ./src/*.v]
add_files -fileset constrs_1 ./constraints/nexys_a7.xdc
add_files -fileset sim_1 [glob ./sim/*.v]

set_property top door_lock_top [current_fileset]
set_property top tb_door_lock_fsm [get_filesets sim_1]
update_compile_order -fileset sources_1

launch_runs synth_1 -jobs 4
wait_on_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

puts "Bitstream: $proj_dir/door_lock.runs/impl_1/door_lock_top.bit"
