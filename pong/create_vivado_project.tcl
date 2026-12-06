# Skrypt tworzacy projekt Vivado dla gry Ping-Pong 2D (AUP-ZU3)
# Uruchomienie: w Vivado Tcl Console wpisz:
#   cd <sciezka_do_folderu_lab6>/pong
#   source create_vivado_project.tcl

set proj_name "pong_lab6"
set proj_dir  "./vivado_proj"
set part_name "xczu3eg-sfvc784-2-e"

create_project $proj_name $proj_dir -part $part_name -force

add_files -norecurse [list \
    "./src/PS2_Kbd.vhd" \
    "./src/OLED_Txt.vhd" \
    "./src/pong_game.vhd" \
    "./src/pong_oled.vhd" \
    "./src/pong_top.vhd" \
]

add_files -fileset constrs_1 -norecurse "./constraints/pong.xdc"
add_files -fileset sim_1     -norecurse "./sim/pong_tb.vhd"

set_property top pong_top [current_fileset]
set_property top pong_tb  [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Projekt $proj_name zostal utworzony w $proj_dir."
puts "Aby uruchomic symulacje, wpisz: launch_simulation; run all"
