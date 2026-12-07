library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity icy_tower_tb is
end icy_tower_tb;

architecture Behavioral of icy_tower_tb is
    constant CLK_PERIOD  : time := 10 ns;
    constant HORIZ_DIV   : positive := 3;
    constant VERT_DIV    : positive := 8;
    constant REFRESH_DIV : positive := 10;

    constant KEY_A       : std_logic_vector(7 downto 0) := x"1C";
    constant KEY_D       : std_logic_vector(7 downto 0) := x"23";
    constant KEY_SPACE   : std_logic_vector(7 downto 0) := x"29";
    constant KEY_1       : std_logic_vector(7 downto 0) := x"16";
    constant KEY_2       : std_logic_vector(7 downto 0) := x"1E";
    constant KEY_3       : std_logic_vector(7 downto 0) := x"26";

    signal clk           : std_logic := '0';
    signal rst           : std_logic := '0';
    signal key_code      : std_logic_vector(7 downto 0) := (others => '0');
    signal key_e0        : std_logic := '0';
    signal key_f0        : std_logic := '0';
    signal key_rdy       : std_logic := '0';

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

    signal oled_write_cnt : integer := 0;
    signal oled_frame_cnt : integer := 0;
    signal row0_buf       : string(1 to 21) := (others => ' ');
    signal sim_done       : boolean := false;

    function count_row_ones(p : std_logic_vector(125 downto 0); r : integer) return integer is
        variable cnt : integer := 0;
    begin
        for c in 1 to 18 loop
            if p((r - 1) * 18 + (c - 1)) = '1' then
                cnt := cnt + 1;
            end if;
        end loop;
        return cnt;
    end function;

    function first_plat_col(p : std_logic_vector(125 downto 0); r : integer) return integer is
    begin
        for c in 1 to 18 loop
            if p((r - 1) * 18 + (c - 1)) = '1' then
                return c;
            end if;
        end loop;
        return 0;
    end function;

