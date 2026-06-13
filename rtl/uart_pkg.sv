/**
 * uart_pkg.sv - Lab 6 centralized parameter package.
 *
 * All ASCII constants, message format limits, UART timing and display
 * parameters live in one place. Modules import via:
 *
 *     import uart_pkg::*;
 *
 * The package only exports localparams - no signals/logic.
 */

`timescale 1ns / 1ps

package uart_pkg;

    // -----------------------------------------------------------------
    // System / UART timing
    // -----------------------------------------------------------------
    localparam int CLK_FREQ_HZ   = 100_000_000;
    localparam int BAUD_RATE     = 57_600;
    localparam int BAUD_DIVISOR  = CLK_FREQ_HZ / BAUD_RATE;   // 1736
    localparam int HALF_BAUD     = BAUD_DIVISOR / 2;          // 868

    // -----------------------------------------------------------------
    // RX message buffer
    // -----------------------------------------------------------------
    localparam int  D_SIZE       = 8;     // bits per byte
    localparam int  MSG_LEN      = 16;    // max sliding-buffer depth
    localparam int  MSG_LEN_LONG = 16;    // {Xddd,Yddd,Zddd}
    localparam int  MSG_LEN_SHORT= 6;     // {Xddd}

    // -----------------------------------------------------------------
    // ASCII characters used by the protocol
    // -----------------------------------------------------------------
    localparam logic [7:0] CHAR_LBRACE = 8'h7B;   // '{'
    localparam logic [7:0] CHAR_RBRACE = 8'h7D;   // '}'
    localparam logic [7:0] CHAR_COMMA  = 8'h2C;   // ','
    localparam logic [7:0] CHAR_SPACE  = 8'h20;   // ' '
    localparam logic [7:0] CHAR_CR     = 8'h0D;
    localparam logic [7:0] CHAR_LF     = 8'h0A;

    localparam logic [7:0] CHAR_R = 8'h52;
    localparam logic [7:0] CHAR_G = 8'h47;
    localparam logic [7:0] CHAR_B = 8'h42;
    localparam logic [7:0] CHAR_C = 8'h43;
    localparam logic [7:0] CHAR_V = 8'h56;
    localparam logic [7:0] CHAR_L = 8'h4C;

    localparam logic [7:0] ASCII_0 = 8'h30;
    localparam logic [7:0] ASCII_9 = 8'h39;
    localparam logic [7:0] ASCII_A = 8'h41;
    localparam logic [7:0] ASCII_Z = 8'h5A;

    // -----------------------------------------------------------------
    // Button debouncing
    // -----------------------------------------------------------------
    // 20 ms at 100 MHz = 2_000_000 cycles
    localparam int  DEBOUNCE_CYCLES = 2_000_000;
    localparam int  DEBOUNCE_WIDTH  = 21;       // $clog2(DEBOUNCE_CYCLES)

    // 1 s hold (for Lab 5 button_latch carryover)
    localparam int  LATCH_HOLD_CYCLES = 100_000_000;

    // -----------------------------------------------------------------
    // 7-segment display
    // -----------------------------------------------------------------
    localparam int  NUM_DIGITS    = 8;
    localparam int  DIGIT_PERIOD  = 25_000;    // 500 Hz refresh per digit
    localparam int  AN_SEL_WIDTH  = 3;

    // -----------------------------------------------------------------
    // PWM
    // -----------------------------------------------------------------
    localparam int  PWM_SLOTS = 1024;
    localparam int  PWM_WIDTH = 10;            // $clog2(PWM_SLOTS)

    // -----------------------------------------------------------------
    // Lab 6 channel selection
    // -----------------------------------------------------------------
    typedef enum logic [1:0] {
        CH_LED = 2'd0,   // T3 - LED selector (16 or 17)
        CH_R   = 2'd1,   // T2 - red
        CH_G   = 2'd2,   // T1 - green
        CH_B   = 2'd3    // T0 - blue
    } channel_t;

    // -----------------------------------------------------------------
    // CIE per-channel gains (numerator only; denominator is always 256)
    // Used by cie_scaler. Result = (color_val * gain) >> 8.
    //   Red   -> 98/256  (~ 38 %)
    //   Green -> 50/256  (~ 20 %)
    //   Blue  -> 256/256 (= 100 %)
    // -----------------------------------------------------------------
    localparam int  CIE_GAIN_R = 98;
    localparam int  CIE_GAIN_G = 50;
    localparam int  CIE_GAIN_B = 256;

endpackage : uart_pkg
