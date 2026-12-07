-- Cykliczne odswiezanie ekranu OLED_Txt (8 wierszy x 21 znakow)
-- Goto00, potem wiersze 0..6 po 21 znakow i wiersz 7 tylko 20 znakow
-- (zapis kolumny 20 w wierszu 7 spowodowalby scroll w OLED_Txt).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.icy_tower_pkg.all;

entity icy_tower_oled is
    generic (
        G_REFRESH : integer := 2_500_000   -- odswiezanie co 25 ms
    );
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        state    : in  state_t;
        px       : in  integer range 1 to 18;
        py       : in  integer range 1 to 7;
        grid     : in  grid_t;
        fl       : in  bcd3_t;
        best     : in  bcd3_t;
        dif      : in  integer range 1 to 3;
        goto00   : out std_logic;
        ascii_we : out std_logic;
        ascii    : out std_logic_vector(7 downto 0)
    );
end icy_tower_oled;

architecture Behavioral of icy_tower_oled is

    type txt_t is array (1 to 7) of string(1 to 20);

    constant MENU_TXT : txt_t := (
        "|                  |",
        "|    ICY TOWER     |",
        "|                  |",
        "| 1:EASY  (4 zn.)  |",
        "| 2:MED   (3 zn.)  |",
        "| 3:HARD  (2 zn.)  |",
        "| [SPACJA - START] |");

    constant OVER_TXT : txt_t := (
        "|                  |",
        "|    GAME OVER     |",
        "|                  |",
        "|  WYNIK:   000    |",
        "|  REKORD:  000    |",
        "| 1/2/3 - POZIOM   |",
        "| [SPACJA - AGAIN] |");

    constant STATUS_TXT : string(1 to 21) := "FL:000 BEST:000 DIF:1";

    signal cnt     : integer range 0 to G_REFRESH-1 := 0;
    signal writing : std_logic := '0';
    signal row     : integer range 0 to 7 := 0;
    signal col     : integer range 0 to 20 := 0;
    signal ch      : std_logic_vector(7 downto 0);

    function to_ascii(c : character) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(character'pos(c), 8));
    end function;

    function digit(d : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        return "0011" & d;   -- '0' = x"30"
    end function;

begin

    -- znak dla pozycji (row, col)
    process(row, col, state, px, py, grid, fl, best, dif)
    begin
        ch <= x"20";  -- spacja
        if row = 0 then
            case col is
                when 3  => ch <= digit(fl(11 downto 8));
                when 4  => ch <= digit(fl(7 downto 4));
                when 5  => ch <= digit(fl(3 downto 0));
                when 12 => ch <= digit(best(11 downto 8));
                when 13 => ch <= digit(best(7 downto 4));
                when 14 => ch <= digit(best(3 downto 0));
                when 20 => ch <= std_logic_vector(to_unsigned(48 + dif, 8));
                when others => ch <= to_ascii(STATUS_TXT(col + 1));
            end case;
        elsif col < 20 then
            case state is
                when ST_MENU =>
                    ch <= to_ascii(MENU_TXT(row)(col + 1));
                when ST_GAMEOVER =>
                    ch <= to_ascii(OVER_TXT(row)(col + 1));
                    if row = 4 or row = 5 then
                        if row = 4 then
                            case col is
                                when 12 => ch <= digit(fl(11 downto 8));
                                when 13 => ch <= digit(fl(7 downto 4));
                                when 14 => ch <= digit(fl(3 downto 0));
                                when others => null;
                            end case;
                        else
                            case col is
                                when 12 => ch <= digit(best(11 downto 8));
                                when 13 => ch <= digit(best(7 downto 4));
                                when 14 => ch <= digit(best(3 downto 0));
                                when others => null;
                            end case;
                        end if;
                    end if;
                when ST_PLAY =>
                    if col = 0 or col = 19 then
                        ch <= to_ascii('|');
                    elsif row = py and col = px then
                        ch <= to_ascii('@');
                    elsif grid(row)(col) = '1' then
                        ch <= to_ascii('=');
                    end if;
            end case;
        end if;
    end process;

    -- odswiezanie: 1 znak na takt
    process(clk)
    begin
        if rising_edge(clk) then
            goto00   <= '0';
            ascii_we <= '0';
            if rst = '1' then
                cnt     <= 0;
                writing <= '0';
            elsif writing = '0' then
                if cnt = G_REFRESH-1 then
                    cnt     <= 0;
                    goto00  <= '1';
                    writing <= '1';
                    row     <= 0;
                    col     <= 0;
                else
                    cnt <= cnt + 1;
                end if;
            else
                ascii    <= ch;
                ascii_we <= '1';
                if row = 7 and col = 19 then
                    writing <= '0';           -- koniec, bez kolumny 20 w wierszu 7
                elsif col = 20 then
                    col <= 0;
                    row <= row + 1;
                else
                    col <= col + 1;
                end if;
            end if;
        end if;
    end process;

end Behavioral;
