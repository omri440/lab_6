# =====================================================================
# lab6_waves.tcl - one-shot wave window setup for Lab 6 simulation.
#
# Usage (from Vivado simulator Tcl console):
#     source /Users/omriasulin/dev/lab4/lab6/tb/lab6_waves.tcl
#
# Or set as the project's simulation startup script:
#     Tools -> Settings -> Simulation -> xsim.simulate.tcl.post
#
# Adds all the signals needed for the Lab 6 report screenshots, grouped
# by functional block. Radix is preset per signal type:
#   - 1-bit control signals     ->  binary
#   - byte values (data, RGB)   ->  unsigned decimal  (easy to read 0..255)
#   - msg buffer bytes          ->  ASCII             (shows the actual chars)
#   - state enums               ->  default (string)  (shows IDLE / VALIDATE / ..)
# =====================================================================

# Clear anything that might already be in the wave window
catch { remove_wave [get_waves *] }

# ---------------------------------------------------------------------
# Section 1: Top-level I/O
# ---------------------------------------------------------------------
add_wave_divider "===== TOP I/O ====="
add_wave -radix binary   /trx_uart_controller_tb/clk
add_wave -radix binary   /trx_uart_controller_tb/rst_n
add_wave -radix hex      /trx_uart_controller_tb/sw
add_wave -radix binary   /trx_uart_controller_tb/sw\[15\]
add_wave -radix binary   /trx_uart_controller_tb/center_btn
add_wave -radix binary   /trx_uart_controller_tb/btnu
add_wave -radix binary   /trx_uart_controller_tb/btnd
add_wave -radix binary   /trx_uart_controller_tb/btnl
add_wave -radix binary   /trx_uart_controller_tb/btnr
add_wave -radix binary   /trx_uart_controller_tb/rx_in_drv
add_wave -radix binary   /trx_uart_controller_tb/uart_tx
add_wave -radix hex      /trx_uart_controller_tb/led

# ---------------------------------------------------------------------
# Section 2: Mode gating
# ---------------------------------------------------------------------
add_wave_divider "===== MODE GATING ====="
add_wave -radix binary /trx_uart_controller_tb/dut/gated_btnc
add_wave -radix binary /trx_uart_controller_tb/dut/gated_rx_in
add_wave -radix binary /trx_uart_controller_tb/dut/gated_pc
add_wave -radix binary /trx_uart_controller_tb/dut/gated_pu
add_wave -radix binary /trx_uart_controller_tb/dut/gated_pd
add_wave -radix binary /trx_uart_controller_tb/dut/gated_pl
add_wave -radix binary /trx_uart_controller_tb/dut/gated_pr

# ---------------------------------------------------------------------
# Section 3: Debouncer pulses
# ---------------------------------------------------------------------
add_wave_divider "===== DEBOUNCER PULSES ====="
add_wave -radix binary /trx_uart_controller_tb/dut/pulse_c
add_wave -radix binary /trx_uart_controller_tb/dut/pulse_u
add_wave -radix binary /trx_uart_controller_tb/dut/pulse_d
add_wave -radix binary /trx_uart_controller_tb/dut/pulse_l
add_wave -radix binary /trx_uart_controller_tb/dut/pulse_r

# ---------------------------------------------------------------------
# Section 4: RX bit-level PHY
# ---------------------------------------------------------------------
add_wave_divider "===== RX PHY ====="
add_wave           /trx_uart_controller_tb/dut/rx_phy_inst/state
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_phy_inst/sample_counter
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_phy_inst/bit_count
add_wave -radix hex      /trx_uart_controller_tb/dut/rx_phy_inst/rx_shift
add_wave -radix hex      /trx_uart_controller_tb/dut/rx_byte
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_byte_ready

# ---------------------------------------------------------------------
# Section 5: RX MAC (16-byte sliding buffer)
# ---------------------------------------------------------------------
add_wave_divider "===== RX MAC ====="
# Show the buffer as ASCII so screenshots are readable
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[15\]
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[14\]
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[10\]
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[9\]
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[5\]
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[4\]
add_wave -radix ascii    /trx_uart_controller_tb/dut/rx_msg\[0\]
add_wave -radix binary   /trx_uart_controller_tb/dut/is_msg_short
add_wave -radix binary   /trx_uart_controller_tb/dut/is_msg_long

