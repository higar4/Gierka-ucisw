-- Typy i funkcje wspolne dla gry Icy Tower (UCISW1, Lab 6)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

package icy_tower_pkg is

    type state_t is (ST_MENU, ST_PLAY, ST_GAMEOVER);

    -- plansza: wiersze 1..7, kolumny 1..18 ('1' = platforma)
    subtype row_t is std_logic_vector(1 to 18);
    type grid_t is array (1 to 7) of row_t;

    subtype bcd3_t is std_logic_vector(11 downto 0);  -- 3 cyfry BCD

    function make_row(x : integer; w : integer) return row_t;
    function bcd_inc(v : bcd3_t) return bcd3_t;

end package;

package body icy_tower_pkg is

    -- wiersz z platforma o szerokosci w zaczynajaca sie w kolumnie x
    function make_row(x : integer; w : integer) return row_t is
        variable r : row_t := (others => '0');
    begin
        for c in 1 to 18 loop
            if c >= x and c < x + w then
                r(c) := '1';
            end if;
        end loop;
        return r;
    end function;

    -- +1 dla liczby 3-cyfrowej BCD
    function bcd_inc(v : bcd3_t) return bcd3_t is
        variable r : bcd3_t := v;
    begin
        if r(3 downto 0) /= "1001" then
            r(3 downto 0) := std_logic_vector(unsigned(r(3 downto 0)) + 1);
        else
            r(3 downto 0) := "0000";
            if r(7 downto 4) /= "1001" then
                r(7 downto 4) := std_logic_vector(unsigned(r(7 downto 4)) + 1);
            else
                r(7 downto 4) := "0000";
                if r(11 downto 8) /= "1001" then
                    r(11 downto 8) := std_logic_vector(unsigned(r(11 downto 8)) + 1);
                else
                    r(11 downto 8) := "0000";
                end if;
            end if;
        end if;
        return r;
    end function;

end package body;
