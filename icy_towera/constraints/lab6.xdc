set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# 100 MHz LVDS system clock
set_property PACKAGE_PIN D7 [get_ports {CLK_100MHz_P}]
set_property PACKAGE_PIN D6 [get_ports {CLK_100MHz_N}]
set_property IOSTANDARD LVDS [get_ports {CLK_100MHz_P CLK_100MHz_N}]
create_clock -period 10.000 -name Clk_100MHz [get_ports {CLK_100MHz_P}]

# Pushbutton PB0 - reset
set_property PACKAGE_PIN AB6 [get_ports {PL_USER_PB[0]}]
set_property IOSTANDARD LVCMOS12 [get_ports {PL_USER_PB[0]}]

# PS/2 Port A (keyboard)
set_property PACKAGE_PIN AB9 [get_ports {PS2A_Clk}]
set_property PACKAGE_PIN AB10 [get_ports {PS2A_Data}]
set_property IOSTANDARD LVCMOS33 [get_ports {PS2A_Clk PS2A_Data}]

# OLED I2C
set_property PACKAGE_PIN AE12 [get_ports {OLED_SCL}]
set_property PACKAGE_PIN AF12 [get_ports {OLED_SDA}]
set_property IOSTANDARD LVCMOS33 [get_ports {OLED_SCL OLED_SDA}]
