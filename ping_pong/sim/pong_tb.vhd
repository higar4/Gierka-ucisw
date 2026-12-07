library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pong_tb is
end pong_tb;

architecture Behavioral of pong_tb is
    constant CLK_PERIOD  : time := 10 ns;
    constant PADDLE_DIV  : positive := 4;
    constant BALL_DIV_1  : positive := 32;
    constant BALL_DIV_2  : positive := 24;
    constant BALL_DIV_3  : positive := 16;
    constant SERVE_DIV   : positive := 12;
    constant FLASH_DIV   : positive := 10;
    constant BLINK_DIV   : positive := 8;
    constant REFRESH_DIV : positive := 10;

    constant KEY_W       : std_logic_vector(7 downto 0) := x"1D";
    constant KEY_S       : std_logic_vector(7 downto 0) := x"1B";
    constant KEY_UP      : std_logic_vector(7 downto 0) := x"75";
    constant KEY_DOWN    : std_logic_vector(7 downto 0) := x"72";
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
    signal spd_val       : std_logic_vector(1 downto 0);
    signal p1_y_val      : std_logic_vector(2 downto 0);
    signal p2_y_val      : std_logic_vector(2 downto 0);
    signal bx_val        : std_logic_vector(4 downto 0);
    signal by_val        : std_logic_vector(2 downto 0);
    signal p1_score      : std_logic_vector(2 downto 0);
    signal p2_score      : std_logic_vector(2 downto 0);
    signal winner_val    : std_logic;
    signal leds_val      : std_logic_vector(7 downto 0);
    signal rgb0_val      : std_logic_vector(2 downto 0);
    signal rgb1_val      : std_logic_vector(2 downto 0);
    signal rgb2_val      : std_logic_vector(2 downto 0);
    signal rgb3_val      : std_logic_vector(2 downto 0);

    signal oled_goto00   : std_logic;
    signal oled_newline  : std_logic;
    signal oled_home     : std_logic;
    signal oled_we       : std_logic;
    signal oled_ascii    : std_logic_vector(7 downto 0);

    signal oled_frame_cnt : integer := 0;
    signal row0_buf       : string(1 to 21) := (others => ' ');
    signal sim_done       : boolean := false;

