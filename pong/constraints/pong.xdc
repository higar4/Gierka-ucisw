set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

# 100 MHz LVDS system clock
set_property PACKAGE_PIN D7 [get_ports {CLK_100MHz_P}]
set_property PACKAGE_PIN D6 [get_ports {CLK_100MHz_N}]
set_property IOSTANDARD LVDS [get_ports {CLK_100MHz_P CLK_100MHz_N}]
create_clock -period 10.000 -name Clk_100MHz [get_ports {CLK_100MHz_P}]

# Pushbutton PB0 - reset
set_property PACKAGE_PIN AB6 [get_ports {PL_USER_PB[0]}]
set_property IOSTANDARD LVCMOS12 [get_ports {PL_USER_PB[0]}]

# White LEDs (8 outputs)
set_property PACKAGE_PIN AF5 [get_ports {PL_USER_LED[0]}]
set_property PACKAGE_PIN AE7 [get_ports {PL_USER_LED[1]}]
set_property PACKAGE_PIN AH2 [get_ports {PL_USER_LED[2]}]
set_property PACKAGE_PIN AE5 [get_ports {PL_USER_LED[3]}]
set_property PACKAGE_PIN AH1 [get_ports {PL_USER_LED[4]}]
set_property PACKAGE_PIN AE4 [get_ports {PL_USER_LED[5]}]
set_property PACKAGE_PIN AG1 [get_ports {PL_USER_LED[6]}]
set_property PACKAGE_PIN AF2 [get_ports {PL_USER_LED[7]}]
set_property IOSTANDARD LVCMOS12 [get_ports PL_USER_LED*]

# RGB LEDs (4x3 outputs, BGR)
set_property PACKAGE_PIN AD7 [get_ports {PL_LEDRGB0[0]}]
set_property PACKAGE_PIN AD9 [get_ports {PL_LEDRGB0[1]}]
set_property PACKAGE_PIN AE9 [get_ports {PL_LEDRGB0[2]}]
set_property PACKAGE_PIN AG9 [get_ports {PL_LEDRGB1[0]}]
set_property PACKAGE_PIN AE8 [get_ports {PL_LEDRGB1[1]}]
set_property PACKAGE_PIN AF8 [get_ports {PL_LEDRGB1[2]}]
set_property PACKAGE_PIN AF7 [get_ports {PL_LEDRGB2[0]}]
set_property PACKAGE_PIN AG8 [get_ports {PL_LEDRGB2[1]}]
set_property PACKAGE_PIN AG6 [get_ports {PL_LEDRGB2[2]}]
set_property PACKAGE_PIN AF6 [get_ports {PL_LEDRGB3[0]}]
set_property PACKAGE_PIN AH6 [get_ports {PL_LEDRGB3[1]}]
set_property PACKAGE_PIN AG5 [get_ports {PL_LEDRGB3[2]}]
set_property IOSTANDARD LVCMOS12 [get_ports PL_LEDRGB*]

# PS/2 Port A (keyboard)
set_property PACKAGE_PIN AB9 [get_ports {PS2A_Clk}]
set_property PACKAGE_PIN AB10 [get_ports {PS2A_Data}]
set_property IOSTANDARD LVCMOS33 [get_ports {PS2A_Clk PS2A_Data}]

# OLED I2C
set_property PACKAGE_PIN AE12 [get_ports {OLED_SCL}]
set_property PACKAGE_PIN AF12 [get_ports {OLED_SDA}]
set_property IOSTANDARD LVCMOS33 [get_ports {OLED_SCL OLED_SDA}]
