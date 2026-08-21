// =============================================================================
// Silicon Dreams · Module 3 · top.v
// =============================================================================
`default_nettype none

module tt_um_silicon_dreams (
  input  wire [7:0] ui_in,
  output wire [7:0] uo_out,
  input  wire [7:0] uio_in,
  output wire [7:0] uio_out,
  output wire [7:0] uio_oe,
  input  wire       ena,
  input  wire       clk,
  input  wire       rst_n
);

  // ---------------------------------------------------------------------------
  // Reset-domain partitioning
  // ---------------------------------------------------------------------------
  wire elevator_rst_n;
  wire arbiter_rst_n;
  wire axiom_rst_n_sync;
  wire axiom_rst;

  reset_synchroniser #(.HOLD_CYCLES(4)) u_rst_elev (
    .clk        (clk),
    .rst_n      (rst_n),
    .rst_n_sync (elevator_rst_n)
  );
  
  reset_synchroniser #(.HOLD_CYCLES(6)) u_rst_arb (
    .clk        (clk),
    .rst_n      (rst_n),
    .rst_n_sync (arbiter_rst_n)
  );
  
  reset_synchroniser #(.HOLD_CYCLES(4)) u_rst_axm (
    .clk        (clk),
    .rst_n      (rst_n),
    .rst_n_sync (axiom_rst_n_sync)
  );
  
  assign axiom_rst = ~axiom_rst_n_sync;

  // ---------------------------------------------------------------------------
  // Input decoding (matching info.yaml pinout)
  // ---------------------------------------------------------------------------
  wire       request_strobe       = ui_in[0];
  wire [3:0] requested_floor      = ui_in[4:1];
  wire       priority_override    = ui_in[5];
  wire       axiom_enable         = ui_in[6];
  wire       debug_probe_select   = ui_in[7];  // global_test_mode

  // Bidirectional inputs
  wire       fault_inject_enable  = uio_in[0];

  // ---------------------------------------------------------------------------
  // Elevator
  // ---------------------------------------------------------------------------
  wire [3:0] current_floor;
  wire [2:0] elevator_state;
  wire       door_open;
  wire       elevator_error_led;

  wire [3:0] req_payload;
  wire       req_valid;
  wire       req_ready;

  // ---------------------------------------------------------------------------
  // Clock Gate - ONLY for AXIOM
  // ---------------------------------------------------------------------------
  wire axiom_clk_gated;
  wire clock_gate_active;  // 1 = gated, 0 = active
  
  clock_gate u_axiom_gate (
    .clk    (clk),
    .enable (axiom_enable),
    .gclk   (axiom_clk_gated),
    .active (clock_gate_active)
  );

  // ---------------------------------------------------------------------------
  // Elevator (uses ungated clock - ALWAYS RUNNING)
  // ---------------------------------------------------------------------------
  elevator_req_port u_req_port (
    .clk         (clk),
    .rst_n       (elevator_rst_n),
    .strobe      (request_strobe),
    .floor       (requested_floor),
    .req_payload (req_payload),
    .req_valid   (req_valid),
    .req_ready   (req_ready)
  );

  elevator u_elevator (
    .clk             (clk),
    .rst_n           (elevator_rst_n),
    .request_strobe  (request_strobe),
    .requested_floor (requested_floor),
    .fault_inject_en (fault_inject_enable),
    .current_floor   (current_floor),
    .state           (elevator_state),
    .door_open       (door_open),
    .error_led       (elevator_error_led)
  );

  // ---------------------------------------------------------------------------
  // Arbiter (uses ungated clock - needs to always respond)
  // ---------------------------------------------------------------------------
  wire grant_elev;
  wire grant_axiom;
  wire arbiter_queue_nonempty;

  arbiter u_arbiter (
    .clk             (clk),
    .rst_n           (arbiter_rst_n),
    .priority_req    (priority_override),
    .elev_req_valid  (req_valid),
    .elev_req_ready  (req_ready),
    .elev_req_payload(req_payload),
    .grant_elev      (grant_elev),
    .grant_axiom     (grant_axiom),
    .queue_nonempty  (arbiter_queue_nonempty)
  );

  // ---------------------------------------------------------------------------
  // AXIOM shim (uses GATED clock)
  // ---------------------------------------------------------------------------
  wire [7:0] axiom_resp_out;
  wire       axiom_mstrobe_led;

  axiom_shim u_axiom_shim (
    .clk              (axiom_clk_gated),
    .rst_n            (axiom_rst_n_sync),
    .axiom_rst        (axiom_rst),
    .granted          (grant_axiom),
    .cmd_in           (req_payload[3:0]),
    .data_in          (8'h00),
    .resp_out         (axiom_resp_out),
    .misbehaviour_led (axiom_mstrobe_led)
  );

  // ---------------------------------------------------------------------------
  // Output pad assignments (matching info.yaml pinout)
  // ---------------------------------------------------------------------------
  // uo_out[7:0] mapping:
  // [7] = door_open
  // [6:4] = elevator_state
  // [3:0] = current_floor
  assign uo_out = { 
    door_open,           // uo[7]
    elevator_state[2],   // uo[6]
    elevator_state[1],   // uo[5]
    elevator_state[0],   // uo[4]
    current_floor[3],    // uo[3]
    current_floor[2],    // uo[2]
    current_floor[1],    // uo[1]
    current_floor[0]     // uo[0]
  };

  // uio_out[7:0] mapping:
  // [7] = error_led (elevator_error_led)
  // [6] = clock_gate_active
  // [5] = axiom_misbehaviour_led
  // [4] = arbiter_grant_axiom
  // [3] = arbiter_grant_elevator
  // [2] = reserved
  // [1] = reserved
  // [0] = reserved (input only)
  assign uio_out = { 
    elevator_error_led,  // uio[7] - error_led
    clock_gate_active,   // uio[6] - clock_gate_active
    axiom_mstrobe_led,   // uio[5] - axiom_misbehaviour_led
    grant_axiom,         // uio[4] - arbiter_grant_axiom
    grant_elev,          // uio[3] - arbiter_grant_elevator
    1'b0,                // uio[2] - reserved
    1'b0,                // uio[1] - reserved
    1'b0                 // uio[0] - reserved (input only)
  };

  // uio_oe[7:0] mapping:
  // All outputs except uio[0] which is input only
  assign uio_oe = 8'b1111_1110;  // uio[0] is input (0), all others are output (1)

  /* verilator lint_off UNUSED */
  wire _unused = &{1'b0, uio_in[7:1], ena, axiom_resp_out};
  /* verilator lint_on UNUSED */

endmodule

`default_nettype wire
