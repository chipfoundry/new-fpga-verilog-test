# Read liberty from the run directory (nominal corner)
read_liberty ./librelane/runs/run-20260724-104237/55-openroad-stapostpnr/nom_tt_025C_1v80/tt_um_silicon_dreams__nom_tt_025C_1v80.lib

# Read the ODB file
read_odb ./librelane/runs/run-20260724-104237/final/odb/tt_um_silicon_dreams.odb

# Show GUI
gui::show
