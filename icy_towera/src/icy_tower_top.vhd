library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

library UNISIM;
use UNISIM.VComponents.ALL;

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

architecture Behavioral of icy_tower_top is
    signal clk_buf       : std_logic;
    signal clk           : std_logic;

    signal rst_sync      : std_logic_vector(1 downto 0) := "00";
    signal ps2_clk_sync  : std_logic_vector(1 downto 0) := "11";
    signal ps2_data_sync : std_logic_vector(1 downto 0) := "11";

    signal key_code      : std_logic_vector(7 downto 0);
    signal key_e0        : std_logic;
    signal key_f0        : std_logic;
    signal key_rdy       : std_logic;

    signal game_state    : std_logic_vector(1 downto 0);
    signal dif_val       : std_logic_vector(1 downto 0);
    signal px_val        : std_logic_vector(4 downto 0);
    signal py_val        : std_logic_vector(2 downto 0);
    signal plat_flat     : std_logic_vector(125 downto 0);
    signal fl_bcd        : std_logic_vector(11 downto 0);
    signal best_bcd      : std_logic_vector(11 downto 0);

    signal oled_goto00   : std_logic;
    signal oled_newline  : std_logic;
    signal oled_home     : std_logic;
    signal oled_we       : std_logic;
    signal oled_ascii    : std_logic_vector(7 downto 0);

    component PS2_Kbd is
        port (
            Clk_100MHz : in  std_logic;
            Key_Code   : out std_logic_vector(7 downto 0);
            E0         : out std_logic;
            F0         : out std_logic;
            Key_Rdy    : out std_logic;
            PS2_Clk    : in  std_logic;
            PS2_Data   : in  std_logic
        );
    end component;

    component OLED_Txt is
        port (
            Clk_100MHz : in    std_logic;
            Goto00     : in    std_logic;
            NewLine    : in    std_logic;
            Home       : in    std_logic;
            ASCII_WE   : in    std_logic;
            ASCII      : in    std_logic_vector(7 downto 0);
            OLED_SDA   : inout std_logic;
            OLED_SCL   : inout std_logic
        );
    end component;
begin

    CLK_IN : IBUFDS
        port map (
            I  => CLK_100MHz_P,
            IB => CLK_100MHz_N,
            O  => clk_buf
        );

    U_CLK_BUF : BUFG
        port map (
            I => clk_buf,
            O => clk
        );

    process(clk)
    begin
        if rising_edge(clk) then
            rst_sync      <= rst_sync(0)      & PL_USER_PB(0);
            ps2_clk_sync  <= ps2_clk_sync(0)  & PS2A_Clk;
            ps2_data_sync <= ps2_data_sync(0) & PS2A_Data;
        end if;
    end process;

    U_KBD : PS2_Kbd
        port map (
            Clk_100MHz => clk,
            Key_Code   => key_code,
            E0         => key_e0,
            F0         => key_f0,
            Key_Rdy    => key_rdy,
            PS2_Clk    => ps2_clk_sync(1),
            PS2_Data   => ps2_data_sync(1)
        );

    U_GAME : entity work.icy_tower_game
        port map (
            clk        => clk,
            rst        => rst_sync(1),
            key_code   => key_code,
            key_e0     => key_e0,
            key_f0     => key_f0,
            key_rdy    => key_rdy,
            game_state => game_state,
            dif_out    => dif_val,
            px_out     => px_val,
            py_out     => py_val,
            plat_flat  => plat_flat,
            fl_bcd     => fl_bcd,
            best_bcd   => best_bcd
        );

    U_OLED_DRV : entity work.icy_tower_oled
        port map (
            clk          => clk,
            rst          => rst_sync(1),
            game_state   => game_state,
            dif_in       => dif_val,
            px_in        => px_val,
            py_in        => py_val,
            plat_flat    => plat_flat,
            fl_bcd       => fl_bcd,
            best_bcd     => best_bcd,
            oled_goto00  => oled_goto00,
            oled_newline => oled_newline,
            oled_home    => oled_home,
            oled_we      => oled_we,
            oled_ascii   => oled_ascii
        );

    U_OLED : OLED_Txt
        port map (
            Clk_100MHz => clk,
            Goto00     => oled_goto00,
            NewLine    => oled_newline,
            Home       => oled_home,
            ASCII_WE   => oled_we,
            ASCII      => oled_ascii,
            OLED_SDA   => OLED_SDA,
            OLED_SCL   => OLED_SCL
        );

end Behavioral;
