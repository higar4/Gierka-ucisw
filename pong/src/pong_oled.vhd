library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pong_oled is
    generic (
        G_REFRESH_DIV : positive := 2000000
    );
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        game_state   : in  std_logic_vector(1 downto 0);
        spd_in       : in  std_logic_vector(1 downto 0);
        p1_y_in      : in  std_logic_vector(2 downto 0);
        p2_y_in      : in  std_logic_vector(2 downto 0);
        bx_in        : in  std_logic_vector(4 downto 0);
        by_in        : in  std_logic_vector(2 downto 0);
        p1_score     : in  std_logic_vector(2 downto 0);
        p2_score     : in  std_logic_vector(2 downto 0);
        winner_in    : in  std_logic;
        oled_goto00  : out std_logic;
        oled_newline : out std_logic;
        oled_home    : out std_logic;
        oled_we      : out std_logic;
        oled_ascii   : out std_logic_vector(7 downto 0)
    );
end pong_oled;

architecture Behavioral of pong_oled is
    constant ST_MENU  : std_logic_vector(1 downto 0) := "00";
    constant ST_SERVE : std_logic_vector(1 downto 0) := "01";
    constant ST_PLAY  : std_logic_vector(1 downto 0) := "10";
    constant ST_WIN   : std_logic_vector(1 downto 0) := "11";

    type t_draw_state is (S_WAIT, S_DRAW, S_DONE);
    signal draw_state : t_draw_state := S_WAIT;
    signal ref_cnt    : integer range 0 to G_REFRESH_DIV := 0;
    signal row        : integer range 0 to 7  := 0;
    signal col        : integer range 0 to 20 := 0;

    function char_to_slv(ch : character) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(character'pos(ch), 8));
    end function;

    function digit_to_ascii(d : integer) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(48 + d, 8));
    end function;

    function render_char(
        r      : integer range 0 to 7;
        c      : integer range 0 to 20;
        gstate : std_logic_vector(1 downto 0);
        spd_v  : integer;
        p1y_v  : integer;
        p2y_v  : integer;
        bx_v   : integer;
        by_v   : integer;
        s1_v   : integer;
        s2_v   : integer;
        win_v  : std_logic
    ) return std_logic_vector is
        constant MENU_L1 : string(1 to 20) := "    PING-PONG 2D    ";
        constant MENU_L2 : string(1 to 20) := " P1:W/S   P2:UP/DN  ";
        constant MENU_L3 : string(1 to 20) := "  1:SLOW   (WOLNA)  ";
        constant MENU_L4 : string(1 to 20) := "  2:MED   (SREDNIA) ";
        constant MENU_L5 : string(1 to 20) := "  3:FAST  (SZYBKA)  ";
        constant MENU_L6 : string(1 to 20) := "    DO 5 PUNKTOW    ";
        constant MENU_L7 : string(1 to 20) := "  [SPACJA - START]  ";

        constant WIN_L1  : string(1 to 20) := "                    ";
        constant WIN_L2  : string(1 to 20) := "   GRACZ 1 WYGRAL!  ";
        constant WIN_L3  : string(1 to 20) := "                    ";
        constant WIN_L4  : string(1 to 20) := "    WYNIK: 0 : 0    ";
        constant WIN_L5  : string(1 to 20) := "                    ";
        constant WIN_L6  : string(1 to 20) := "  1/2/3 - PREDKOSC  ";
        constant WIN_L7  : string(1 to 20) := "  [SPACJA - AGAIN]  ";
    begin
        -- Row 0: "P1:0  PONG  S:1  P2:0" (exact 21 chars: cols 0..20)
        if r = 0 then
            case c is
                when 0  => return char_to_slv('P');
                when 1  => return char_to_slv('1');
                when 2  => return char_to_slv(':');
                when 3  => return digit_to_ascii(s1_v);
                when 4  => return char_to_slv(' ');
                when 5  => return char_to_slv(' ');
                when 6  => return char_to_slv('P');
                when 7  => return char_to_slv('O');
                when 8  => return char_to_slv('N');
                when 9  => return char_to_slv('G');
                when 10 => return char_to_slv(' ');
                when 11 => return char_to_slv(' ');
                when 12 => return char_to_slv('S');
                when 13 => return char_to_slv(':');
                when 14 => return digit_to_ascii(spd_v);
                when 15 => return char_to_slv(' ');
                when 16 => return char_to_slv(' ');
                when 17 => return char_to_slv('P');
                when 18 => return char_to_slv('2');
                when 19 => return char_to_slv(':');
                when 20 => return digit_to_ascii(s2_v);
                when others => return char_to_slv(' ');
            end case;
        end if;

        if c = 20 then
            return char_to_slv(' ');
        end if;

        if gstate = ST_MENU then
            case r is
                when 1 => return char_to_slv(MENU_L1(c + 1));
                when 2 => return char_to_slv(MENU_L2(c + 1));
                when 3 =>
                    if c = 1 and spd_v = 1 then
                        return char_to_slv('>');
                    else
                        return char_to_slv(MENU_L3(c + 1));
                    end if;
                when 4 =>
                    if c = 1 and spd_v = 2 then
                        return char_to_slv('>');
                    else
                        return char_to_slv(MENU_L4(c + 1));
                    end if;
                when 5 =>
                    if c = 1 and spd_v = 3 then
                        return char_to_slv('>');
                    else
                        return char_to_slv(MENU_L5(c + 1));
                    end if;
                when 6 => return char_to_slv(MENU_L6(c + 1));
                when 7 => return char_to_slv(MENU_L7(c + 1));
                when others => return char_to_slv(' ');
            end case;
        elsif gstate = ST_WIN then
            case r is
                when 1 => return char_to_slv(WIN_L1(c + 1));
                when 2 =>
                    if c = 9 then
                        if win_v = '0' then
                            return char_to_slv('1');
                        else
                            return char_to_slv('2');
                        end if;
                    else
                        return char_to_slv(WIN_L2(c + 1));
                    end if;
                when 3 => return char_to_slv(WIN_L3(c + 1));
                when 4 =>
                    if c = 11 then
                        return digit_to_ascii(s1_v);
                    elsif c = 15 then
                        return digit_to_ascii(s2_v);
                    else
                        return char_to_slv(WIN_L4(c + 1));
                    end if;
                when 5 => return char_to_slv(WIN_L5(c + 1));
                when 6 => return char_to_slv(WIN_L6(c + 1));
                when 7 => return char_to_slv(WIN_L7(c + 1));
                when others => return char_to_slv(' ');
            end case;
        else
            -- ST_PLAY and ST_SERVE: 7x20 court (rows 1..7, cols 0..19)
            if c = 0 then
                if r = p1y_v or r = p1y_v + 1 then
                    return char_to_slv('|');
                elsif r = by_v and c = bx_v then
                    return char_to_slv('o');
                else
                    return char_to_slv(' ');
                end if;
            elsif c = 19 then
                if r = p2y_v or r = p2y_v + 1 then
                    return char_to_slv('|');
                elsif r = by_v and c = bx_v then
                    return char_to_slv('o');
                else
                    return char_to_slv(' ');
                end if;
            elsif r = by_v and c = bx_v then
                return char_to_slv('o');
            elsif c = 10 then
                return char_to_slv(':');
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
                            to_integer(unsigned(spd_in)),
                            to_integer(unsigned(p1_y_in)),
                            to_integer(unsigned(p2_y_in)),
                            to_integer(unsigned(bx_in)),
                            to_integer(unsigned(by_in)),
                            to_integer(unsigned(p1_score)),
                            to_integer(unsigned(p2_score)),
                            winner_in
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
