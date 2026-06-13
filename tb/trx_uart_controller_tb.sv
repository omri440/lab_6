/**
 * trx_uart_controller_tb.sv - Lab 6 testbench.
 *
 * Exercises both modes:
 *   sw[15]=0 (TX/Lab 5 carry-over):
 *     - Reset behaviour
 *
 *   sw[15]=1 (Lab 6 RGB):
 *     - RX {R200,G100,B050} updates applied_r/g/b
 *     - RX {L017} / {L016} switches active LED
 *     - RX {L042} (out-of-range) is rejected
 *     - Button cursor + edit + commit
 *     - Cursor and value saturation (no wrap)
 *
 * Real-baud timing (1736 cycle UART bit) so RX waveforms match the board.
 * Only the slow button-latch / debouncer thresholds are scaled down via
 * defparam.
 */

`timescale 1ns / 1ps

module trx_uart_controller_tb;

    // -------------------------------------------------------------------------
    // Timing constants
    // -------------------------------------------------------------------------
    localparam int CLK_PERIOD_NS   = 10;
    localparam int UART_BIT_CYCLES = 1736;
    localparam int BTN_HOLD_CYCLES = 30;
    localparam int RX_SETTLE       = 200;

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

    // Scale slow latches / debouncers for fast sim
    defparam dut.button_latch_inst.DEBOUNCE_CYCLES = 4;
    defparam dut.button_latch_inst.LATCH_CYCLES    = 16;
    generate
        for (genvar g = 0; g < 5; g++) begin : tb_scale
            defparam dut.btn_dbnc[g].u_db.DEBOUNCE_CYCLES = 8;
            defparam dut.btn_dbnc[g].u_db.CTR_WIDTH       = 5;
        end
    endgenerate

    initial clk = 1'b0;
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    // -------------------------------------------------------------------------
    // Pass / fail tally
    // -------------------------------------------------------------------------
    int checks_total = 0;
    int checks_pass  = 0;
    int checks_fail  = 0;

    task automatic test_start(input string name);
        $display("\n------------------------------------------------------------");
        $display("[TEST] %s", name);
        $display("------------------------------------------------------------");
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

    task automatic set_lab6_mode; begin sw[15] = 1'b1; tick(5); end endtask
    task automatic set_tx_mode;   begin sw[15] = 1'b0; tick(5); end endtask

    task automatic send_rx_byte(input logic [7:0] data);
        begin
            rx_in_drv = 1'b1;
            tick(2);
            rx_in_drv = 1'b0;
            tick(UART_BIT_CYCLES);
            for (int i = 0; i < 8; i++) begin
                rx_in_drv = data[i];
                tick(UART_BIT_CYCLES);
            end
            rx_in_drv = 1'b1;
            tick(UART_BIT_CYCLES);
        end
    endtask

    task automatic send_rx_string(input string s);
        logic [7:0] ch;
        begin
            $display("INFO  Sending RX: %s", s);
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

    // -------------------------------------------------------------------------
    // Main sequence
    // -------------------------------------------------------------------------
    initial begin
        $display("============================================================");
        $display("Lab 6 - trx_uart_controller TB");
        $display("============================================================");

        apply_reset();

        test_start("1. Reset behaviour");
        check("uart_tx idles high",            uart_tx === 1'b1);
        check("led[15] follows sw[15]",        led[15] === 1'b0);
        check("LED16 outputs all 0",           {led16_r, led16_g, led16_b} === 3'b000);
        check("LED17 outputs all 0",           {led17_r, led17_g, led17_b} === 3'b000);
        check("Initial applied_led = 16",      dut.applied_led === 8'd16);

        test_start("2. Lab 6 mode + RX {R200,G100,B050}");
        set_lab6_mode();
        check("led[15] = 1 in Lab 6 mode",     led[15] === 1'b1);

        send_rx_string("{R200,G100,B050}");
        tick(RX_SETTLE);
        check("applied_r = 200",               dut.applied_r === 8'd200);
        check("applied_g = 100",               dut.applied_g === 8'd100);
        check("applied_b = 50",                dut.applied_b === 8'd50);
        check("staged_r  = 200",               dut.staged_r  === 8'd200);
        check("LED16 still selected",          dut.applied_led === 8'd16);
        check("LED17 outputs all 0",           {led17_r, led17_g, led17_b} === 3'b000);

        test_start("3. RX {L017} switches active LED");
        send_rx_string("{L017}");
        tick(RX_SETTLE);
        check("applied_led = 17",              dut.applied_led === 8'd17);
        check("LED16 outputs all 0 now",       {led16_r, led16_g, led16_b} === 3'b000);

        test_start("4. RX {L016} switches back");
        send_rx_string("{L016}");
        tick(RX_SETTLE);
        check("applied_led = 16",              dut.applied_led === 8'd16);

        test_start("5. Malformed RX {L042} rejected");
        send_rx_string("{L042}");
        tick(RX_SETTLE);
        check("applied_led unchanged",         dut.applied_led === 8'd16);

        test_start("6. Button cursor + edit + commit");
        send_rx_string("{R000,G000,B000}");
        tick(RX_SETTLE);
        check("staged_r reset to 0",           dut.staged_r === 8'd0);

        press_btn(btnr);
        press_btn(btnr);
        check("selected_arg = 2 (G)",          dut.selected_arg === 2'd2);

        for (int i = 0; i < 5; i++) press_btn(btnu);
        check("staged_g = 5",                  dut.staged_g  === 8'd5);
        check("applied_g still 0 pre-commit",  dut.applied_g === 8'd0);

        press_btn(center_btn);
        tick(50);
        check("applied_g = 5 after commit",    dut.applied_g === 8'd5);

        test_start("7. Cursor saturates at 3");
        press_btn(btnr);
        press_btn(btnr);
        check("selected_arg saturates at 3",   dut.selected_arg === 2'd3);

        test_start("8. Value saturates at 255");
        press_btn(btnl);
        press_btn(btnl);
        check("selected_arg = 1 (R)",          dut.selected_arg === 2'd1);

        for (int i = 0; i < 300; i++) press_btn(btnu);
        check("staged_r saturates at 255",     dut.staged_r === 8'd255);

        $display("\n============================================================");
        $display("TEST SUMMARY");
        $display("  Total: %0d   Pass: %0d   Fail: %0d",
                 checks_total, checks_pass, checks_fail);
        if (checks_fail == 0) $display("  RESULT: PASS");
        else                  $display("  RESULT: FAIL");
        $display("============================================================");

        #1000;
        $finish;
    end

endmodule
