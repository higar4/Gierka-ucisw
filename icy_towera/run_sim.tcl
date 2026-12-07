# Uruchomienie projektu, symulacji i syntezy w trybie wsadowym Vivado:
#   vivado -mode batch -source run_sim.tcl

source create_vivado_project.tcl

launch_simulation
run all
close_sim

# Opcjonalnie odkomentuj ponizsze linie, aby od razu zrobic synteze i bitstream:
# launch_runs impl_1 -to_step write_bitstream -jobs 4
# wait_on_run impl_1
