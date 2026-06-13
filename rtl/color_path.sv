/**
 * color_path.sv - one color channel: gamma LUT -> CIE scaler -> PWM.
 *
 * Each instance owns one R/G/B path. The gamma LUT (from black_magic_box.sv)
 * converts an 8-bit sRGB value into the perceptually-linear 10-bit duty
 * cycle. The CIE scaler reduces the per-channel intensity so equal R/G/B
 * inputs look balanced on the physical RGB LED. The PWM generator produces
 * the final 1-bit signal that drives the LED pad.
 *
 * The LUT lookup is registered (single FF) so the combinational shift-and-add
 * inside cie_scaler has a full clock period to settle before pwm_gen
 * samples its duty input.
 */

`timescale 1ns / 1ps

module color_path (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [1:0] color_sel,    // 00 = R, 01 = G, 10 = B
    input  logic [7:0] color_in,     // 8-bit sRGB value
    output logic       pwm_out       // 1-bit PWM signal to the LED pad
);

    // -----------------------------------------------------------------
    // Gamma LUT - pull in the 256-entry table as a const array.
    // -----------------------------------------------------------------
    `include "black_magic_box.sv"

    // -----------------------------------------------------------------
    // Registered LUT lookup (timing-friendly)
    // -----------------------------------------------------------------
    logic [9:0] lut_val;
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) lut_val <= 10'd0;
        else        lut_val <= gamma_table[color_in];
    end

    // -----------------------------------------------------------------
    // CIE per-channel brightness scaling
    // -----------------------------------------------------------------
    logic [9:0] scaled_val;
    cie_scaler u_cie (
        .color_sel  (color_sel),
        .color_val  (lut_val),
        .scaled_val (scaled_val)
    );

    // -----------------------------------------------------------------
    // PWM
    // -----------------------------------------------------------------
    pwm_gen u_pwm (
        .clk        (clk),
        .rst_n      (rst_n),
        .duty_cycle (scaled_val),
        .pwm_out    (pwm_out)
    );

endmodule
