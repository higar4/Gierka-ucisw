-- Logika gry Icy Tower: klawiatura, fizyka, platformy, punkty
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.icy_tower_pkg.all;

entity icy_tower_game is
    generic (
        G_HORIZ_DIV : integer := 11_000_000;  -- ruch poziomy co 110 ms
        G_VERT_DIV  : integer := 14_000_000   -- fizyka pionowa co 140 ms
    );
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        key_code : in  std_logic_vector(7 downto 0);
        f0       : in  std_logic;
        key_rdy  : in  std_logic;
        state    : out state_t;
        px       : out integer range 1 to 18;
        py       : out integer range 1 to 7;
        grid     : out grid_t;
        fl       : out bcd3_t;
        best     : out bcd3_t;
        dif      : out integer range 1 to 3
    );
end icy_tower_game;

architecture Behavioral of icy_tower_game is

    -- klawiatura
    signal a_held, d_held : std_logic := '0';
    signal space_p        : std_logic := '0';
    signal dif_p          : integer range 0 to 3 := 0;

    -- dzielniki czasu
    signal hcnt   : integer range 0 to G_HORIZ_DIV-1 := 0;
    signal vcnt   : integer range 0 to G_VERT_DIV-1 := 0;
    signal h_tick : std_logic := '0';
    signal v_tick : std_logic := '0';

    signal lfsr : std_logic_vector(15 downto 0) := x"ACE1";

    -- stan gry
    signal st        : state_t := ST_MENU;
    signal x         : integer range 1 to 18 := 9;
    signal y         : integer range 1 to 7 := 6;
    signal g         : grid_t := (others => (others => '0'));
    signal fl_r      : bcd3_t := (others => '0');
    signal best_r    : bcd3_t := (others => '0');
    signal dif_r     : integer range 1 to 3 := 1;
    signal jump_rem  : integer range 0 to 4 := 0;
    signal bounced   : std_logic := '0';  -- wall_bounced
    signal bounce_n  : integer range 0 to 2 := 0;
    signal bounce_r  : std_logic := '0';  -- kierunek odbicia: '1' = w prawo
    signal row_tog   : std_logic := '0';
    signal last_x    : integer range 1 to 18 := 6;
    signal on_ground : std_logic;

