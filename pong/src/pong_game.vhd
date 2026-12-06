library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity pong_game is
    generic (
        G_PADDLE_DIV : positive := 8500000;
        G_BALL_DIV_1 : positive := 16000000;
        G_BALL_DIV_2 : positive := 11000000;
        G_BALL_DIV_3 : positive := 7500000;
        G_SERVE_DIV  : positive := 70000000;
        G_FLASH_DIV  : positive := 15000000;
        G_BLINK_DIV  : positive := 25000000
    );
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        key_code   : in  std_logic_vector(7 downto 0);
        key_e0     : in  std_logic;
        key_f0     : in  std_logic;
        key_rdy    : in  std_logic;
        game_state : out std_logic_vector(1 downto 0);
        spd_out    : out std_logic_vector(1 downto 0);
        p1_y_out   : out std_logic_vector(2 downto 0);
        p2_y_out   : out std_logic_vector(2 downto 0);
        bx_out     : out std_logic_vector(4 downto 0);
        by_out     : out std_logic_vector(2 downto 0);
        p1_score   : out std_logic_vector(2 downto 0);
        p2_score   : out std_logic_vector(2 downto 0);
        winner_out : out std_logic;
        leds_out   : out std_logic_vector(7 downto 0);
        rgb0_out   : out std_logic_vector(2 downto 0);
        rgb1_out   : out std_logic_vector(2 downto 0);
        rgb2_out   : out std_logic_vector(2 downto 0);
        rgb3_out   : out std_logic_vector(2 downto 0)
    );
end pong_game;

architecture Behavioral of pong_game is
    constant ST_MENU     : std_logic_vector(1 downto 0) := "00";
    constant ST_SERVE    : std_logic_vector(1 downto 0) := "01";
    constant ST_PLAY     : std_logic_vector(1 downto 0) := "10";
    constant ST_WIN      : std_logic_vector(1 downto 0) := "11";

    -- PS/2 Set 2 scan codes
    constant KEY_W       : std_logic_vector(7 downto 0) := x"1D";
    constant KEY_S       : std_logic_vector(7 downto 0) := x"1B";
    constant KEY_UP      : std_logic_vector(7 downto 0) := x"75"; -- E0 = '1'
    constant KEY_DOWN    : std_logic_vector(7 downto 0) := x"72"; -- E0 = '1'
    constant KEY_SPACE   : std_logic_vector(7 downto 0) := x"29";
    constant KEY_1       : std_logic_vector(7 downto 0) := x"16";
    constant KEY_2       : std_logic_vector(7 downto 0) := x"1E";
    constant KEY_3       : std_logic_vector(7 downto 0) := x"26";

    -- RGB colors: PL_LEDRGB*(2 downto 0) = (B, G, R)
    constant RGB_OFF     : std_logic_vector(2 downto 0) := "000";
    constant RGB_RED     : std_logic_vector(2 downto 0) := "001";
    constant RGB_GREEN   : std_logic_vector(2 downto 0) := "010";
    constant RGB_YELLOW  : std_logic_vector(2 downto 0) := "011";
    constant RGB_CYAN    : std_logic_vector(2 downto 0) := "110";

    signal state_reg     : std_logic_vector(1 downto 0) := ST_MENU;
    signal spd_reg       : integer range 1 to 3 := 1;
    signal p1_y          : integer range 1 to 6 := 3;
    signal p2_y          : integer range 1 to 6 := 3;
    signal bx            : integer range 0 to 19 := 10;
    signal by            : integer range 1 to 7  := 4;
    signal vx            : std_logic := '1'; -- '0' = left, '1' = right
    signal vy            : integer range -1 to 1 := 1;

    signal score1        : integer range 0 to 5 := 0;
    signal score2        : integer range 0 to 5 := 0;
    signal last_scorer   : std_logic := '0'; -- '0' = P1, '1' = P2
    signal winner_reg    : std_logic := '0'; -- '0' = P1, '1' = P2
    signal rally_hits    : integer range 0 to 16 := 0;

    signal key_w_held    : std_logic := '0';
    signal key_s_held    : std_logic := '0';
    signal key_up_held   : std_logic := '0';
    signal key_dn_held   : std_logic := '0';
    signal space_held    : std_logic := '0';

    signal paddle_cnt    : integer range 0 to G_PADDLE_DIV := 0;
    signal ball_cnt      : integer range 0 to G_BALL_DIV_1 := 0;
    signal serve_cnt     : integer range 0 to G_SERVE_DIV  := 0;
    signal flash_cnt     : integer range 0 to G_FLASH_DIV  := 0;
    signal flash_side    : std_logic := '0'; -- '0' = P1, '1' = P2
    signal blink_cnt     : integer range 0 to G_BLINK_DIV  := 0;
    signal blink_flag    : std_logic := '0';

    signal lfsr          : std_logic_vector(7 downto 0) := x"5A";

    function calc_ball_period(
        spd  : integer range 1 to 3;
        hits : integer range 0 to 16
    ) return integer is
        variable base_p : integer;
        variable step_p : integer;
        variable red_p  : integer;
        variable res_p  : integer;
    begin
        if spd = 1 then
            base_p := G_BALL_DIV_1;
        elsif spd = 2 then
            base_p := G_BALL_DIV_2;
        else
            base_p := G_BALL_DIV_3;
        end if;

        step_p := base_p / 16;
        red_p  := (hits / 2) * step_p;
        if red_p > (base_p / 2) then
            red_p := base_p / 2;
        end if;
        res_p := base_p - red_p;
        if res_p < 2 then
            res_p := 2;
        end if;
        return res_p;
    end function;

    function ball_x_to_led(x : integer range 0 to 19) return std_logic_vector is
    begin
        if x <= 2 then
            return "10000000";
        elsif x <= 4 then
            return "01000000";
        elsif x <= 7 then
            return "00100000";
        elsif x <= 9 then
            return "00010000";
        elsif x <= 12 then
            return "00001000";
        elsif x <= 14 then
            return "00000100";
        elsif x <= 16 then
            return "00000010";
        else
            return "00000001";
        end if;
    end function;

