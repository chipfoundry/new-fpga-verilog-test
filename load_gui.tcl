# Load liberty libraries
read_liberty /nix/store/xbkprxydv2rdc8rapr3ygn95xr0468j3-python3-3.13.9-env/lib/python3.13/site-packages/librelane/pdk/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

# Load LEF
read_lef /nix/store/xbkprxydv2rdc8rapr3ygn95xr0468j3-python3-3.13.9-env/lib/python3.13/site-packages/librelane/pdk/sky130A/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef

# Find latest run
set latest_run [exec ls -t ./librelane/runs/ | head -1]

# Read ODB
read_odb ./librelane/runs/$latest_run/final/odb/tt_um_silicon_dreams.odb

# Show GUI
gui::show
