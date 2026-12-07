library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity icy_tower_oled is
    generic (
        G_REFRESH_DIV : positive := 2000000
    );
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        game_state : in  std_logic_vector(1 downto 0);
        dif_in     : in  std_logic_vector(1 downto 0);
        px_in      : in  std_logic_vector(4 downto 0);
        py_in      : in  std_logic_vector(2 downto 0);
        plat_flat  : in  std_logic_vector(125 downto 0);
        fl_bcd     : in  std_logic_vector(11 downto 0);
        best_bcd   : in  std_logic_vector(11 downto 0);
        oled_goto00 : out std_logic;
        oled_newline: out std_logic;
        oled_home   : out std_logic;
        oled_we     : out std_logic;
        oled_ascii  : out std_logic_vector(7 downto 0)
    );
end icy_tower_oled;

architecture Behavioral of icy_tower_oled is
    constant ST_MENU     : std_logic_vector(1 downto 0) := "00";
    constant ST_PLAY     : std_logic_vector(1 downto 0) := "01";
    constant ST_GAMEOVER : std_logic_vector(1 downto 0) := "10";

    type t_draw_state is (S_WAIT, S_DRAW, S_DONE);
    signal draw_state : t_draw_state := S_WAIT;
    signal ref_cnt    : integer range 0 to G_REFRESH_DIV := 0;
    signal row        : integer range 0 to 7  := 0;
    signal col        : integer range 0 to 20 := 0;

    function char_to_slv(ch : character) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(character'pos(ch), 8));
    end function;

    function bcd_to_ascii(d : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(48 + to_integer(unsigned(d)), 8));
    end function;

    function render_char(
        r          : integer range 0 to 7;
        c          : integer range 0 to 20;
        gstate     : std_logic_vector(1 downto 0);
        dif_v      : std_logic_vector(1 downto 0);
        px_v       : integer;
        py_v       : integer;
        plat_v     : std_logic_vector(125 downto 0);
        fl_v       : std_logic_vector(11 downto 0);
        best_v     : std_logic_vector(11 downto 0)
    ) return std_logic_vector is
        constant MENU_L1 : string(1 to 20) := "|                  |";
        constant MENU_L2 : string(1 to 20) := "|    ICY TOWER     |";
        constant MENU_L3 : string(1 to 20) := "|                  |";
        constant MENU_L4 : string(1 to 20) := "|  1:EASY  (4 zn)  |";
        constant MENU_L5 : string(1 to 20) := "|  2:MED   (3 zn)  |";
        constant MENU_L6 : string(1 to 20) := "|  3:HARD  (2 zn)  |";
        constant MENU_L7 : string(1 to 20) := "| [SPACJA - START] |";

        constant OVER_L1 : string(1 to 20) := "|                  |";
        constant OVER_L2 : string(1 to 20) := "|    GAME OVER     |";
        constant OVER_L3 : string(1 to 20) := "|                  |";
        constant OVER_L4 : string(1 to 20) := "|   WYNIK:  000    |";
        constant OVER_L5 : string(1 to 20) := "|   REKORD: 000    |";
        constant OVER_L6 : string(1 to 20) := "|  1/2/3 - POZIOM  |";
        constant OVER_L7 : string(1 to 20) := "| [SPACJA - AGAIN] |";
    begin
        -- Row 0: "FL:000 BEST:000 DIF:1" (21 chars: cols 0..20)
        if r = 0 then
            case c is
                when 0  => return char_to_slv('F');
                when 1  => return char_to_slv('L');
                when 2  => return char_to_slv(':');
                when 3  => return bcd_to_ascii(fl_v(11 downto 8));
                when 4  => return bcd_to_ascii(fl_v(7 downto 4));
                when 5  => return bcd_to_ascii(fl_v(3 downto 0));
                when 6  => return char_to_slv(' ');
                when 7  => return char_to_slv('B');
                when 8  => return char_to_slv('E');
                when 9  => return char_to_slv('S');
                when 10 => return char_to_slv('T');
                when 11 => return char_to_slv(':');
                when 12 => return bcd_to_ascii(best_v(11 downto 8));
                when 13 => return bcd_to_ascii(best_v(7 downto 4));
                when 14 => return bcd_to_ascii(best_v(3 downto 0));
                when 15 => return char_to_slv(' ');
                when 16 => return char_to_slv('D');
                when 17 => return char_to_slv('I');
                when 18 => return char_to_slv('F');
                when 19 => return char_to_slv(':');
                when 20 => return std_logic_vector(to_unsigned(48 + to_integer(unsigned(dif_v)), 8));
                when others => return char_to_slv(' ');
            end case;
        end if;

        -- Column 20 on rows 1..6 is padding space (row 7 col 20 is never written)
        if c = 20 then
            return char_to_slv(' ');
        end if;

        if gstate = ST_MENU then
            case r is
                when 1 => return char_to_slv(MENU_L1(c + 1));
                when 2 => return char_to_slv(MENU_L2(c + 1));
                when 3 => return char_to_slv(MENU_L3(c + 1));
                when 4 =>
                    if c = 2 and dif_v = "01" then
                        return char_to_slv('>');
                    else
                        return char_to_slv(MENU_L4(c + 1));
                    end if;
                when 5 =>
                    if c = 2 and dif_v = "10" then
                        return char_to_slv('>');
                    else
                        return char_to_slv(MENU_L5(c + 1));
                    end if;
                when 6 =>
                    if c = 2 and dif_v = "11" then
                        return char_to_slv('>');
                    else
                        return char_to_slv(MENU_L6(c + 1));
                    end if;
                when 7 => return char_to_slv(MENU_L7(c + 1));
                when others => return char_to_slv(' ');
            end case;
        elsif gstate = ST_GAMEOVER then
            case r is
                when 1 => return char_to_slv(OVER_L1(c + 1));
                when 2 => return char_to_slv(OVER_L2(c + 1));
                when 3 => return char_to_slv(OVER_L3(c + 1));
                when 4 =>
                    if c = 12 then
                        return bcd_to_ascii(fl_v(11 downto 8));
                    elsif c = 13 then
                        return bcd_to_ascii(fl_v(7 downto 4));
                    elsif c = 14 then
                        return bcd_to_ascii(fl_v(3 downto 0));
                    else
                        return char_to_slv(OVER_L4(c + 1));
                    end if;
                when 5 =>
                    if c = 12 then
                        return bcd_to_ascii(best_v(11 downto 8));
                    elsif c = 13 then
                        return bcd_to_ascii(best_v(7 downto 4));
                    elsif c = 14 then
                        return bcd_to_ascii(best_v(3 downto 0));
                    else
                        return char_to_slv(OVER_L5(c + 1));
                    end if;
                when 6 => return char_to_slv(OVER_L6(c + 1));
                when 7 => return char_to_slv(OVER_L7(c + 1));
                when others => return char_to_slv(' ');
            end case;
        else
            -- ST_PLAY
            if c = 0 or c = 19 then
                return char_to_slv('|');
            elsif r = py_v and c = px_v then
                return char_to_slv('@');
            elsif plat_v((r - 1) * 18 + (c - 1)) = '1' then
                return char_to_slv('=');
            else
                return char_to_slv(' ');
            end if;
        end if;
    end function;

begin

    oled_newline <= '0';
    oled_home    <= '0';

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                draw_state  <= S_WAIT;
                ref_cnt     <= 0;
                row         <= 0;
                col         <= 0;
                oled_goto00 <= '0';
                oled_we     <= '0';
                oled_ascii  <= x"20";
            else
                case draw_state is
                    when S_WAIT =>
                        oled_goto00 <= '0';
                        oled_we     <= '0';
                        if ref_cnt = G_REFRESH_DIV - 1 then
                            ref_cnt     <= 0;
                            oled_goto00 <= '1';
                            row         <= 0;
                            col         <= 0;
                            draw_state  <= S_DRAW;
                        else
                            ref_cnt <= ref_cnt + 1;
                        end if;

                    when S_DRAW =>
                        oled_goto00 <= '0';
                        oled_we     <= '1';
                        oled_ascii  <= render_char(
                            row,
                            col,
                            game_state,
                            dif_in,
                            to_integer(unsigned(px_in)),
                            to_integer(unsigned(py_in)),
                            plat_flat,
                            fl_bcd,
                            best_bcd
                        );

                        if row = 7 and col = 19 then
                            draw_state <= S_DONE;
                        elsif col = 20 then
                            col <= 0;
                            row <= row + 1;
                        else
                            col <= col + 1;
                        end if;

                    when S_DONE =>
                        oled_goto00 <= '0';
                        oled_we     <= '0';
                        draw_state  <= S_WAIT;
                end case;
            end if;
        end if;
    end process;

end Behavioral;
