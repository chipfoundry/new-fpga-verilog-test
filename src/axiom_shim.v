// =============================================================================
// axiom_shim.v
// =============================================================================
`default_nettype none

module axiom_shim (
  input  wire       clk,
  input  wire       rst_n,
  input  wire       axiom_rst,
  input  wire       granted,
  input  wire [3:0] cmd_in,
  input  wire [7:0] data_in,
  output wire [7:0] resp_out,
  output wire       misbehaviour_led
);

  reg [3:0] cmd_reg;
  reg [7:0] data_reg;
  reg       granted_reg;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cmd_reg     <= 4'h0;
      data_reg    <= 8'h00;
      granted_reg <= 1'b0;
    end else begin
      cmd_reg     <= cmd_in;
      data_reg    <= data_in;
      granted_reg <= granted;
    end
  end

  wire [7:0] resp_raw;
  wire       axiom_mstrobe;

  axiom_blackbox u_axiom (
    .clk                 (clk),
    .rst                 (axiom_rst),
    .cmd                 (granted_reg ? cmd_reg : 4'h0),
    .data                (data_reg),
    .resp                (resp_raw),
    .misbehaviour_strobe (axiom_mstrobe)
  );

  assign misbehaviour_led = axiom_mstrobe;

  wire       resp_valid = (resp_raw <= 8'h3F);
  reg  [7:0] resp_ff;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n)             resp_ff <= 8'h00;
    else if (resp_valid)    resp_ff <= resp_raw;
    else                    resp_ff <= 8'h00;
  end

  assign resp_out = resp_ff;

endmodule

`default_nettype wire
