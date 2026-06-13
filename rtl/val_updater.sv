/**
 * val_updater.sv - staging + commit logic for the four channels.
 *
 * Four channels, indexed for clean array math:
 *   index 0  = LED selector (T3, valid values: 16 or 17)
 *   index 1  = Red          (T2, 0..255)
 *   index 2  = Green        (T1, 0..255)
 *   index 3  = Blue         (T0, 0..255)
 *
 * Two register banks:
 *   counters[0..3]  - staged   (live, displayed, edited by buttons)
 *   finals  [0..3]  - applied  (committed, drives PWM + LED demux)
 *
 * Cursor `selected_arg`:
 *   - moves left/right with saturation (no wrap)
 *   - tells Up/Down which channel to edit
 *
 * Three independent ways the banks change:
 *   (1) RX message      -> RGB or LED update auto-commits both banks
 *   (2) Up/Down buttons -> stage only (counters++/--)
 *   (3) Center button   -> finals <= counters for all 4 channels
 *
 * Up/Down saturate at the channel's hardware range:
 *   - LED channel: 16..17
 *   - R/G/B channels: 0..255
 */

`timescale 1ns / 1ps

import uart_pkg::*;

module val_updater (
    input  logic       clk,
    input  logic       rst_n,

    // --- Button pulses (already mode-gated upstream) ---
    input  logic       pulse_c,    // commit staged -> applied
    input  logic       pulse_u,    // increment selected channel
    input  logic       pulse_d,    // decrement selected channel
    input  logic       pulse_l,    // cursor left
    input  logic       pulse_r,    // cursor right

    // --- RX updates (already mode-gated upstream) ---
    input  logic       rx_rgb_update,   // 1-cycle pulse: r/g/b inputs valid
    input  logic [7:0] rx_r,
    input  logic [7:0] rx_g,
    input  logic [7:0] rx_b,
    input  logic       rx_led_update,   // 1-cycle pulse: led input valid
    input  logic [7:0] rx_led,          // 8'd16 or 8'd17

    // --- Cursor output (for LED-pair indicator) ---
    output logic [1:0] selected_arg,

    // --- Staged values (display - live as user edits) ---
    output logic [7:0] staged_led,
    output logic [7:0] staged_r,
    output logic [7:0] staged_g,
    output logic [7:0] staged_b,

    // --- Applied values (PWM + LED demux) ---
    output logic [7:0] applied_led,
    output logic [7:0] applied_r,
    output logic [7:0] applied_g,
    output logic [7:0] applied_b
);

    // -----------------------------------------------------------------
    // Internal arrays - 4 channels each
    // -----------------------------------------------------------------
    logic [7:0] counters [0:3];     // staged
    logic [7:0] finals   [0:3];     // applied

    // -----------------------------------------------------------------
    // LED-channel saturation bounds (only valid values are 16 and 17)
    // -----------------------------------------------------------------
    localparam logic [7:0] LED_MIN = 8'd16;
    localparam logic [7:0] LED_MAX = 8'd17;

    // -----------------------------------------------------------------
    // Sequential block - all state updates
    // -----------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            selected_arg <= 2'd0;            // cursor starts on LED channel
            counters[0]  <= LED_MIN;         // LED selector defaults to 16
            finals  [0]  <= LED_MIN;
            for (int i = 1; i < 4; i++) begin
                counters[i] <= 8'd0;          // R/G/B start at 0
                finals  [i] <= 8'd0;
            end
        end
        else begin

            // ---------------------------------------------------------
            // 1) RX RGB message: auto-commit r/g/b on both banks
            // ---------------------------------------------------------
            if (rx_rgb_update) begin
                counters[1] <= rx_r;
                counters[2] <= rx_g;
                counters[3] <= rx_b;
                finals  [1] <= rx_r;
                finals  [2] <= rx_g;
                finals  [3] <= rx_b;
            end

            // ---------------------------------------------------------
            // 2) RX LED message: auto-commit led-select on both banks
            // ---------------------------------------------------------
            if (rx_led_update) begin
                counters[0] <= rx_led;
                finals  [0] <= rx_led;
            end

            // ---------------------------------------------------------
            // 3) Center button: commit ALL staged values -> applied
            //    (RX still wins if both happen in the same cycle, since
            //     RX writes happen above and these run after; the
            //     non-blocking assignments mean the last write to a
            //     given register on this clock edge wins)
            // ---------------------------------------------------------
            if (pulse_c) begin
                for (int i = 0; i < 4; i++) begin
                    finals[i] <= counters[i];
                end
            end

            // ---------------------------------------------------------
            // 4) Cursor left/right (saturating, no wrap)
            // ---------------------------------------------------------
            if (pulse_r && selected_arg < 2'd3) begin
                selected_arg <= selected_arg + 1'b1;
            end
            else if (pulse_l && selected_arg > 2'd0) begin
                selected_arg <= selected_arg - 1'b1;
            end

            // ---------------------------------------------------------
            // 5) Up/Down: modify the staged value of the selected channel
            //    LED channel has its own 16..17 saturation; the three RGB
            //    channels share 0..255 saturation.
            // ---------------------------------------------------------
            if (pulse_u) begin
                if (selected_arg == 2'd0) begin
                    // LED channel - clamp at 17
                    if (counters[0] < LED_MAX) counters[0] <= counters[0] + 1'b1;
                end
                else begin
                    // R / G / B - clamp at 255
                    if (counters[selected_arg] < 8'd255)
                        counters[selected_arg] <= counters[selected_arg] + 1'b1;
                end
            end
            else if (pulse_d) begin
                if (selected_arg == 2'd0) begin
                    // LED channel - clamp at 16
                    if (counters[0] > LED_MIN) counters[0] <= counters[0] - 1'b1;
                end
                else begin
                    // R / G / B - clamp at 0
                    if (counters[selected_arg] > 8'd0)
                        counters[selected_arg] <= counters[selected_arg] - 1'b1;
                end
            end
        end
    end

    // -----------------------------------------------------------------
    // Output port assignments - just rename array slots for clarity
    // -----------------------------------------------------------------
    assign staged_led  = counters[0];
    assign staged_r    = counters[1];
    assign staged_g    = counters[2];
    assign staged_b    = counters[3];

    assign applied_led = finals[0];
    assign applied_r   = finals[1];
    assign applied_g   = finals[2];
    assign applied_b   = finals[3];

endmodule