begin

    process(clk)
        variable v_space_pulse : boolean;
        variable v_next_y      : integer range 1 to 7;
        variable v_next_vy     : integer range -1 to 1;
        variable v_period      : integer;
        variable v_lfsr_fb     : std_logic;
        variable v_hit_p1      : boolean;
        variable v_hit_p2      : boolean;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state_reg   <= ST_MENU;
                spd_reg     <= 1;
                p1_y        <= 3;
                p2_y        <= 3;
                bx          <= 10;
                by          <= 4;
                vx          <= '1';
                vy          <= 1;
                score1      <= 0;
                score2      <= 0;
                last_scorer <= '0';
                winner_reg  <= '0';
                rally_hits  <= 0;
                key_w_held  <= '0';
                key_s_held  <= '0';
                key_up_held <= '0';
                key_dn_held <= '0';
                space_held  <= '0';
                paddle_cnt  <= 0;
                ball_cnt    <= 0;
                serve_cnt   <= 0;
                flash_cnt   <= 0;
                flash_side  <= '0';
                blink_cnt   <= 0;
                blink_flag  <= '0';
                lfsr        <= x"5A";
            else
                -- Free-running LFSR for serve vertical direction variety
                v_lfsr_fb := lfsr(7) xor lfsr(5) xor lfsr(4) xor lfsr(3);
                lfsr <= lfsr(6 downto 0) & v_lfsr_fb;

                -- Blink timer for win animation
                if blink_cnt = G_BLINK_DIV - 1 then
                    blink_cnt  <= 0;
                    blink_flag <= not blink_flag;
                else
                    blink_cnt <= blink_cnt + 1;
                end if;

                -- Hit flash countdown
                if flash_cnt > 0 then
                    flash_cnt <= flash_cnt - 1;
                end if;

                -- PS/2 key event decoding
                v_space_pulse := false;
                if key_rdy = '1' then
                    if key_e0 = '0' then
                        case key_code is
                            when KEY_W =>
                                key_w_held <= not key_f0;
                            when KEY_S =>
                                key_s_held <= not key_f0;
                            when KEY_SPACE =>
                                if key_f0 = '0' then
                                    if space_held = '0' then
                                        v_space_pulse := true;
                                    end if;
                                    space_held <= '1';
                                else
                                    space_held <= '0';
                                end if;
                            when KEY_1 =>
                                if key_f0 = '0' and (state_reg = ST_MENU or state_reg = ST_WIN) then
                                    spd_reg <= 1;
                                end if;
                            when KEY_2 =>
                                if key_f0 = '0' and (state_reg = ST_MENU or state_reg = ST_WIN) then
                                    spd_reg <= 2;
                                end if;
                            when KEY_3 =>
                                if key_f0 = '0' and (state_reg = ST_MENU or state_reg = ST_WIN) then
                                    spd_reg <= 3;
                                end if;
                            when others =>
                                null;
                        end case;
                    else
                        -- Extended keys (E0 = '1'): Up / Down arrows for Player 2
                        case key_code is
                            when KEY_UP =>
                                key_up_held <= not key_f0;
                            when KEY_DOWN =>
                                key_dn_held <= not key_f0;
                            when others =>
                                null;
                        end case;
                    end if;
                end if;

                -- Paddle movement (active in ST_PLAY and ST_SERVE)
                if state_reg = ST_PLAY or state_reg = ST_SERVE then
                    if paddle_cnt = G_PADDLE_DIV - 1 then
                        paddle_cnt <= 0;
                        if key_w_held = '1' and key_s_held = '0' and p1_y > 1 then
                            p1_y <= p1_y - 1;
                        elsif key_s_held = '1' and key_w_held = '0' and p1_y < 6 then
                            p1_y <= p1_y + 1;
                        end if;

                        if key_up_held = '1' and key_dn_held = '0' and p2_y > 1 then
                            p2_y <= p2_y - 1;
                        elsif key_dn_held = '1' and key_up_held = '0' and p2_y < 6 then
                            p2_y <= p2_y + 1;
                        end if;
                    else
                        paddle_cnt <= paddle_cnt + 1;
                    end if;
                end if;

                case state_reg is
                    when ST_MENU | ST_WIN =>
                        if v_space_pulse then
                            score1      <= 0;
                            score2      <= 0;
                            p1_y        <= 3;
                            p2_y        <= 3;
                            bx          <= 10;
                            by          <= 4;
                            vx          <= lfsr(0);
                            if lfsr(1) = '1' then
                                vy <= 1;
                            else
                                vy <= -1;
                            end if;
                            rally_hits  <= 0;
                            paddle_cnt  <= 0;
                            ball_cnt    <= 0;
                            serve_cnt   <= 0;
                            flash_cnt   <= 0;
                            state_reg   <= ST_PLAY;
                        end if;

                    when ST_SERVE =>
                        if serve_cnt = G_SERVE_DIV - 1 then
                            serve_cnt  <= 0;
                            bx         <= 10;
                            by         <= 4;
                            -- Serve toward the player who just conceded
                            if last_scorer = '0' then
                                vx <= '1';
                            else
                                vx <= '0';
                            end if;
                            if lfsr(0) = '1' then
                                vy <= 1;
                            else
                                vy <= -1;
                            end if;
                            rally_hits <= 0;
                            ball_cnt   <= 0;
                            state_reg  <= ST_PLAY;
                        else
                            serve_cnt <= serve_cnt + 1;
                        end if;

                    when ST_PLAY =>
                        v_period := calc_ball_period(spd_reg, rally_hits);
                        if ball_cnt >= v_period - 1 then
                            ball_cnt <= 0;

                            -- Vertical wall reflection
                            if by = 1 and vy = -1 then
                                v_next_vy := 1;
                                v_next_y  := 2;
                            elsif by = 7 and vy = 1 then
                                v_next_vy := -1;
                                v_next_y  := 6;
                            else
                                v_next_vy := vy;
                                v_next_y  := by + vy;
                            end if;

                            if vx = '0' then
                                -- Moving left toward Player 1 (col 0)
                                if bx = 1 then
                                    v_hit_p1 := (v_next_y = p1_y) or (v_next_y = p1_y + 1) or
                                                (by = p1_y) or (by = p1_y + 1);
                                    if v_hit_p1 then
                                        vx <= '1';
                                        bx <= 2;
                                        by <= v_next_y;
                                        if v_next_y = 1 then
                                            vy <= 1;
                                        elsif v_next_y = 7 then
                                            vy <= -1;
                                        elsif v_next_y <= p1_y then
                                            vy <= -1;
                                        else
                                            vy <= 1;
                                        end if;
                                        if rally_hits < 16 then
                                            rally_hits <= rally_hits + 1;
                                        end if;
                                        flash_side <= '0';
                                        flash_cnt  <= G_FLASH_DIV;
                                    else
                                        bx          <= 0;
                                        by          <= v_next_y;
                                        last_scorer <= '1';
                                        if score2 = 4 then
                                            score2     <= 5;
                                            winner_reg <= '1';
                                            state_reg  <= ST_WIN;
                                        else
                                            score2    <= score2 + 1;
                                            serve_cnt <= 0;
                                            state_reg <= ST_SERVE;
                                        end if;
                                    end if;
                                elsif bx > 1 then
                                    bx <= bx - 1;
                                    by <= v_next_y;
                                    vy <= v_next_vy;
                                end if;
                            else
                                -- Moving right toward Player 2 (col 19)
                                if bx = 18 then
                                    v_hit_p2 := (v_next_y = p2_y) or (v_next_y = p2_y + 1) or
                                                (by = p2_y) or (by = p2_y + 1);
                                    if v_hit_p2 then
                                        vx <= '0';
                                        bx <= 17;
                                        by <= v_next_y;
                                        if v_next_y = 1 then
                                            vy <= 1;
                                        elsif v_next_y = 7 then
                                            vy <= -1;
                                        elsif v_next_y <= p2_y then
                                            vy <= -1;
                                        else
                                            vy <= 1;
                                        end if;
                                        if rally_hits < 16 then
                                            rally_hits <= rally_hits + 1;
                                        end if;
                                        flash_side <= '1';
                                        flash_cnt  <= G_FLASH_DIV;
                                    else
                                        bx          <= 19;
                                        by          <= v_next_y;
                                        last_scorer <= '0';
                                        if score1 = 4 then
                                            score1     <= 5;
                                            winner_reg <= '0';
                                            state_reg  <= ST_WIN;
                                        else
                                            score1    <= score1 + 1;
                                            serve_cnt <= 0;
                                            state_reg <= ST_SERVE;
                                        end if;
                                    end if;
                                elsif bx < 18 then
                                    bx <= bx + 1;
                                    by <= v_next_y;
                                    vy <= v_next_vy;
                                end if;
                            end if;
                        else
                            ball_cnt <= ball_cnt + 1;
                        end if;

                    when others =>
                        state_reg <= ST_MENU;
                end case;
            end if;
        end if;
    end process;

    -- LED and RGB visual feedback
    process(state_reg, spd_reg, bx, flash_cnt, flash_side, last_scorer, winner_reg, blink_flag)
    begin
        leds_out <= (others => '0');
        rgb0_out <= RGB_OFF;
        rgb1_out <= RGB_OFF;
        rgb2_out <= RGB_OFF;
        rgb3_out <= RGB_OFF;

        case state_reg is
            when ST_MENU =>
                if spd_reg = 1 then
                    leds_out <= "00000011";
                    rgb0_out <= RGB_GREEN;
                    rgb1_out <= RGB_GREEN;
                    rgb2_out <= RGB_GREEN;
                    rgb3_out <= RGB_GREEN;
                elsif spd_reg = 2 then
                    leds_out <= "00011111";
                    rgb0_out <= RGB_YELLOW;
                    rgb1_out <= RGB_YELLOW;
                    rgb2_out <= RGB_YELLOW;
                    rgb3_out <= RGB_YELLOW;
                else
                    leds_out <= "11111111";
                    rgb0_out <= RGB_RED;
                    rgb1_out <= RGB_RED;
                    rgb2_out <= RGB_RED;
                    rgb3_out <= RGB_RED;
                end if;

            when ST_PLAY =>
                leds_out <= ball_x_to_led(bx);
                if flash_cnt > 0 then
                    if flash_side = '0' then
                        rgb3_out <= RGB_GREEN;
                        rgb2_out <= RGB_GREEN;
                    else
                        rgb1_out <= RGB_GREEN;
                        rgb0_out <= RGB_GREEN;
                    end if;
                end if;

            when ST_SERVE =>
                if last_scorer = '0' then
                    leds_out <= "11110000";
                    rgb3_out <= RGB_GREEN;
                    rgb2_out <= RGB_GREEN;
                    rgb1_out <= RGB_RED;
                    rgb0_out <= RGB_RED;
                else
                    leds_out <= "00001111";
                    rgb3_out <= RGB_RED;
                    rgb2_out <= RGB_RED;
                    rgb1_out <= RGB_GREEN;
                    rgb0_out <= RGB_GREEN;
                end if;

            when ST_WIN =>
                if blink_flag = '1' then
                    if winner_reg = '0' then
                        leds_out <= "11110000";
                        rgb3_out <= RGB_CYAN;
                        rgb2_out <= RGB_GREEN;
                        rgb1_out <= RGB_RED;
                        rgb0_out <= RGB_RED;
                    else
                        leds_out <= "00001111";
                        rgb3_out <= RGB_RED;
                        rgb2_out <= RGB_RED;
                        rgb1_out <= RGB_GREEN;
                        rgb0_out <= RGB_CYAN;
                    end if;
                else
                    leds_out <= (others => '0');
                end if;

            when others =>
                null;
        end case;
    end process;

    game_state <= state_reg;
    spd_out    <= std_logic_vector(to_unsigned(spd_reg, 2));
    p1_y_out   <= std_logic_vector(to_unsigned(p1_y, 3));
    p2_y_out   <= std_logic_vector(to_unsigned(p2_y, 3));
    bx_out     <= std_logic_vector(to_unsigned(bx, 5));
    by_out     <= std_logic_vector(to_unsigned(by, 3));
    p1_score   <= std_logic_vector(to_unsigned(score1, 3));
    p2_score   <= std_logic_vector(to_unsigned(score2, 3));
    winner_out <= winner_reg;

end Behavioral;
