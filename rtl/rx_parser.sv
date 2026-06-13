/**
 * rx_parser.sv - validate and decode an RX message (Lab 6)
 *
 * Three supported message types:
 *
 *   1) {R###,C###,V###}  - Lab 5 carry-over (16 bytes). Validated for
 *                          backwards compatibility but does NOT update any
 *                          Lab 6 output value (only pulses msg_valid).
 *
 *   2) {R###,G###,B###}  - Lab 6 RGB pixel (16 bytes). On success drives
 *                          rx_r / rx_g / rx_b and pulses rx_rgb_update.
 *
 *   3) {Lxxx}            - Lab 6 LED selector (6 bytes). On success drives
 *                          rx_led and pulses rx_led_update. The value must
 *                          decode to 16 or 17.
 *
 * The type is identified by the header letters in the buffer:
 *   16-byte: {msg[14], msg[9], msg[4]}  =  {R,C,V}  or  {R,G,B}
 *   6-byte:        msg[4]               =  L
 *
 * FSM:  IDLE -> VALIDATE -> DONE_OK | DONE_ERR -> IDLE.
 * saw_short is latched on the IDLE -> VALIDATE transition so the
 * validation rules and output logic know which message triggered us.
 *
 * If any rule fails the outputs hold their previous values and msg_error
 * pulses for one cycle.
 */

