// =============================================================================
// clock_gate.v - WITH CORRECT POLARITY active OUTPUT
// =============================================================================
`default_nettype none

module clock_gate (
  input  wire clk,
  input  wire enable,
  output wire gclk,
  output wire active   // 1 = clock is gated (inactive), 0 = clock is active
);

`ifdef SYNTHESIS
  // Silicon path — use the SKY130 ICG primitive
  // The SKY130 ICG cell has these ports: CLK, GATE, GCLK (no power pins needed)
  sky130_fd_sc_hd__dlclkp_1 u_icg (
    .CLK  (clk),
    .GATE (enable),
    .GCLK (gclk)
    // Power pins are connected automatically by the tool
  );
  
  // When enable is 0, clock is gated (active=1)
  // When enable is 1, clock is active (active=0)
  assign active = ~enable;
  
`else
  // Simulation path - behavioral model
  reg enable_latched;
  always @(*) if (!clk) enable_latched = enable;
  assign gclk = clk & enable_latched;
  
  // In simulation, active is the inverse of enable
  assign active = ~enable;
`endif

endmodule

`default_nettype wire