# ---------------------------------------------------------------------
# Section 6: RX Parser
# ---------------------------------------------------------------------
add_wave_divider "===== RX PARSER ====="
add_wave                 /trx_uart_controller_tb/dut/rx_parser_inst/state
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_parser_inst/saw_short
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_parser_inst/is_rcv
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_parser_inst/is_rgb
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_parser_inst/is_led
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_parser_inst/sum_field1
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_parser_inst/sum_field2
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_parser_inst/sum_field3
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_r
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_g
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_b
add_wave -radix unsigned /trx_uart_controller_tb/dut/rx_led
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_rgb_update
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_led_update
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_msg_valid
add_wave -radix binary   /trx_uart_controller_tb/dut/rx_msg_error

# ---------------------------------------------------------------------
# Section 7: val_updater (staging + commit)
# ---------------------------------------------------------------------
add_wave_divider "===== VAL UPDATER ====="
add_wave -radix unsigned /trx_uart_controller_tb/dut/selected_arg
add_wave -radix unsigned /trx_uart_controller_tb/dut/staged_led
add_wave -radix unsigned /trx_uart_controller_tb/dut/staged_r
add_wave -radix unsigned /trx_uart_controller_tb/dut/staged_g
add_wave -radix unsigned /trx_uart_controller_tb/dut/staged_b
add_wave -radix unsigned /trx_uart_controller_tb/dut/applied_led
add_wave -radix unsigned /trx_uart_controller_tb/dut/applied_r
add_wave -radix unsigned /trx_uart_controller_tb/dut/applied_g
add_wave -radix unsigned /trx_uart_controller_tb/dut/applied_b

# ---------------------------------------------------------------------
# Section 8: RGB controller (gamma -> CIE -> PWM)
# ---------------------------------------------------------------------
add_wave_divider "===== RGB CONTROLLER ====="
add_wave -radix unsigned /trx_uart_controller_tb/dut/rgb_ctrl_inst/rgb_path\[0\]/u_path/lut_val
add_wave -radix unsigned /trx_uart_controller_tb/dut/rgb_ctrl_inst/rgb_path\[0\]/u_path/scaled_val
add_wave -radix unsigned /trx_uart_controller_tb/dut/rgb_ctrl_inst/rgb_path\[1\]/u_path/lut_val
add_wave -radix unsigned /trx_uart_controller_tb/dut/rgb_ctrl_inst/rgb_path\[1\]/u_path/scaled_val
add_wave -radix unsigned /trx_uart_controller_tb/dut/rgb_ctrl_inst/rgb_path\[2\]/u_path/lut_val
add_wave -radix unsigned /trx_uart_controller_tb/dut/rgb_ctrl_inst/rgb_path\[2\]/u_path/scaled_val
add_wave -radix binary   /trx_uart_controller_tb/dut/pwm_r
add_wave -radix binary   /trx_uart_controller_tb/dut/pwm_g
add_wave -radix binary   /trx_uart_controller_tb/dut/pwm_b

# ---------------------------------------------------------------------
# Section 9: LED outputs (board pins)
# ---------------------------------------------------------------------
add_wave_divider "===== BOARD LED OUTPUTS ====="
add_wave -radix binary /trx_uart_controller_tb/led16_r
add_wave -radix binary /trx_uart_controller_tb/led16_g
add_wave -radix binary /trx_uart_controller_tb/led16_b
add_wave -radix binary /trx_uart_controller_tb/led17_r
add_wave -radix binary /trx_uart_controller_tb/led17_g
add_wave -radix binary /trx_uart_controller_tb/led17_b

# ---------------------------------------------------------------------
# Section 10: 7-segment field bytes (display content)
# ---------------------------------------------------------------------
add_wave_divider "===== 7-SEG FIELDS ====="
add_wave -radix hex /trx_uart_controller_tb/dut/t0_data
add_wave -radix hex /trx_uart_controller_tb/dut/t1_data
add_wave -radix hex /trx_uart_controller_tb/dut/t2_data
add_wave -radix hex /trx_uart_controller_tb/dut/t3_data
add_wave -radix hex /trx_uart_controller_tb/dut/dp_enable
add_wave -radix hex /trx_uart_controller_tb/dut/dash_enable

# ---------------------------------------------------------------------
# Default: zoom to fit and start running
# ---------------------------------------------------------------------
puts ""
puts "============================================================"
puts " Lab 6 wave window populated. Run with:  run all"
puts "============================================================"