`timescale 1ns / 1ps

import uart_pkg::*;

module rx_parser (
    input  logic       clk,
    input  logic       rst_n,

    input  logic [7:0] msg [15:0],     // sliding buffer from rx_mac
    input  logic       is_msg_long,    // 1-cycle pulse: 16-byte frame
    input  logic       is_msg_short,   // 1-cycle pulse: 6-byte frame

    // Lab 6 outputs
    output logic [7:0] rx_r,           // latched on valid {R,G,B}
    output logic [7:0] rx_g,
    output logic [7:0] rx_b,
    output logic [7:0] rx_led,         // latched on valid {Lxxx}
    output logic       rx_rgb_update,  // 1-cycle pulse on accepted RGB
    output logic       rx_led_update,  // 1-cycle pulse on accepted LED

    // Generic status
    output logic       msg_valid,      // 1-cycle pulse on any accepted message
    output logic       msg_error       // 1-cycle pulse on rejected message
);

    // ---------------------------------------------------------------
    // Header-pattern detection (combinational)
    // ---------------------------------------------------------------
    wire is_rcv = (msg[14] == CHAR_R) && (msg[9]  == CHAR_C) && (msg[4] == CHAR_V);
    wire is_rgb = (msg[14] == CHAR_R) && (msg[9]  == CHAR_G) && (msg[4] == CHAR_B);
    wire is_led = (msg[4]  == CHAR_L);

    // ---------------------------------------------------------------
    // Digit validation
    // ---------------------------------------------------------------
    function automatic logic is_digit(input logic [7:0] c);
        return (c >= ASCII_0) && (c <= ASCII_9);
    endfunction

    // Long message: all 9 digit slots
    wire long_digits_ok = is_digit(msg[13]) && is_digit(msg[12]) && is_digit(msg[11]) &&
                          is_digit(msg[8])  && is_digit(msg[7])  && is_digit(msg[6])  &&
                          is_digit(msg[3])  && is_digit(msg[2])  && is_digit(msg[1]);

    // Long message: comma separators
    wire long_commas_ok = (msg[10] == CHAR_COMMA) && (msg[5] == CHAR_COMMA);

    // Short message: 3 digit slots at msg[3..1]
    wire short_digits_ok = is_digit(msg[3]) && is_digit(msg[2]) && is_digit(msg[1]);

    // ---------------------------------------------------------------
    // Decimal-to-binary conversion
    //   value = 100 * hundreds + 10 * tens + ones
    //   11-bit accumulator gives headroom up to 999 before truncation.
    // ---------------------------------------------------------------
    wire [10:0] sum_field1 = 11'd100 * msg[13][3:0] + 11'd10 * msg[12][3:0] + msg[11][3:0];
    wire [10:0] sum_field2 = 11'd100 * msg[8 ][3:0] + 11'd10 * msg[7 ][3:0] + msg[6 ][3:0];
    wire [10:0] sum_field3 = 11'd100 * msg[3 ][3:0] + 11'd10 * msg[2 ][3:0] + msg[1 ][3:0];
    // Note: a 6-byte LED message stores its value at msg[3..1], so sum_field3
    // doubles as the LED value when is_led is true.

    // ---------------------------------------------------------------
    // Range checks per message type
    // ---------------------------------------------------------------
    wire long_in_range = (sum_field1 <= 11'd255) &&
                         (sum_field2 <= 11'd255) &&
                         (sum_field3 <= 11'd255);

    wire led_in_range  = (sum_field3 == 11'd16) || (sum_field3 == 11'd17);

    // ---------------------------------------------------------------
    // Per-type validity flags
    // ---------------------------------------------------------------
    wire rcv_ok = is_rcv && long_commas_ok && long_digits_ok && long_in_range;
    wire rgb_ok = is_rgb && long_commas_ok && long_digits_ok && long_in_range;
    wire led_ok = is_led && short_digits_ok && led_in_range;

    // ---------------------------------------------------------------
    // FSM
    // ---------------------------------------------------------------
    typedef enum logic [1:0] {
        IDLE     = 2'd0,
        VALIDATE = 2'd1,
        DONE_OK  = 2'd2,
        DONE_ERR = 2'd3
    } state_t;

    state_t state, state_next;
    logic   saw_short;   // remembered trigger type: was it the short pulse?

    // State register + saw_short latch
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            state     <= IDLE;
            saw_short <= 1'b0;
        end else begin
            state <= state_next;

            // Capture which pulse fired, ONLY on the IDLE -> VALIDATE edge
            if (state == IDLE) begin
                if      (is_msg_short) saw_short <= 1'b1;
                else if (is_msg_long)  saw_short <= 1'b0;
            end
        end
    end

    // Next-state combinational logic
    always_comb begin
        state_next = state;
        unique case (state)
            IDLE: begin
                if (is_msg_short || is_msg_long) state_next = VALIDATE;
            end
            VALIDATE: begin
                if (saw_short)
                    state_next = led_ok            ? DONE_OK : DONE_ERR;
                else
                    state_next = (rcv_ok || rgb_ok) ? DONE_OK : DONE_ERR;
            end
            DONE_OK:  state_next = IDLE;
            DONE_ERR: state_next = IDLE;
        endcase
    end

    // ---------------------------------------------------------------
    // Output registers + status pulses
    // ---------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            rx_r          <= 8'h00;
            rx_g          <= 8'h00;
            rx_b          <= 8'h00;
            rx_led        <= 8'd16;        // default LED16 (matches val_updater)
            rx_rgb_update <= 1'b0;
            rx_led_update <= 1'b0;
            msg_valid     <= 1'b0;
            msg_error     <= 1'b0;
        end else begin
            // single-cycle pulse defaults
            rx_rgb_update <= 1'b0;
            rx_led_update <= 1'b0;
            msg_valid     <= 1'b0;
            msg_error     <= 1'b0;

            unique case (state_next)
                DONE_OK: begin
                    msg_valid <= 1'b1;

                    if (saw_short) begin
                        // {Lxxx} - drive LED selector
                        rx_led        <= sum_field3[7:0];
                        rx_led_update <= 1'b1;
                    end
                    else if (is_rgb) begin
                        // {R,G,B} - drive RGB outputs
                        rx_r          <= sum_field1[7:0];
                        rx_g          <= sum_field2[7:0];
                        rx_b          <= sum_field3[7:0];
                        rx_rgb_update <= 1'b1;
                    end
                    // is_rcv case: msg_valid only, no Lab 6 output update.
                end
                DONE_ERR: begin
                    msg_error <= 1'b1;
                end
                default: ;
            endcase
        end
    end

endmodule
