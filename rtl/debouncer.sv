/**
 * debouncer.sv - one button -> one clean 1-cycle pulse.
 *
 * Two stages of synchronizer (the button is async to clk), then a
 * stability counter that has to count up to DEBOUNCE_CYCLES while the
 * synchronized button stays high. When the counter hits the threshold
 * the module emits a single-cycle 'pulse' and latches a 'fired' flag
 * so that holding the button longer does NOT produce more pulses.
 *
 * Releasing the button (synchronized input goes back to 0) clears the
 * counter and the fired flag, arming the next press.
 *
 * Five of these are instantiated via `generate` in the top - one per
 * push-button (BTNC / BTNU / BTND / BTNL / BTNR).
 */

`timescale 1ns / 1ps

import uart_pkg::*;

module debouncer #(
    parameter int DEBOUNCE_CYCLES = uart_pkg::DEBOUNCE_CYCLES,
    parameter int CTR_WIDTH       = uart_pkg::DEBOUNCE_WIDTH
) (
    input  logic clk,
    input  logic rst_n,
    input  logic btn,         // raw button input from pin (async)
    output logic pulse        // 1-cycle pulse on debounced rising edge
);

    // -----------------------------------------------------------------
    // Two-FF synchronizer (covers metastability on the async pad)
    // -----------------------------------------------------------------
    logic sync_0, sync_1;
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            sync_0 <= 1'b0;
            sync_1 <= 1'b0;
        end else begin
            sync_0 <= btn;
            sync_1 <= sync_0;
        end
    end

    wire btn_safe = sync_1;

    // -----------------------------------------------------------------
    // Stability counter + fired latch
    // -----------------------------------------------------------------
    logic [CTR_WIDTH-1:0] cnt;
    logic                 fired;

    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            cnt   <= '0;
            fired <= 1'b0;
            pulse <= 1'b0;
        end else begin
            pulse <= 1'b0;       // default: pulse is low

            if (~btn_safe) begin
                // button released - re-arm
                cnt   <= '0;
                fired <= 1'b0;
            end
            else if (~fired) begin
                // button held, debounce in progress
                if (cnt == DEBOUNCE_CYCLES - 1) begin
                    pulse <= 1'b1;    // emit single-cycle pulse
                    fired <= 1'b1;    // and lock until release
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end
            // else: button still held after pulse, do nothing
        end
    end

endmodule
