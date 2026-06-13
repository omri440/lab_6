/**
 * trx_uart_controller.sv - Top-Level for Lab 6 (RGB PWM controller).
 *
 * sw[15] selects between two complete personalities:
 *
 *   sw[15] = 0  ->  Lab 4/5 TX mode:
 *                   - BTNC -> button_latch -> tx_fsm transmits a matrix
 *                   - 7-seg shows data byte / speed code / row width / row count
 *                   - RGB LEDs are off
 *
 *   sw[15] = 1  ->  Lab 6 RGB mode:
 *                   - All 5 buttons drive val_updater (cursor + edit + commit)
 *                   - RX accepts {R###,G###,B###} (RGB pixel) and {Lxxx} (LED select)
 *                   - 7-seg shows blue / green / red / LED selector (01 or 10)
 *                   - rgb_controller drives PWM on led16_* or led17_* depending
 *                     on applied_led
 *                   - led[5:4] / [8:7] / [10:9] / [13:12] act as cursor indicators
 *
 * led[0] = TX byte-toggle (Lab 5 carry-over), led[15] = sw[15] (mode indicator).
 */

`timescale 1ns / 1ps

import uart_pkg::*;

module trx_uart_controller (
    input  logic        clk,           // 100 MHz system clock
    input  logic        rst_n,         // CPU_RESETN (active-low)

    input  logic [15:0] sw,            // sw[15]=mode, see header
    input  logic        center_btn,    // BTNC
    input  logic        btnu, btnd,    // BTNU, BTND
    input  logic        btnl, btnr,    // BTNL, BTNR
    input  logic        rx_in,         // UART RX (pin C4)

    output logic        uart_tx,       // UART TX (pin D4)
    output logic [15:0] led,

    output logic [7:0]  an,
    output logic [6:0]  segment,
    output logic        dp,

    // Lab 6 RGB LED outputs
    output logic        led16_r, led16_g, led16_b,
    output logic        led17_r, led17_g, led17_b
);

    // =================================================================
    // Push-button debouncers (5 instances via generate)
    // =================================================================
    logic [4:0] btn_in;
    logic [4:0] btn_pulse;

    assign btn_in = {center_btn, btnu, btnd, btnl, btnr};

    generate
        for (genvar gi = 0; gi < 5; gi++) begin : btn_dbnc
            debouncer u_db (
                .clk   (clk),
                .rst_n (rst_n),
                .btn   (btn_in[gi]),
                .pulse (btn_pulse[gi])
            );
        end
    endgenerate

    wire pulse_c = btn_pulse[4];
    wire pulse_u = btn_pulse[3];
    wire pulse_d = btn_pulse[2];
    wire pulse_l = btn_pulse[1];
    wire pulse_r = btn_pulse[0];

    // =================================================================
    // Mode gating
    // =================================================================
    // Lab 5 TX path: BTNC only seen in mode 0
    wire gated_btnc   = center_btn & ~sw[15];
    // RX line: passes through in mode 1, forced idle (1) in mode 0
    wire gated_rx_in  = sw[15] ? rx_in : 1'b1;

    // Lab 6 RGB path: buttons only seen in mode 1
    wire gated_pc = pulse_c & sw[15];
    wire gated_pu = pulse_u & sw[15];
    wire gated_pd = pulse_d & sw[15];
    wire gated_pl = pulse_l & sw[15];
    wire gated_pr = pulse_r & sw[15];

    // =================================================================
    // Lab 5 TX-side internal signals
    // =================================================================
    logic baud_pulse;
    logic [14:0] latched_config;
    logic        latch_triggered;

    logic        start_transmission;
    logic [7:0]  tx_byte;
    logic [1:0]  speed_mode;
    logic [16:0] num_bytes_to_send;
    logic [8:0]  bytes_per_row_mask;

    logic        data_byte_sent;
    logic        delimiter_sent;
    logic        row_done;
    logic        led_toggle;
    logic        transmission_done;
    logic        transmission_in_progress;

    logic [16:0] transmitted_count;
    logic [7:0]  row_count;
    logic        led_state;

    // =================================================================
    // RX path signals
    // =================================================================
    logic [7:0]  rx_byte;
    logic        rx_byte_ready;
    logic [7:0]  rx_msg [15:0];
    logic        is_msg_short, is_msg_long;
    logic [7:0]  rx_r, rx_g, rx_b, rx_led;
    logic        rx_rgb_update, rx_led_update;
    logic        rx_msg_valid, rx_msg_error;

    // =================================================================
    // val_updater outputs (Lab 6 staging FSM)
    // =================================================================
    logic [1:0] selected_arg;
    logic [7:0] staged_led, staged_r, staged_g, staged_b;
    logic [7:0] applied_led, applied_r, applied_g, applied_b;

    // =================================================================
    // PWM outputs from the RGB controller
    // =================================================================
    logic pwm_r, pwm_g, pwm_b;

    // =================================================================
    // TX config decoding (Lab 4 - unchanged)
    // =================================================================
    assign speed_mode = latched_config[9:8];
    assign tx_byte    = latched_config[7:0];

    assign num_bytes_to_send  = (latched_config[14:13] == 2'b00) ? 17'd1     :
                                (latched_config[14:13] == 2'b01) ? 17'd1024  :
                                (latched_config[14:13] == 2'b10) ? 17'd16384 :
                                                                   17'd65536;

    assign bytes_per_row_mask = (latched_config[14:13] == 2'b00) ? 9'd0   :
                                (latched_config[14:13] == 2'b01) ? 9'd31  :
                                (latched_config[14:13] == 2'b10) ? 9'd127 :
                                                                   9'd255;

    // =================================================================
    // Display field composition
    //
    //                  TX mode (sw[15]=0)      Lab 6 mode (sw[15]=1)
    //   T0 (rightmost) data byte               staged_b
    //   T1             speed code + DP         staged_g
    //   T2             row width               staged_r
    //   T3 (leftmost)  row count               LED selector as 01 / 10
    // =================================================================
    logic [7:0] tx_t1_data, tx_t2_data;
    always_comb begin
        unique case (speed_mode)
            2'b00: tx_t1_data = 8'h00;
            2'b01: tx_t1_data = 8'h05;
            2'b10: tx_t1_data = 8'h10;
            2'b11: tx_t1_data = 8'h20;
        endcase
    end
    always_comb begin
        unique case (latched_config[14:13])
            2'b00: tx_t2_data = 8'h01;
            2'b01: tx_t2_data = 8'h20;
            2'b10: tx_t2_data = 8'h80;
            2'b11: tx_t2_data = 8'h00;
        endcase
    end

    // Lab 6 T3: map applied LED (16 or 17) to display code (01 or 10)
    logic [7:0] lab6_t3_data;
    always_comb begin
        case (staged_led)
            8'd16:   lab6_t3_data = 8'h01;
            8'd17:   lab6_t3_data = 8'h10;
            default: lab6_t3_data = 8'h00;
        endcase
    end

    logic [7:0] t0_data, t1_data, t2_data, t3_data;
    logic [7:0] dp_enable;

    assign t0_data   = sw[15] ? staged_b      : tx_byte;
    assign t1_data   = sw[15] ? staged_g      : tx_t1_data;
    assign t2_data   = sw[15] ? staged_r      : tx_t2_data;
    assign t3_data   = sw[15] ? lab6_t3_data  : row_count;
    // DP only on T1 left digit in TX mode (the speed-code decimal point).
    assign dp_enable = sw[15] ? 8'b0          : 8'b0000_1000;
    // No dashes anywhere in Lab 6 mode.
    logic [7:0] dash_enable;
    assign dash_enable = 8'b0;

    // =================================================================
    // LED outputs
    //   led[0]    = TX byte toggle (Lab 5)
    //   led[15]   = mode indicator (sw[15])
    //   led[5:4]   / [8:7] / [10:9] / [13:12]  = cursor indicator pairs
    //                                            (only lit in Lab 6 mode)
    //   everything else = 0
    // =================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n)          led_state <= 1'b0;
        else if (led_toggle) led_state <= ~led_state;
    end
    assign led[0]  = led_state;
    assign led[15] = sw[15];

    // Cursor pairs - only in Lab 6 mode. selected_arg:
    //   0 = LED (T3, leftmost)  -> pair on bits [13:12]
    //   1 = R   (T2)            -> pair on bits [10:9]
    //   2 = G   (T1)            -> pair on bits [8:7]
    //   3 = B   (T0, rightmost) -> pair on bits [5:4]
    always_comb begin
        led[14:13] = 2'b00;
        led[12]    = 1'b0;
        led[11]    = 1'b0;
        led[10:9]  = 2'b00;
        led[8:7]   = 2'b00;
        led[6]     = 1'b0;
        led[5:4]   = 2'b00;
        led[3:1]   = 3'b000;

        if (sw[15]) begin
            unique case (selected_arg)
                2'd0: led[13:12] = 2'b11;
                2'd1: led[10:9]  = 2'b11;
                2'd2: led[8:7]   = 2'b11;
                2'd3: led[5:4]   = 2'b11;
            endcase
        end
    end

    // =================================================================
    // Lab 5 submodules (TX path)
    // =================================================================
    uart_phy #(
        .DIVISOR(1736)
    ) uart_phy_inst (
        .clk(clk), .rst_n(rst_n),
        .baud_pulse(baud_pulse)
    );

    button_latch #(
        .DEBOUNCE_CYCLES(2_000_000),
        .LATCH_CYCLES(100_000_000)
    ) button_latch_inst (
        .clk(clk), .rst_n(rst_n),
        .button(gated_btnc),
        .sw_config(sw[14:0]),
        .latched_config(latched_config),
        .latch_triggered(latch_triggered)
    );

    tx_fsm #(
        .DELAY_0_CYCLES(0),
        .DELAY_1_CYCLES(5_000_000),
        .DELAY_2_CYCLES(10_000_000),
        .DELAY_3_CYCLES(20_000_000)
    ) tx_fsm_inst (
        .clk(clk), .rst_n(rst_n),
        .baud_pulse(baud_pulse),
        .start(start_transmission),
        .data_byte(tx_byte),
        .speed_config(speed_mode),
        .num_bytes(num_bytes_to_send),
        .bytes_per_row_mask(bytes_per_row_mask),
        .tx_line(uart_tx),
        .tx_data(),
        .data_byte_sent(data_byte_sent),
        .delimiter_sent(delimiter_sent),
        .row_done(row_done),
        .led_toggle(led_toggle),
        .transmission_done(transmission_done),
        .current_state(),
        .fsm_active(transmission_in_progress)
    );

    byte_counter byte_counter_inst (
        .clk(clk), .rst_n(rst_n),
        .start(start_transmission),
        .data_byte_sent(data_byte_sent),
        .num_bytes(num_bytes_to_send),
        .count(transmitted_count),
        .done()
    );

    row_counter row_counter_inst (
        .clk(clk), .rst_n(rst_n),
        .frame_start(start_transmission),
        .row_done(row_done),
        .count(row_count)
    );

    assign start_transmission = latch_triggered;

    // =================================================================
    // RX path: PHY -> MAC -> Parser -> val_updater
    // =================================================================
    rx_phy #(
        .BAUD_DIVISOR(1736)
    ) rx_phy_inst (
        .clk(clk), .rst_n(rst_n),
        .rx_line(gated_rx_in),
        .rx_byte(rx_byte),
        .byte_ready(rx_byte_ready)
    );

    rx_mac rx_mac_inst (
        .clk(clk), .rst_n(rst_n),
        .rx_byte(rx_byte),
        .byte_ready(rx_byte_ready),
        .msg(rx_msg),
        .is_msg_short(is_msg_short),
        .is_msg_long (is_msg_long)
    );

    rx_parser rx_parser_inst (
        .clk(clk), .rst_n(rst_n),
        .msg(rx_msg),
        .is_msg_long (is_msg_long),
        .is_msg_short(is_msg_short),
        .rx_r(rx_r),
        .rx_g(rx_g),
        .rx_b(rx_b),
        .rx_led(rx_led),
        .rx_rgb_update(rx_rgb_update),
        .rx_led_update(rx_led_update),
        .msg_valid(rx_msg_valid),
        .msg_error(rx_msg_error)
    );

    // =================================================================
    // Lab 6 val_updater: cursor, staging, commit
    //
    // Buttons are gated by sw[15] so they only edit in Lab 6 mode.
    // RX updates are NOT gated - in TX mode rx_phy never produces bytes
    // anyway (gated_rx_in is forced to 1) so rx_rgb_update / rx_led_update
    // never pulse.
    // =================================================================
    val_updater val_updater_inst (
        .clk(clk), .rst_n(rst_n),
        .pulse_c(gated_pc),
        .pulse_u(gated_pu),
        .pulse_d(gated_pd),
        .pulse_l(gated_pl),
        .pulse_r(gated_pr),
        .rx_rgb_update(rx_rgb_update),
        .rx_r(rx_r), .rx_g(rx_g), .rx_b(rx_b),
        .rx_led_update(rx_led_update),
        .rx_led(rx_led),
        .selected_arg(selected_arg),
        .staged_led(staged_led),
        .staged_r(staged_r),
        .staged_g(staged_g),
        .staged_b(staged_b),
        .applied_led(applied_led),
        .applied_r(applied_r),
        .applied_g(applied_g),
        .applied_b(applied_b)
    );

    // =================================================================
    // Lab 6 RGB controller: gamma LUT -> CIE scaler -> PWM x3
    // =================================================================
    rgb_controller rgb_ctrl_inst (
        .clk(clk), .rst_n(rst_n),
        .r_in (applied_r),
        .g_in (applied_g),
        .b_in (applied_b),
        .pwm_r(pwm_r),
        .pwm_g(pwm_g),
        .pwm_b(pwm_b)
    );

    // =================================================================
    // LED 16 / 17 demux: only one LED gets the PWM signals
    // =================================================================
    always_comb begin
        led16_r = 1'b0; led16_g = 1'b0; led16_b = 1'b0;
        led17_r = 1'b0; led17_g = 1'b0; led17_b = 1'b0;

        if (sw[15]) begin
            if (applied_led == 8'd16) begin
                led16_r = pwm_r; led16_g = pwm_g; led16_b = pwm_b;
            end else if (applied_led == 8'd17) begin
                led17_r = pwm_r; led17_g = pwm_g; led17_b = pwm_b;
            end
        end
    end

    // =================================================================
    // Display
    // =================================================================
    seven_segment_controller #(
        .DIGIT_PERIOD(25_000)
    ) seven_seg_inst (
        .clk(clk), .rst_n(rst_n),
        .t0_data(t0_data),
        .t1_data(t1_data),
        .t2_data(t2_data),
        .t3_data(t3_data),
        .dp_enable(dp_enable),
        .dash_enable(dash_enable),
        .an(an),
        .segment(segment),
        .dp(dp)
    );

endmodule