begin

    -- dekoder klawiatury
    process(clk)
    begin
        if rising_edge(clk) then
            space_p <= '0';
            dif_p   <= 0;
            if rst = '1' then
                a_held <= '0';
                d_held <= '0';
            elsif key_rdy = '1' then
                case key_code is
                    when x"1C" => a_held <= not f0;           -- A
                    when x"23" => d_held <= not f0;           -- D
                    when x"29" => space_p <= not f0;          -- spacja
                    when x"16" | x"69" => if f0 = '0' then dif_p <= 1; end if;
                    when x"1E" | x"72" => if f0 = '0' then dif_p <= 2; end if;
                    when x"26" | x"7A" => if f0 = '0' then dif_p <= 3; end if;
                    when others => null;
                end case;
            end if;
        end if;
    end process;

    -- takty ruchu poziomego i pionowego + LFSR (x^16+x^14+x^13+x^11+1)
    process(clk)
    begin
        if rising_edge(clk) then
            lfsr <= lfsr(14 downto 0) & (lfsr(15) xor lfsr(13) xor lfsr(12) xor lfsr(10));
            h_tick <= '0';
            v_tick <= '0';
            if hcnt = G_HORIZ_DIV-1 then hcnt <= 0; h_tick <= '1'; else hcnt <= hcnt + 1; end if;
            if vcnt = G_VERT_DIV-1  then vcnt <= 0; v_tick <= '1'; else vcnt <= vcnt + 1; end if;
        end if;
    end process;

    -- czy pod graczem jest platforma
    on_ground <= '1' when y < 7 and g(y+1)(x) = '1' else '0';

    -- glowna maszyna stanow
    process(clk)
        variable w   : integer range 2 to 4;
        variable r   : integer range 0 to 15;
        variable nx  : integer range -10 to 30;
        variable nfl : bcd3_t;
        variable jr  : integer range 0 to 4;
    begin
        if rising_edge(clk) then
            w := 5 - dif_r;
            if rst = '1' then
                st     <= ST_MENU;
                dif_r  <= 1;
                fl_r   <= (others => '0');
                best_r <= (others => '0');
            else
                case st is

                when ST_MENU | ST_GAMEOVER =>
                    if dif_p /= 0 then
                        dif_r <= dif_p;
                    elsif space_p = '1' then
                        -- nowa gra: podloga w wierszu 7, platformy w 5, 3, 1
                        g(1) <= make_row(6, w);
                        g(2) <= (others => '0');
                        g(3) <= make_row(11, w);
                        g(4) <= (others => '0');
                        g(5) <= make_row(7, w);
                        g(6) <= (others => '0');
                        g(7) <= (others => '1');
                        last_x   <= 6;
                        x        <= 9;
                        y        <= 6;
                        jump_rem <= 0;
                        bounced  <= '0';
                        bounce_n <= 0;
                        row_tog  <= '0';
                        fl_r     <= (others => '0');
                        st       <= ST_PLAY;
                    end if;

                when ST_PLAY =>
                    jr := jump_rem;
                    if v_tick = '1' then
                        if jr > 0 then
                            -- wznoszenie (przez platformy)
                            jr := jr - 1;
                            if y > 2 then
                                y <= y - 1;
                            else
                                -- scroll: swiat zjezdza o 1 wiersz w dol
                                for i in 7 downto 2 loop
                                    g(i) <= g(i-1);
                                end loop;
                                if row_tog = '1' then
                                    -- nowa platforma w zasiegu poprzedniej (-6..+6)
                                    r := to_integer(unsigned(lfsr(3 downto 0)));
                                    if r > 12 then r := r - 13; end if;
                                    nx := last_x + r - 6;
                                    if nx < 1 then nx := 1; end if;
                                    if nx > 19 - w then nx := 19 - w; end if;
                                    g(1)   <= make_row(nx, w);
                                    last_x <= nx;
                                    nfl := bcd_inc(fl_r);
                                    fl_r <= nfl;
                                    if unsigned(nfl) > unsigned(best_r) then
                                        best_r <= nfl;
                                    end if;
                                else
                                    g(1) <= (others => '0');
                                end if;
                                row_tog <= not row_tog;
                            end if;
                        elsif on_ground = '1' then
                            bounced <= '0';
                        elsif y = 7 then
                            st <= ST_GAMEOVER;      -- wypadl z ekranu
                        else
                            y <= y + 1;             -- grawitacja
                        end if;
                    end if;

                    if h_tick = '1' then
                        if bounce_n > 0 then
                            -- ped po odbiciu od sciany
                            bounce_n <= bounce_n - 1;
                            if bounce_r = '1' and x < 18 then x <= x + 1; end if;
                            if bounce_r = '0' and x > 1  then x <= x - 1; end if;
                        elsif a_held = '1' and d_held = '0' then
                            if x > 1 then
                                x <= x - 1;
                            elsif on_ground = '0' and bounced = '0' then
                                x <= 2; bounce_r <= '1'; bounce_n <= 2;
                                if jr < 4 then jr := jr + 1; end if;
                                bounced <= '1';
                            end if;
                        elsif d_held = '1' and a_held = '0' then
                            if x < 18 then
                                x <= x + 1;
                            elsif on_ground = '0' and bounced = '0' then
                                x <= 17; bounce_r <= '0'; bounce_n <= 2;
                                if jr < 4 then jr := jr + 1; end if;
                                bounced <= '1';
                            end if;
                        end if;
                    end if;

                    if space_p = '1' and on_ground = '1' and jr = 0 then
                        jr := 3;                    -- skok
                        bounced <= '0';
                    end if;
                    jump_rem <= jr;

                end case;
            end if;
        end if;
    end process;

    state <= st;
    px    <= x;
    py    <= y;
    grid  <= g;
    fl    <= fl_r;
    best  <= best_r;
    dif   <= dif_r;

end Behavioral;
