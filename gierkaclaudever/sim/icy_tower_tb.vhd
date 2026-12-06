-- Testbench logiki gry (male dzielniki czasu zamiast 110/140 ms)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.icy_tower_pkg.all;

entity icy_tower_tb is
end icy_tower_tb;

architecture sim of icy_tower_tb is

    constant H : integer := 20;   -- G_HORIZ_DIV
    constant V : integer := 30;   -- G_VERT_DIV
    constant T : time := 10 ns;   -- 100 MHz

    signal clk      : std_logic := '0';
    signal rst      : std_logic := '1';
    signal key_code : std_logic_vector(7 downto 0) := x"00";
    signal f0       : std_logic := '0';
    signal key_rdy  : std_logic := '0';

    signal state : state_t;
    signal px    : integer range 1 to 18;
    signal py    : integer range 1 to 7;
    signal grid  : grid_t;
    signal fl, best : bcd3_t;
    signal dif   : integer range 1 to 3;

begin

    clk <= not clk after T/2;

    UUT : entity work.icy_tower_game
        generic map (G_HORIZ_DIV => H, G_VERT_DIV => V)
        port map (clk, rst, key_code, f0, key_rdy, state, px, py, grid, fl, best, dif);

    process
        -- zdarzenie z klawiatury (rel = '1' -> puszczenie klawisza)
        procedure key(code : std_logic_vector(7 downto 0); rel : std_logic) is
        begin
            wait until rising_edge(clk);
            key_code <= code; f0 <= rel; key_rdy <= '1';
            wait until rising_edge(clk);
            key_rdy <= '0';
        end procedure;
    begin
        wait for 5*T;
        rst <= '0';
        wait for 5*T;
        assert state = ST_MENU and dif = 1 report "BLAD: stan po resecie" severity error;

        -- wybor trudnosci 2
        key(x"1E", '0'); key(x"1E", '1');
        wait for 2*T;
        assert dif = 2 report "BLAD: wybor DIF=2" severity error;

        -- start
        key(x"29", '0'); key(x"29", '1');
        wait for 2*T;
        assert state = ST_PLAY and px = 9 and py = 6 report "BLAD: start gry" severity error;
        assert grid(5) = make_row(7, 3) report "BLAD: platforma 3-znakowa" severity error;

        -- trzymanie A przez jeden takt poziomy -> px = 8
        key(x"1C", '0');
        wait for H*T;
        key(x"1C", '1');
        wait for 2*T;
        assert px = 8 report "BLAD: ruch w lewo" severity error;

        -- klawisz 1 w trakcie gry ma byc ignorowany
        key(x"16", '0'); key(x"16", '1');
        wait for 2*T;
        assert dif = 2 report "BLAD: zmiana DIF w trakcie gry" severity error;

        -- skok na platforme w wierszu 5 -> gracz stoi w wierszu 4
        key(x"29", '0'); key(x"29", '1');
        wait for 3*V*T;
        assert py < 6 report "BLAD: brak wznoszenia" severity error;
        wait for 5*V*T;
        assert py = 4 report "BLAD: ladowanie na platformie" severity error;

        -- reset PB0
        rst <= '1';
        wait for 3*T;
        rst <= '0';
        wait for 2*T;
        assert state = ST_MENU and dif = 1 and best = x"000" report "BLAD: reset" severity error;

        report "Koniec symulacji" severity note;
        wait;
    end process;

end sim;
