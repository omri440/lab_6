/**
 * pwm_gen.sv - parameterized PWM generator.
 *
 * A free-running counter cycles from 0 to SLOTS-1. The output is high
 * whenever the counter value is below duty_cycle. The result is a square
 * wave with duty = duty_cycle / SLOTS.
 *
 *   duty_cycle = 0           -> output never high (LED fully off)
 *   duty_cycle = SLOTS-1     -> output high almost all the time
 *   duty_cycle = SLOTS       -> output always high (handled because the
 *                                comparison is "<", not "<=")
 *
 * SLOTS defaults to 1024 (10-bit duty) per the Lab 6 spec, but can be
 * parameter-overridden to 512 / 2048 / 4096 / 8192 etc. The PWM_FREQ at
 * 100 MHz / 1024 slots = 97.66 kHz, well above the eye's flicker fusion
 * threshold (so the LED looks continuously dim, never blinking).
 */

`timescale 1ns / 1ps

module pwm_gen #(
    parameter int SLOTS = uart_pkg::PWM_SLOTS,
    parameter int WIDTH = uart_pkg::PWM_WIDTH
) (
    input  logic              clk,
    input  logic              rst_n,
    input  logic [WIDTH-1:0]  duty_cycle,    // 0 = always off, SLOTS-1 ≈ always on
    output logic              pwm_out
);

    logic [WIDTH-1:0] counter;

    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            counter <= '0;
        end else if (counter == (SLOTS - 1)) begin
            counter <= '0;
        end else begin
            counter <= counter + 1'b1;
        end
    end

    assign pwm_out = (counter < duty_cycle) ? 1'b1 : 1'b0;

endmodule
