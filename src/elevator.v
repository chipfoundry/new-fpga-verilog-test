/*
 * Copyright (c) 2025 Pat Deegan
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_example (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

// All output pins must be assigned. If not used, assign to 0.
  assign uio_out = 0; // Drives bidirectional outputs to 0 since they are unused
  assign uio_oe  = 0; // Disables bidirectional output drivers


  wire [3:0] floor; // Declares a 4-bit wire to carry the current floor state value
  wire [3:0] requested_floor; // Declares a 4-bit wire to carry the decoded target floor number
    
 
  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in[7:0], 1'b0}; // Reduces unused inputs into an anonymous wire to quiet linter alerts
    
    bit_position_to_value b_pos(
        .bit_in(ui_in), // Hooks raw button input pins to encoder input
        .bit_out(requested_floor) // Connects the encoded floor output to internal request wire
    );

  elevator_state_machine em (
    .clk(clk), // Routes system clock down to the state machine
    .rst_n(rst_n), // Routes global reset signal down to the state machine
    .requested_floor(requested_floor), // Feeds target destination floor into FSM
    //.requested_floor(4'd3),
    .current_floor(floor), // Extracts active floor location calculated by FSM
    .idle_display (uo_out [7]) // Connects FSM status indicator directly to dedicated output pin 7
  );
  
  segment7 s7 (
    .floor(floor), // Feeds the active floor tracking value into the 7-segment converter
    .segment(uo_out[6:0]) // Maps the generated segment mask directly to lower output pins
  );
  
endmodule


module elevator_state_machine (
  input clk, // Clock signal
  input rst_n, // Reset signal inverted
  input wire [3:0] requested_floor,
  output reg [3:0] current_floor,
  output reg idle_display 
);

  // Define the states - Expanded to 3 bits to comfortably allow a 5th state
  parameter IDLE_STATE   = 3'b000;
  parameter DUMMY_STATE  = 3'b001;
  parameter MOVING_UP    = 3'b010;
  parameter MOVING_DOWN  = 3'b011;
  parameter DOOR_OPEN    = 3'b100; // New 5th state added for door operations
  
  parameter DELAY_COUNT     = 32'd10;  // make longer for real hardware
  parameter DOOR_HOLD_COUNT = 32'd100; // Configurable duration to keep the door open before timeout

  // State register variables expanded to 3 bits wide
  reg [2:0] current_state, next_state;
  reg [31:0] delay;

  // Combinational logic for next state and output
  always @(*) begin    
    case (current_state) // Evaluates behavior paths depending on active FSM register value
      IDLE_STATE, DUMMY_STATE: begin // Houses logic branches for stationary or dummy states
        idle_display = 1; // Lights idle indicator high when elevator is at rest
        if (current_floor < requested_floor) // Directs FSM to ascend if target is higher
          next_state = MOVING_UP;
        else if (current_floor > requested_floor) // Directs FSM to descend if target is lower
          next_state = MOVING_DOWN;
        else // Maintains current state if already resting on destination floor
          next_state = IDLE_STATE;
      end
      MOVING_UP, MOVING_DOWN: begin // Houses logic branches for cabin movement states
        idle_display  = 0; // Clears idle indicator while elevator is traversing between floors
       if (current_floor < requested_floor) // Holds upward motion path if target sits above car
            next_state = MOVING_UP;
       else if (current_floor > requested_floor) // Holds downward motion path if target sits below car
            next_state = MOVING_DOWN;
       else // Drops safely into DOOR_OPEN instead of IDLE when target floor matches current position
          next_state = DOOR_OPEN;
      end
      DOOR_OPEN: begin
        idle_display = 1; // Specification: idle_display remains 1 during DOOR_OPEN
        
        // Evaluates delay counter to see if door hold time has expired
        if (delay == DOOR_HOLD_COUNT)
          next_state = IDLE_STATE; // Exit to IDLE after timeout
        else
          next_state = DOOR_OPEN;  // Maintain DOOR_OPEN state until timeout occurs
      end
      default:
        next_state = IDLE_STATE; // Error state, go back to IDLE
    endcase
  end
  
  // Sequential logic 
  always @(posedge clk or posedge rst_n) begin // Evaluates registers on every clock tick or asynchronous reset edge
    if ( rst_n ) begin // Checks active state of reset line (contains intentional design bug)
      current_state <= IDLE_STATE; // Reinitializes state machine location
      current_floor <= 0; // Forces baseline floor back to level zero
      delay <= 0; // Clears standard delay counter back to zero
    end else begin
      current_state <= next_state; //Update the current state
        
      // Independent timing paths depending on current state context
      if (current_state == DOOR_OPEN) begin
        if (delay == DOOR_HOLD_COUNT)
          delay <= 0; // Reset counter back to zero upon completing door timer sequence
        else
          delay <= delay + 1; // Increment door timing delay counter
      end else begin
        // Standard floor transition tracking logic
        if (delay == DELAY_COUNT) begin // Checks if timer matches floor travel speed parameter limit
          delay <= 0; //Reset delay
          if (current_state == MOVING_UP)  // Increases room index if actively travelling upward
            current_floor <= current_floor + 1;
          else if (current_state == MOVING_DOWN)  // Decreases room index if actively travelling downward
            current_floor <= current_floor - 1;
        end else  
           delay <= delay + 1;  //increment delay counter
      end
    end
  end
endmodule


// 7-segment display

module segment7(
  input wire [3:0] floor, // 4 bit input to display digits < 10
  output reg [6:0] segment // 7 bit output for 7-segment display
);
  
    always @(*) begin // Combinational block to translate active integer value into a visual mask
    case (floor) // Matches floor number to output accurate segment configuration
      0: segment = 7'b0111111; // Renders numerical digit representation for 0
      1: segment = 7'b0000110; // Renders numerical digit representation for 1
      2: segment = 7'b1011011; // Renders numerical digit representation for 2
      3: segment = 7'b1001111; // Renders numerical digit representation for 3
      4: segment = 7'b1100110; // Renders numerical digit representation for 4
      5: segment = 7'b1101101; // Renders numerical digit representation for 5
      6: segment = 7'b1111101; // Renders numerical digit representation for 6
      7: segment = 7'b0000111; // Renders numerical digit representation for 7
      8: segment = 7'b1111111; // Renders numerical digit representation for 8
      9: segment = 7'b1101111; // Renders numerical digit representation for 9
      default: segment = 7'b0000000; // Drops display completely dark for any invalid out of range integers
    endcase
  end
  
endmodule

module bit_position_to_value (
    input wire [7:0] bit_in,
    output reg [3:0] bit_out
);

    always @(*) begin // Combinational conversion block to parse active panel interactions
        case(bit_in) // Evaluates button matrix configurations
            8'b00000000: bit_out = 0; // Returns baseline floor 0 when no user button is pressed
            8'b00000001: bit_out = 1; // Converts first channel high bit to floor value 1
            8'b00000010: bit_out = 2; // Converts second channel high bit to floor value 2
            8'b00000100: bit_out = 3; // Converts third channel high bit to floor value 3
            8'b00001000: bit_out = 4; // Converts fourth channel high bit to floor value 4
            8'b00010000: bit_out = 5; // Converts fifth channel high bit to floor value 5
            8'b00100000: bit_out = 6; // Converts sixth channel high bit to floor value 6
            8'b01000000: bit_out = 7; // Converts seventh channel high bit to floor value 7
            8'b10000000: bit_out = 8; // Converts eighth channel high bit to floor value 8
         default:
            bit_out = 0; // Fallback assignment safely defaulting to floor zero if anomalies happen
         endcase             
    end
endmodule