/**
 * trx_uart_controller_tb.sv - Lab 6 testbench, structured for report screenshots.
 *
 * Each numbered phase below corresponds to one screenshot in the report.
 * The phases run sequentially in simulated time; the $display messages
 * print the approximate sim-time start of each phase so you can navigate
 * the waveform quickly. Use the companion lab6_waves.tcl to set up the
 * wave window before running.
 *
 * Phase layout:
 *   P1 - Reset behaviour                       (board boot state)
 *   P2 - Mode switch into Lab 6                (sw[15] flip)
 *   P3 - Valid RGB message {R200,G100,B050}    (full RX -> PWM chain)
 *   P4 - LED selector message {L017}           (LED demux switch)
 *   P5 - Bad LED message {L042} rejected       (parser error path)
 *   P6 - Button cursor traversal               (4 cursor positions)
 *   P7 - Up/Down value editing + Center commit (staging vs applied)
 *   P8 - Value saturation at 255               (no wrap)
 *   P9 - Final color via UART                  ({R255,G128,B064})
 */

`timescale 1ns / 1ps

module trx_uart_controller_tb;

    // -------------------------------------------------------------------------
    // Timing
    // -------------------------------------------------------------------------
    localparam int CLK_PERIOD_NS   = 10;
    localparam int UART_BIT_CYCLES = 1736;            // real 57600 baud
    localparam int BTN_HOLD_CYCLES = 30;              // long enough for the
                                                       // scaled debouncer (8)
    localparam int RX_SETTLE       = 200;             // cycles to wait after
                                                       // each RX message

    // -------------------------------------------------------------------------
    // DUT signals
    // -------------------------------------------------------------------------
    logic        clk;
    logic        rst_n;
    logic [15:0] sw;
    logic        center_btn, btnu, btnd, btnl, btnr;
    logic        rx_in_drv;

    logic        uart_tx;
    logic [15:0] led;
    logic [7:0]  an;
    logic [6:0]  segment;
    logic        dp;
    logic        led16_r, led16_g, led16_b;
    logic        led17_r, led17_g, led17_b;

    trx_uart_controller dut (
        .clk(clk), .rst_n(rst_n),
        .sw(sw),
        .center_btn(center_btn),
        .btnu(btnu), .btnd(btnd), .btnl(btnl), .btnr(btnr),
        .rx_in(rx_in_drv),
        .uart_tx(uart_tx),
        .led(led),
        .an(an), .segment(segment), .dp(dp),
        .led16_r(led16_r), .led16_g(led16_g), .led16_b(led16_b),
        .led17_r(led17_r), .led17_g(led17_g), .led17_b(led17_b)
    );

    // Scale slow latches / debouncers for fast sim. RX baud stays at real
    // 1736 cycles per bit because the TB drives it at that rate.
    defparam dut.button_latch_inst.DEBOUNCE_CYCLES = 4;
    defparam dut.button_latch_inst.LATCH_CYCLES    = 16;
    defparam dut.btn_dbnc[0].u_db.DEBOUNCE_CYCLES = 8;
    defparam dut.btn_dbnc[1].u_db.DEBOUNCE_CYCLES = 8;
    defparam dut.btn_dbnc[2].u_db.DEBOUNCE_CYCLES = 8;
    defparam dut.btn_dbnc[3].u_db.DEBOUNCE_CYCLES = 8;
    defparam dut.btn_dbnc[4].u_db.DEBOUNCE_CYCLES = 8;
    defparam dut.btn_dbnc[0].u_db.CTR_WIDTH = 5;
    defparam dut.btn_dbnc[1].u_db.CTR_WIDTH = 5;
    defparam dut.btn_dbnc[2].u_db.CTR_WIDTH = 5;
    defparam dut.btn_dbnc[3].u_db.CTR_WIDTH = 5;
    defparam dut.btn_dbnc[4].u_db.CTR_WIDTH = 5;

    // -------------------------------------------------------------------------
    // Clock
    // -------------------------------------------------------------------------
    initial clk = 1'b0;
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    // -------------------------------------------------------------------------
    // PASS/FAIL counters
    // -------------------------------------------------------------------------
    int checks_total = 0;
    int checks_pass  = 0;
    int checks_fail  = 0;

    // -------------------------------------------------------------------------
    // Helper tasks
    // -------------------------------------------------------------------------
    task automatic phase_banner(input int n, input string name);
        $display("");
        $display("============================================================");
        $display(" PHASE %0d  (t = %0t)  %s", n, $time, name);
        $display("============================================================");
    endtask

    task automatic check(input string msg, input bit cond);
        checks_total++;
        if (cond) begin
            checks_pass++;
            $display("PASS  %s", msg);
        end else begin
            checks_fail++;
            $display("FAIL  %s", msg);
        end
    endtask

    task automatic tick(input int n);
        repeat (n) @(posedge clk);
    endtask

    task automatic apply_reset;
        begin
            rst_n      = 1'b0;
            sw         = 16'h0000;
            center_btn = 1'b0;
            btnu = 1'b0; btnd = 1'b0; btnl = 1'b0; btnr = 1'b0;
            rx_in_drv  = 1'b1;
            tick(20);
            rst_n = 1'b1;
            tick(20);
        end
    endtask

    task automatic enter_lab6_mode;
        begin
            sw[15] = 1'b1;
            tick(50);   // let the mode bit propagate visibly in the waveform
        end
    endtask

    // -------------------------------------------------------------------------
    // RX serial driver
    // -------------------------------------------------------------------------
    task automatic send_rx_byte(input logic [7:0] data);
        begin
            rx_in_drv = 1'b1;
            tick(2);
            rx_in_drv = 1'b0;                       // start
            tick(UART_BIT_CYCLES);
            for (int i = 0; i < 8; i++) begin
                rx_in_drv = data[i];                // LSB first
                tick(UART_BIT_CYCLES);
            end
            rx_in_drv = 1'b1;                       // stop
            tick(UART_BIT_CYCLES);
        end
    endtask

    task automatic send_rx_string(input string s);
        logic [7:0] ch;
        begin
            $display("  sending: %s", s);
            for (int i = 0; i < s.len(); i++) begin
                ch = s[i];
                send_rx_byte(ch);
            end
            tick(20);
        end
    endtask

    task automatic press_btn(ref logic b);
        begin
            b = 1'b1;
            tick(BTN_HOLD_CYCLES);
            b = 1'b0;
            tick(BTN_HOLD_CYCLES);
        end
    endtask

    // =========================================================================
    // Main sequence
    // =========================================================================
    initial begin
        $display("============================================================");
        $display(" Lab 6 - trx_uart_controller TB");
        $display(" Source lab6_waves.tcl in the sim console for the wave setup");
        $display("============================================================");

        apply_reset();

        // --- P1: Reset behaviour
        phase_banner(1, "Reset behaviour");
        check("uart_tx idles high",          uart_tx === 1'b1);
        check("led[15] = sw[15] = 0",        led[15] === 1'b0);
        check("LED16 outputs off",           {led16_r, led16_g, led16_b} === 3'b000);
        check("LED17 outputs off",           {led17_r, led17_g, led17_b} === 3'b000);
        check("applied_led default = 16",    dut.applied_led === 8'd16);
        check("applied_r default = 0",       dut.applied_r   === 8'd0);
        check("selected_arg default = 0 (LED)", dut.selected_arg === 2'd0);

        tick(200);

        // --- P2: Enter Lab 6 mode
        phase_banner(2, "Enter Lab 6 mode (sw[15] = 1)");
        enter_lab6_mode();
        check("led[15] now high",            led[15] === 1'b1);
        check("Cursor LEDs at T3 lit",       led[13:12] === 2'b11);
        tick(200);

        // --- P3: Valid RGB message
        phase_banner(3, "Valid RGB message {R200,G100,B050}");
        send_rx_string("{R200,G100,B050}");
        tick(RX_SETTLE);
        check("applied_r  = 200",            dut.applied_r   === 8'd200);
        check("applied_g  = 100",            dut.applied_g   === 8'd100);
        check("applied_b  = 50",             dut.applied_b   === 8'd50);
        check("staged_r   = 200",            dut.staged_r    === 8'd200);
        check("LED16 still selected",        dut.applied_led === 8'd16);
        check("LED17 outputs all 0",         {led17_r, led17_g, led17_b} === 3'b000);
        tick(2000);   // hold long enough to capture a few PWM cycles

        // --- P4: LED selector switch
        phase_banner(4, "LED selector message {L017}");
        send_rx_string("{L017}");
        tick(RX_SETTLE);
        check("applied_led = 17",            dut.applied_led === 8'd17);
        check("LED16 outputs all 0",         {led16_r, led16_g, led16_b} === 3'b000);
        tick(2000);

        // --- P5: Bad LED message
        phase_banner(5, "Malformed {L042} -> rejected");
        send_rx_string("{L042}");
        tick(RX_SETTLE);
        check("applied_led unchanged (17)",  dut.applied_led === 8'd17);
        tick(200);

        // Reset back to LED16 + all-zero colors for the button demo
        send_rx_string("{L016}");
        tick(RX_SETTLE);
        send_rx_string("{R000,G000,B000}");
        tick(RX_SETTLE);

        // --- P6: Button cursor traversal
        phase_banner(6, "Cursor traversal: Right x3 then Left x3");
        check("cursor on LED (T3)",          dut.selected_arg === 2'd0);
        press_btn(btnr); tick(100);
        check("cursor on R (T2)",            dut.selected_arg === 2'd1);
        press_btn(btnr); tick(100);
        check("cursor on G (T1)",            dut.selected_arg === 2'd2);
        press_btn(btnr); tick(100);
        check("cursor on B (T0)",            dut.selected_arg === 2'd3);
        press_btn(btnr); tick(100);
        check("cursor saturates at B (no wrap)", dut.selected_arg === 2'd3);
        press_btn(btnl); tick(100);
        check("back to G",                   dut.selected_arg === 2'd2);
        press_btn(btnl); tick(100);
        press_btn(btnl); tick(100);
        check("back to LED",                 dut.selected_arg === 2'd0);

        // --- P7: Staged edit + Center commit
        phase_banner(7, "Edit + Center commit");
        press_btn(btnr); tick(100);                       // cursor -> R
        // Press Up 5 times: staged_r 0 -> 5
        for (int i = 0; i < 5; i++) press_btn(btnu);
        check("staged_r = 5",                dut.staged_r  === 8'd5);
        check("applied_r still 0 (no commit)", dut.applied_r === 8'd0);
        tick(500);
        press_btn(center_btn); tick(200);
        check("applied_r = 5 after Center",  dut.applied_r === 8'd5);
        tick(2000);

        // --- P8: Value saturation
        phase_banner(8, "Value saturation at 255 (no wrap)");
        for (int i = 0; i < 300; i++) press_btn(btnu);
        check("staged_r saturates at 255",   dut.staged_r === 8'd255);
        press_btn(center_btn); tick(200);
        check("applied_r = 255 after commit", dut.applied_r === 8'd255);
        tick(2000);

        // --- P9: Final colour via UART
        phase_banner(9, "Final UART RGB {R255,G128,B064}");
        send_rx_string("{R255,G128,B064}");
        tick(RX_SETTLE);
        check("applied_r = 255",             dut.applied_r === 8'd255);
        check("applied_g = 128",             dut.applied_g === 8'd128);
        check("applied_b = 64",              dut.applied_b === 8'd64);
        tick(4000);   // 4 us at scaled-baud = a few PWM periods - good shot

        // --- Summary
        $display("");
        $display("============================================================");
        $display(" TEST SUMMARY");
        $display("   Total: %0d   Pass: %0d   Fail: %0d",
                 checks_total, checks_pass, checks_fail);
        if (checks_fail == 0) $display("   RESULT: PASS");
        else                  $display("   RESULT: FAIL");
        $display("============================================================");

        #1000;
        $finish;
    end

endmodule