begin

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    U_GAME : entity work.pong_game
        generic map (
            G_PADDLE_DIV => PADDLE_DIV,
            G_BALL_DIV_1 => BALL_DIV_1,
            G_BALL_DIV_2 => BALL_DIV_2,
            G_BALL_DIV_3 => BALL_DIV_3,
            G_SERVE_DIV  => SERVE_DIV,
            G_FLASH_DIV  => FLASH_DIV,
            G_BLINK_DIV  => BLINK_DIV
        )
        port map (
            clk        => clk,
            rst        => rst,
            key_code   => key_code,
            key_e0     => key_e0,
            key_f0     => key_f0,
            key_rdy    => key_rdy,
            game_state => game_state,
            spd_out    => spd_val,
            p1_y_out   => p1_y_val,
            p2_y_out   => p2_y_val,
            bx_out     => bx_val,
            by_out     => by_val,
            p1_score   => p1_score,
            p2_score   => p2_score,
            winner_out => winner_val,
            leds_out   => leds_val,
            rgb0_out   => rgb0_val,
            rgb1_out   => rgb1_val,
            rgb2_out   => rgb2_val,
            rgb3_out   => rgb3_val
        );

    U_OLED : entity work.pong_oled
        generic map (
            G_REFRESH_DIV => REFRESH_DIV
        )
        port map (
            clk          => clk,
            rst          => rst,
            game_state   => game_state,
            spd_in       => spd_val,
            p1_y_in      => p1_y_val,
            p2_y_in      => p2_y_val,
            bx_in        => bx_val,
            by_in        => by_val,
            p1_score     => p1_score,
            p2_score     => p2_score,
            winner_in    => winner_val,
            oled_goto00  => oled_goto00,
            oled_newline => oled_newline,
            oled_home    => oled_home,
            oled_we      => oled_we,
            oled_ascii   => oled_ascii
        );

    -- Monitor OLED_Txt write count per frame (must be exactly 167 to avoid auto-scroll)
    P_OLED_MON : process(clk)
        variable wcnt : integer := 0;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                wcnt           := 0;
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
                        report "OLED wrote 168th char - would trigger auto-scroll!"
                        severity failure;
                end if;
            end if;
        end if;
    end process;

    P_STIM : process
        procedure send_key(code : std_logic_vector(7 downto 0); is_e0 : std_logic; is_f0 : std_logic) is
        begin
            wait until rising_edge(clk);
            key_code <= code;
            key_e0   <= is_e0;
            key_f0   <= is_f0;
            key_rdy  <= '1';
            wait until rising_edge(clk);
            key_rdy  <= '0';
        end procedure;

        procedure tap_key(code : std_logic_vector(7 downto 0); is_e0 : std_logic) is
        begin
            send_key(code, is_e0, '0');
            send_key(code, is_e0, '1');
        end procedure;

        variable saw_flash : boolean := false;
        variable guard     : integer := 0;
    begin
        -- 1. Reset via PB0
        rst <= '1';
        for i in 1 to 5 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait until rising_edge(clk);

        assert game_state = "00" report "Expected ST_MENU after reset" severity failure;
        assert spd_val = "01" report "Expected default SPD=1" severity failure;
        assert rgb0_val = "010" report "Expected green RGB for SPD=1 in MENU" severity failure;
        assert leds_val = "00000011" report "Expected 2 LEDs for SPD=1 in MENU" severity failure;

        -- Verify OLED MENU row 0
        for i in 1 to 210 loop
            wait until rising_edge(clk);
        end loop;
        assert row0_buf = "P1:0  PONG  S:1  P2:0"
            report "Unexpected OLED row 0: '" & row0_buf & "'"
            severity failure;

        -- 2. Select speed 2 (yellow) and 3 (red)
        tap_key(KEY_2, '0');
        wait until rising_edge(clk);
        assert spd_val = "10" and rgb0_val = "011" report "Expected SPD=2 / yellow RGB" severity failure;

        tap_key(KEY_3, '0');
        wait until rising_edge(clk);
        assert spd_val = "11" and rgb0_val = "001" and leds_val = "11111111"
            report "Expected SPD=3 / red RGB / 8 LEDs" severity failure;

        -- 3. Start match with SPACE
        tap_key(KEY_SPACE, '0');
        wait until rising_edge(clk);
        assert game_state = "10" report "Expected ST_PLAY after SPACE" severity failure;

        -- Verify speed cannot be changed mid-match
        tap_key(KEY_1, '0');
        wait until rising_edge(clk);
        assert spd_val = "11" report "SPD must NOT change during ST_PLAY" severity failure;

        -- 4. Test simultaneous paddle movement: P1 up (W) and P2 down (E0 Arrow Down)
        send_key(KEY_W, '0', '0');
        send_key(KEY_DOWN, '1', '0');
        for i in 1 to 14 loop
            wait until rising_edge(clk);
        end loop;
        send_key(KEY_W, '0', '1');
        send_key(KEY_DOWN, '1', '1');
        assert to_integer(unsigned(p1_y_val)) < 3 report "Expected P1 paddle moved up with W" severity failure;
        assert to_integer(unsigned(p2_y_val)) > 3 report "Expected P2 paddle moved down with Arrow Down" severity failure;

        -- Move P1 down with S and P2 up with E0 Arrow Up
        send_key(KEY_S, '0', '0');
        send_key(KEY_UP, '1', '0');
        for i in 1 to 14 loop
            wait until rising_edge(clk);
        end loop;
        send_key(KEY_S, '0', '1');
        send_key(KEY_UP, '1', '1');

        -- 5. Play full match to 5 points: P1 tracks ball with W/S, P2 stays at top so P1 wins 5-0 (or scores points)
        -- First park P2 at row 1
        send_key(KEY_UP, '1', '0');
        for i in 1 to 30 loop
            wait until rising_edge(clk);
        end loop;
        send_key(KEY_UP, '1', '1');

        guard := 0;
        while game_state /= "11" and guard < 6000 loop
            -- Auto-track P1 paddle to follow ball vertically
            if to_integer(unsigned(p1_y_val)) > to_integer(unsigned(by_val)) then
                send_key(KEY_W, '0', '0');
                for k in 1 to PADDLE_DIV loop
                    wait until rising_edge(clk);
                end loop;
                send_key(KEY_W, '0', '1');
            elsif to_integer(unsigned(p1_y_val)) + 1 < to_integer(unsigned(by_val)) then
                send_key(KEY_S, '0', '0');
                for k in 1 to PADDLE_DIV loop
                    wait until rising_edge(clk);
                end loop;
                send_key(KEY_S, '0', '1');
            else
                wait until rising_edge(clk);
            end if;

            if rgb3_val = "010" or rgb0_val = "010" then
                saw_flash := true;
            end if;
            guard := guard + 1;
        end loop;

        assert game_state = "11" report "Expected ST_WIN after reaching 5 points" severity failure;
        assert p1_score = "101" or p2_score = "101" report "Expected winning score = 5" severity failure;
        assert saw_flash report "Expected green RGB flash on hit/score" severity failure;
        assert oled_frame_cnt >= 5 report "Expected multiple verified 167-char OLED frames" severity failure;

        -- 6. Verify speed can be changed in ST_WIN and SPACE starts a fresh match
        tap_key(KEY_1, '0');
        wait until rising_edge(clk);
        assert spd_val = "01" report "Expected SPD=1 selectable in ST_WIN" severity failure;
        tap_key(KEY_SPACE, '0');
        wait until rising_edge(clk);
        assert game_state = "10" and p1_score = "000" and p2_score = "000"
            report "Expected fresh match after SPACE in ST_WIN" severity failure;

        -- 7. Hardware reset PB0 returns to ST_MENU
        rst <= '1';
        for i in 1 to 3 loop
            wait until rising_edge(clk);
        end loop;
        rst <= '0';
        wait until rising_edge(clk);
        assert game_state = "00" report "Expected ST_MENU after PB0 reset" severity failure;

        report "ALL PONG 2D TESTS PASSED!" severity note;
        sim_done <= true;
        wait;
    end process;

end Behavioral;
