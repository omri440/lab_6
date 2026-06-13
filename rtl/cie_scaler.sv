/**
 * cie_scaler.sv - per-channel brightness scaler.
 *
 * Each color on the Nexys A7 RGB LED has a different physical intensity:
 * blue is dim, red is medium, green is very bright. Without this scaler
 * "white" = (255, 255, 255) would look green-tinted.
 *
 * Gains (numerator over 256):
 *   Red   = 98 / 256  (~ 38 %)
 *   Green = 50 / 256  (~ 20 %)
 *   Blue  = 256 / 256 (= 100 %)
 *
 * Implementation: shift-and-add (no multiplier inferred), divide by 256
 * by taking the upper 10 bits of the 18-bit product.
 */

`timescale 1ns / 1ps

module cie_scaler (
    input  logic [1:0] color_sel,    // 00 = R, 01 = G, 10 = B
    input  logic [9:0] color_val,    // 10-bit input from gamma LUT (0..1023)
    output logic [9:0] scaled_val    // 10-bit scaled output (0..1023)
);

    typedef enum logic [1:0] {
        CIE_R = 2'b00,
        CIE_G = 2'b01,
        CIE_B = 2'b10
    } cie_color_t;

    // 18-bit accumulator: 10-bit input × at most 256 = max 18 bits
    logic [17:0] product;

    always_comb begin
        unique case (color_sel)
            // 98  = 64 + 32 + 2  = 2^6 + 2^5 + 2^1
            CIE_R:   product = (color_val << 6) + (color_val << 5) + (color_val << 1);
            // 50  = 32 + 16 + 2  = 2^5 + 2^4 + 2^1
            CIE_G:   product = (color_val << 5) + (color_val << 4) + (color_val << 1);
            // 256 = 2^8
            CIE_B:   product = (color_val << 8);
            default: product = 18'd0;
        endcase
    end

    // Truncate the lower 8 bits = divide by 256
    assign scaled_val = product[17:8];

endmodule
