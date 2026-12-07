-- Icy Tower - modul glowny (AUP-ZU3 + przystawka: PS/2 A, OLED, PB0)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.icy_tower_pkg.all;

library UNISIM;
use UNISIM.VComponents.all;

entity icy_tower_top is
    port (
        CLK_100MHz_P : in    std_logic;
        CLK_100MHz_N : in    std_logic;
        PL_USER_PB   : in    std_logic_vector(0 downto 0);
        PS2A_Clk     : in    std_logic;
        PS2A_Data    : in    std_logic;
        OLED_SDA     : inout std_logic;
        OLED_SCL     : inout std_logic
    );
end icy_tower_top;

architecture Structural of icy_tower_top is

    signal clk_ibuf, clk : std_logic;

    -- synchronizatory 2-FF (PS/2 idle = '1', PB0 idle = '0')
    signal pb_s   : std_logic_vector(1 downto 0) := "00";
    signal ps2c_s : std_logic_vector(1 downto 0) := "11";
    signal ps2d_s : std_logic_vector(1 downto 0) := "11";
    signal rst : std_logic;

    signal key_code : std_logic_vector(7 downto 0);
    signal e0, f0, key_rdy, key_rdy_std : std_logic;

    signal state : state_t;
    signal px    : integer range 1 to 18;
    signal py    : integer range 1 to 7;
    signal grid  : grid_t;
    signal fl, best : bcd3_t;
    signal dif   : integer range 1 to 3;

    signal goto00, ascii_we : std_logic;
    signal ascii : std_logic_vector(7 downto 0);

begin

    U_IBUFDS : IBUFDS port map (I => CLK_100MHz_P, IB => CLK_100MHz_N, O => clk_ibuf);
    U_BUFG   : BUFG   port map (I => clk_ibuf, O => clk);

    process(clk)
    begin
        if rising_edge(clk) then
            pb_s   <= pb_s(0)   & PL_USER_PB(0);
            ps2c_s <= ps2c_s(0) & PS2A_Clk;
            ps2d_s <= ps2d_s(0) & PS2A_Data;
        end if;
    end process;
    rst <= pb_s(1);

    U_KBD : entity work.PS2_Kbd
        port map (
            Clk_100MHz => clk,
            PS2_Clk    => ps2c_s(1),
            PS2_Data   => ps2d_s(1),
            Key_Code   => key_code,
            E0         => e0,
            F0         => f0,
            Key_Rdy    => key_rdy
        );

    key_rdy_std <= key_rdy and not e0;

    U_GAME : entity work.icy_tower_game
        port map (
            clk => clk, rst => rst,
            key_code => key_code, f0 => f0, key_rdy => key_rdy_std,
            state => state, px => px, py => py, grid => grid,
            fl => fl, best => best, dif => dif
        );

    U_SCREEN : entity work.icy_tower_oled
        port map (
            clk => clk, rst => rst,
            state => state, px => px, py => py, grid => grid,
            fl => fl, best => best, dif => dif,
            goto00 => goto00, ascii_we => ascii_we, ascii => ascii
        );

    U_OLED : entity work.OLED_Txt
        port map (
            Clk_100MHz => clk,
            Goto00     => goto00,
            NewLine    => '0',
            Home       => '0',
            ASCII_WE   => ascii_we,
            ASCII      => ascii,
            OLED_SDA   => OLED_SDA,
            OLED_SCL   => OLED_SCL
        );

end Structural;
