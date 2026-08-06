#!/bin/bash
# scripts/fix_synthesis_errors.sh

echo "=========================================="
echo "Fixing All Synthesis Errors"
echo "=========================================="

# 1. Fix clock_gate.v - remove power pins
echo "1. Fixing clock_gate.v..."
cat > src/clock_gate.v << 'CLK_EOF'
`default_nettype none

module clock_gate (
  input  wire clk,
  input  wire enable,
  output wire gclk
);

`ifdef SYNTHESIS
  sky130_fd_sc_hd__dlclkp_1 u_icg (
    .CLK  (clk),
    .GATE (enable),
    .GCLK (gclk)
  );
`else
  reg enable_latched;
  always @(*) if (!clk) enable_latched = enable;
  assign gclk = clk & enable_latched;
`endif

endmodule

`default_nettype wire
CLK_EOF
echo "   [OK] clock_gate.v fixed"

# 2. Remove duplicate blackbox
echo ""
echo "2. Handling duplicate blackbox..."
if [ -f "src/axiom_blackbox_sim.v" ]; then
    mv src/axiom_blackbox_sim.v src/axiom_blackbox_sim.v.bak
    echo "   [OK] Renamed axiom_blackbox_sim.v to .bak"
fi

# 3. Fix top.v - remove old ports
echo ""
echo "3. Fixing top.v..."
sed -i '/\.axiom_rst/d' src/top.v
sed -i '/\.granted/d' src/top.v
echo "   [OK] Removed axiom_rst and granted from top.v"

# 4. Check if run-librelane.sh exists
echo ""
echo "4. Checking for LibreLane script..."
if [ -f "scripts/run-librelane.sh" ]; then
    echo "   [OK] Found run-librelane.sh"
    echo ""
    echo "5. Running synthesis..."
    ./scripts/run-librelane.sh
elif [ -f "scripts/run-librelane-local.sh" ]; then
    echo "   [OK] Found run-librelane-local.sh"
    echo ""
    echo "5. Running synthesis..."
    ./scripts/run-librelane-local.sh
else
    echo "   [FAIL] No LibreLane script found!"
    echo "   Available scripts:"
    ls -la scripts/
    exit 1
fi
