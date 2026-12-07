# Skrypt tworzacy projekt Vivado dla gry Icy Tower - wersja Claude (AUP-ZU3)
# Uruchomienie: w Vivado Tcl Console wpisz:
#   cd <sciezka>/icy_towerc
#   source create_vivado_project.tcl

set proj_name "icy_towerc"
set proj_dir  "./vivado_proj"
set part_name "xczu3eg-sfvc784-2-e"

create_project $proj_name $proj_dir -part $part_name -force

add_files -norecurse [list \
    "./src/PS2_Kbd.vhd" \
    "./src/OLED_Txt.vhd" \
    "./src/icy_tower_pkg.vhd" \
    "./src/icy_tower_game.vhd" \
    "./src/icy_tower_oled.vhd" \
    "./src/icy_tower_top.vhd" \
]

add_files -fileset constrs_1 -norecurse "./constraints/lab6.xdc"
add_files -fileset sim_1     -norecurse "./sim/icy_tower_tb.vhd"

set_property top icy_tower_top [current_fileset]
set_property top icy_tower_tb  [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {10us} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Projekt $proj_name zostal utworzony w $proj_dir."
puts "Aby uruchomic symulacje, wpisz: launch_simulation; run 10us"
