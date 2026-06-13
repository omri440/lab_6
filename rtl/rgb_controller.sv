/**
 * rgb_controller.sv - three color_path instances stamped out with generate.
 *
 * Takes the three 8-bit sRGB inputs and produces three PWM outputs
 * (one per color). Index assignment inside the generate loop:
 *
 *   path[0] = Red    (color_sel = 00, input = r_in,  output = pwm_r)
 *   path[1] = Green  (color_sel = 01, input = g_in,  output = pwm_g)
 *   path[2] = Blue   (color_sel = 10, input = b_in,  output = pwm_b)
 *
 * The arrays + generate idiom is what the Lab 6 spec asks for
 * ("Generic code + Generated instantiation").
 */

`timescale 1ns / 1ps

module rgb_controller (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [7:0] r_in,
    input  logic [7:0] g_in,
    input  logic [7:0] b_in,
    output logic       pwm_r,
    output logic       pwm_g,
    output logic       pwm_b
);

    logic [7:0] color_in [0:2];
    logic       pwm_out  [0:2];

    assign color_in[0] = r_in;
    assign color_in[1] = g_in;
    assign color_in[2] = b_in;

    assign pwm_r = pwm_out[0];
    assign pwm_g = pwm_out[1];
    assign pwm_b = pwm_out[2];

    generate
        for (genvar i = 0; i < 3; i++) begin : rgb_path
            color_path u_path (
                .clk        (clk),
                .rst_n      (rst_n),
                .color_sel  (2'(i)),         // cast index to 2-bit color_sel
                .color_in   (color_in[i]),
                .pwm_out    (pwm_out[i])
            );
        end
    endgenerate

endmodule