begin

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    U_GAME : entity work.icy_tower_game
        generic map (
            G_HORIZ_DIV => HORIZ_DIV,
            G_VERT_DIV  => VERT_DIV
        )
        port map (
            clk        => clk,
            rst        => rst,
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

    U_OLED : entity work.icy_tower_oled
        generic map (
            G_REFRESH_DIV => REFRESH_DIV
        )
        port map (
            clk          => clk,
            rst          => rst,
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

    -- Monitor OLED_Txt write count per frame: MUST be exactly 167 (7*21 + 20) to avoid auto-scroll
    P_OLED_MON : process(clk)
        variable wcnt : integer := 0;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                wcnt           := 0;
                oled_write_cnt <= 0;
                oled_frame_cnt <= 0;
            else
                if oled_goto00 = '1' then
                    if wcnt > 0 then
                        assert wcnt = 167
                            report "OLED frame write count mismatch! Expected 167, got " & integer'image(wcnt)
                            severity failure;
                        oled_frame_cnt <= oled_frame_cnt + 1;
                    end if;
                    wcnt := 0;
                elsif oled_we = '1' then
                    wcnt := wcnt + 1;
                    if wcnt <= 21 then
                        row0_buf(wcnt) <= character'val(to_integer(unsigned(oled_ascii)));
                    end if;
                    assert wcnt <= 167
                        report "OLED wrote 168th char (row 7 col 20) - would trigger auto-scroll!"
                        severity failure;
                end if;
                oled_write_cnt <= wcnt;
            end if;
        end if;
    end process;

    P_STIM : process
        procedure send_key(code : std_logic_vector(7 downto 0); is_break : std_logic) is
        begin
            wait until rising_edge(clk);
            key_code <= code;
            key_e0   <= '0';
            key_f0   <= is_break;
            key_rdy  <= '1';
            wait until rising_edge(clk);
            key_rdy  <= '0';
        end procedure;

        procedure tap_key(code : std_logic_vector(7 downto 0)) is
        begin
            send_key(code, '0');
            send_key(code, '1');
        end procedure;

        procedure steer_to_x(target_x : integer) is
            variable guard : integer := 0;
        begin
            if to_integer(unsigned(px_val)) < target_x then
                send_key(KEY_D, '0');
                while to_integer(unsigned(px_val)) < target_x and guard < 200 loop
                    wait until rising_edge(clk);
                    guard := guard + 1;
                end loop;
                send_key(KEY_D, '1');
            elsif to_integer(unsigned(px_val)) > target_x then
                send_key(KEY_A, '0');
                while to_integer(unsigned(px_val)) > target_x and guard < 200 loop
                    wait until rising_edge(clk);
                    guard := guard + 1;
                end loop;
                send_key(KEY_A, '1');
            end if;
        end procedure;

        variable target_col : integer;
        variable empty_col  : integer;
        variable max_px     : integer;
    begin
        -- 1. Hardware reset via PB0
        rst <= '1';
        for i in 1 to 5 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait until rising_edge(clk);

        assert game_state = "00" report "Expected ST_MENU after reset" severity failure;
        assert dif_val = "01" report "Expected default DIF=1 after reset" severity failure;

        -- Let one OLED frame finish in ST_MENU and verify row 0 format
        for i in 1 to 210 loop
            wait until rising_edge(clk);
        end loop;
        assert row0_buf = "FL:000 BEST:000 DIF:1"
            report "Unexpected OLED row 0 in MENU: '" & row0_buf & "'"
            severity failure;

        -- 2. Test difficulty selection 1/2/3 in MENU
        tap_key(KEY_3);
        wait until rising_edge(clk);
        assert dif_val = "11" report "Expected DIF=3 after pressing 3" severity failure;
        tap_key(KEY_2);
        wait until rising_edge(clk);
        assert dif_val = "10" report "Expected DIF=2 after pressing 2" severity failure;

        -- 3. Start game with SPACE on DIF=2 (platform width = 3)
        tap_key(KEY_SPACE);
        wait until rising_edge(clk);
        assert game_state = "01" report "Expected ST_PLAY after pressing SPACE" severity failure;
        assert count_row_ones(plat_flat, 7) = 18 report "Expected full starting floor on row 7" severity failure;
        assert count_row_ones(plat_flat, 5) = 3 report "Expected width=3 platform on row 5 for DIF=2" severity failure;
        assert count_row_ones(plat_flat, 3) = 3 report "Expected width=3 platform on row 3 for DIF=2" severity failure;
        assert count_row_ones(plat_flat, 1) = 3 report "Expected width=3 platform on row 1 for DIF=2" severity failure;

        -- Verify pressing 1/3 during ST_PLAY is ignored
        tap_key(KEY_3);
        wait until rising_edge(clk);
        assert dif_val = "10" report "DIF must NOT change during ST_PLAY" severity failure;

        -- 4. Test wall bounce (+1 row jump height): walk to left wall (px=1), jump while holding A
        steer_to_x(1);
        assert to_integer(unsigned(px_val)) = 1 report "Expected player at left wall px=1" severity failure;
        send_key(KEY_A, '0');
        tap_key(KEY_SPACE);
        max_px := 1;
        for i in 1 to 15 loop
            wait until rising_edge(clk);
            if to_integer(unsigned(px_val)) > max_px then
                max_px := to_integer(unsigned(px_val));
            end if;
        end loop;
        send_key(KEY_A, '1');
        for i in 1 to 30 loop
            wait until rising_edge(clk);
        end loop;
        -- Normal jump from py=6 reaches py=3 (no scroll). Wall bounce (+1 row) reaches py=2 -> scrolls row 7!
        assert max_px >= 3
            report "Expected wall bounce to kick player right from left wall"
            severity failure;
        assert count_row_ones(plat_flat, 7) < 18
            report "Expected +1 row wall bounce from py=6 to trigger camera scroll"
            severity failure;

        -- 5. Reset cleanly and test climbing + scrolling + FL/BEST increment + GAME OVER
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait until rising_edge(clk);

        -- Select DIF=1 (width 4) and start
        tap_key(KEY_1);
        tap_key(KEY_SPACE);
        wait until rising_edge(clk);
        assert count_row_ones(plat_flat, 5) = 4 report "Expected width=4 platform for DIF=1" severity failure;

        -- Climb 3 platforms in sequence: jump FIRST, then steer in mid-air to target platform
        for step in 1 to 3 loop
            if to_integer(unsigned(py_val)) = 6 then
                target_col := first_plat_col(plat_flat, 5) + 1;
            else
                target_col := first_plat_col(plat_flat, 3) + 1;
            end if;
            assert target_col > 1 report "Expected a reachable platform above player" severity failure;

            tap_key(KEY_SPACE);
            steer_to_x(target_col);
            for i in 1 to 45 loop
                wait until rising_edge(clk);
            end loop;
        end loop;

        assert unsigned(fl_bcd) >= to_unsigned(2, 12)
            report "Expected FL >= 2 after climbing platforms"
            severity failure;
        assert best_bcd = fl_bcd
            report "Expected BEST to track FL"
            severity failure;
        assert count_row_ones(plat_flat, 7) < 18
            report "Expected starting floor to have scrolled off row 7"
            severity failure;

        -- 6. Walk off into empty space so player falls past row 7 -> ST_GAMEOVER
        empty_col := 1;
        for c in 1 to 18 loop
            if plat_flat((7 - 1) * 18 + (c - 1)) = '0' and
               plat_flat((6 - 1) * 18 + (c - 1)) = '0' and
               plat_flat((5 - 1) * 18 + (c - 1)) = '0' then
                empty_col := c;
                exit;
            end if;
        end loop;
        steer_to_x(empty_col);
        for i in 1 to 80 loop
            wait until rising_edge(clk);
            if game_state = "10" then
                exit;
            end if;
        end loop;
        assert game_state = "10" report "Expected ST_GAMEOVER after falling below row 7" severity failure;

        -- 7. Start a new game on DIF=3 and verify shared BEST is preserved while FL resets to 0
        tap_key(KEY_3);
        wait until rising_edge(clk);
        assert dif_val = "11" report "Expected DIF=3 selectable in ST_GAMEOVER" severity failure;
        tap_key(KEY_SPACE);
        wait until rising_edge(clk);
        assert game_state = "01" report "Expected ST_PLAY on restart" severity failure;
        assert fl_bcd = x"000" report "Expected FL reset to 000 on new game" severity failure;
        assert unsigned(best_bcd) >= to_unsigned(2, 12)
            report "Expected shared BEST preserved across games"
            severity failure;
        assert count_row_ones(plat_flat, 5) = 2 report "Expected width=2 platform for DIF=3" severity failure;

        -- Allow a second full 167-char OLED frame to complete after the mid-test reset
        for i in 1 to 200 loop
            wait until rising_edge(clk);
        end loop;

        assert oled_frame_cnt >= 2
            report "Expected multiple verified 167-char OLED frames before final reset"
            severity failure;

        -- 8. Hardware reset PB0 clears BEST and returns to ST_MENU
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait until rising_edge(clk);
        assert best_bcd = x"000" report "Expected BEST cleared on PB0 reset" severity failure;
        assert game_state = "00" report "Expected ST_MENU on PB0 reset" severity failure;

        report "ALL ICY TOWER TESTS PASSED!" severity note;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
