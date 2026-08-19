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
  // ============================================================
  // ASIC Synthesis Path (LibreLane)
  // ============================================================
  sky130_fd_sc_hd__dlclkp_1 u_icg (
    .CLK  (clk),
    .GATE (enable),
    .GCLK (gclk)
  );
  
  // When enable is 0, clock is gated (active=1)
  // When enable is 1, clock is active (active=0)
  assign active = ~enable;
  
`elsif FPGA
  // ============================================================
  // FPGA Synthesis Path (ice40 for ChipDiscover)
  // ============================================================
  // Use behavioural model - NO SKY130 cells in FPGA path!
  reg enable_latched;
  
  // Latch enable on falling edge of clock (same as ASIC ICG behaviour)
  always @(negedge clk) begin
    enable_latched <= enable;
  end
  
  // Gate the clock
  assign gclk = clk & enable_latched;
  
  // Active is inverse of enable
  assign active = ~enable;
  
`else
  // ============================================================
  // Simulation Path (Cocotb / Icarus Verilog)
  // ============================================================
  reg enable_latched;
  
  // Latch on falling edge (matches ASIC behaviour)
  always @(negedge clk) begin
    enable_latched <= enable;
  end
  
  // Gate the clock
  assign gclk = clk & enable_latched;
  
  // Active is inverse of enable
  assign active = ~enable;
`endif

endmodule

`default_nettype wire
