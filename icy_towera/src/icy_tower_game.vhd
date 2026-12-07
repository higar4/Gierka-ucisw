library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity icy_tower_game is
    generic (
        G_HORIZ_DIV : positive := 8000000;
        G_VERT_DIV  : positive := 14000000
    );
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        key_code   : in  std_logic_vector(7 downto 0);
        key_e0     : in  std_logic;
        key_f0     : in  std_logic;
        key_rdy    : in  std_logic;
        game_state : out std_logic_vector(1 downto 0);
        dif_out    : out std_logic_vector(1 downto 0);
        px_out     : out std_logic_vector(4 downto 0);
        py_out     : out std_logic_vector(2 downto 0);
        plat_flat  : out std_logic_vector(125 downto 0);
        fl_bcd     : out std_logic_vector(11 downto 0);
        best_bcd   : out std_logic_vector(11 downto 0)
    );
end icy_tower_game;

architecture Behavioral of icy_tower_game is
    constant ST_MENU     : std_logic_vector(1 downto 0) := "00";
    constant ST_PLAY     : std_logic_vector(1 downto 0) := "01";
    constant ST_GAMEOVER : std_logic_vector(1 downto 0) := "10";

    constant KEY_A       : std_logic_vector(7 downto 0) := x"1C";
    constant KEY_D       : std_logic_vector(7 downto 0) := x"23";
    constant KEY_SPACE   : std_logic_vector(7 downto 0) := x"29";
    constant KEY_1       : std_logic_vector(7 downto 0) := x"16";
    constant KEY_2       : std_logic_vector(7 downto 0) := x"1E";
    constant KEY_3       : std_logic_vector(7 downto 0) := x"26";
    constant KEY_NUM_1   : std_logic_vector(7 downto 0) := x"69";
    constant KEY_NUM_2   : std_logic_vector(7 downto 0) := x"72";
    constant KEY_NUM_3   : std_logic_vector(7 downto 0) := x"7A";

    type t_plat_grid is array (1 to 7) of std_logic_vector(1 to 18);

    signal state_reg    : std_logic_vector(1 downto 0) := ST_MENU;
    signal dif_reg      : integer range 1 to 3 := 1;
    signal plat_grid    : t_plat_grid := (others => (others => '0'));
    signal last_plat_x  : integer range 1 to 17 := 7;
    signal row_toggle   : std_logic := '0';

    signal px           : integer range 1 to 18 := 9;
    signal py           : integer range 1 to 7  := 6;
    signal jump_rem     : integer range 0 to 5  := 0;
    signal wall_bounced : std_logic := '0';
    signal bounce_dir   : std_logic := '0';
    signal bounce_steps : integer range 0 to 3  := 0;

    signal abs_row      : unsigned(11 downto 0) := (others => '0');
    signal max_floor    : unsigned(10 downto 0) := (others => '0');

    signal fl_h         : unsigned(3 downto 0) := (others => '0');
    signal fl_t         : unsigned(3 downto 0) := (others => '0');
    signal fl_o         : unsigned(3 downto 0) := (others => '0');
    signal best_h       : unsigned(3 downto 0) := (others => '0');
    signal best_t       : unsigned(3 downto 0) := (others => '0');
    signal best_o       : unsigned(3 downto 0) := (others => '0');

    signal key_a_held   : std_logic := '0';
    signal key_d_held   : std_logic := '0';
    signal space_held   : std_logic := '0';
    signal space_req    : std_logic := '0';

    signal horiz_cnt    : integer range 0 to G_HORIZ_DIV := 0;
    signal vert_cnt     : integer range 0 to G_VERT_DIV  := 0;

    signal lfsr         : std_logic_vector(15 downto 0) := x"ACE1";

    function is_on_ground(
        g : t_plat_grid;
        x : integer;
        y : integer
    ) return boolean is
    begin
        if y < 7 then
            return g(y + 1)(x) = '1';
        else
            return false;
        end if;
    end function;

    function plat_width(d : integer range 1 to 3) return integer is
    begin
        if d = 1 then
            return 4;
        elsif d = 2 then
            return 3;
        else
            return 2;
        end if;
    end function;

    function make_plat_row(x_start : integer; width : integer) return std_logic_vector is
        variable row_v : std_logic_vector(1 to 18) := (others => '0');
    begin
        for c in 1 to 18 loop
            if c >= x_start and c < (x_start + width) then
                row_v(c) := '1';
            end if;
        end loop;
        return row_v;
    end function;

    function next_plat_x(
        prev_x : integer;
        width  : integer;
        rnd    : std_logic_vector(3 downto 0)
    ) return integer is
        variable max_x : integer;
        variable step  : integer;
        variable cand  : integer;
    begin
        max_x := 19 - width;
        step  := 2 + to_integer(unsigned(rnd(1 downto 0)));
        if rnd(3) = '1' then
            cand := prev_x + step;
            if cand > max_x then
                cand := prev_x - step;
            end if;
        else
            cand := prev_x - step;
            if cand < 1 then
                cand := prev_x + step;
            end if;
        end if;
        if cand < 1 then
            cand := 1;
        elsif cand > max_x then
            cand := max_x;
        end if;
        return cand;
    end function;

begin

    process(clk)
        variable v_px           : integer range 1 to 18;
        variable v_py           : integer range 1 to 7;
        variable v_jump_rem     : integer range 0 to 5;
        variable v_wall_bounced : std_logic;
        variable v_bounce_dir   : std_logic;
        variable v_bounce_steps : integer range 0 to 3;
        variable v_abs_row      : unsigned(11 downto 0);
        variable v_on_ground    : boolean;
        variable v_horiz_tick   : boolean;
        variable v_vert_tick    : boolean;
        variable v_space_pulse  : boolean;
        variable v_width        : integer;
        variable v_x1           : integer;
        variable v_x2           : integer;
        variable v_x3           : integer;
        variable v_next_x       : integer;
        variable v_cur_floor    : unsigned(10 downto 0);
        variable v_fl_h         : unsigned(3 downto 0);
        variable v_fl_t         : unsigned(3 downto 0);
        variable v_fl_o         : unsigned(3 downto 0);
        variable v_fl_all       : unsigned(11 downto 0);
        variable v_best_all     : unsigned(11 downto 0);
        variable v_lfsr_fb      : std_logic;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state_reg    <= ST_MENU;
                dif_reg      <= 1;
                plat_grid    <= (others => (others => '0'));
                last_plat_x  <= 7;
                row_toggle   <= '0';
                px           <= 9;
                py           <= 6;
                jump_rem     <= 0;
                wall_bounced <= '0';
                bounce_dir   <= '0';
                bounce_steps <= 0;
                abs_row      <= (others => '0');
                max_floor    <= (others => '0');
                fl_h         <= (others => '0');
                fl_t         <= (others => '0');
                fl_o         <= (others => '0');
                best_h       <= (others => '0');
                best_t       <= (others => '0');
                best_o       <= (others => '0');
                key_a_held   <= '0';
                key_d_held   <= '0';
                space_held   <= '0';
                space_req    <= '0';
                horiz_cnt    <= 0;
                vert_cnt     <= 0;
                lfsr         <= x"ACE1";
            else
                -- Free-running 16-bit LFSR
                v_lfsr_fb := lfsr(15) xor lfsr(13) xor lfsr(12) xor lfsr(10);
                lfsr <= lfsr(14 downto 0) & v_lfsr_fb;

                -- PS/2 key event decoding
                v_space_pulse := false;
                if key_rdy = '1' and key_e0 = '0' then
                    case key_code is
                        when KEY_A =>
                            key_a_held <= not key_f0;
                        when KEY_D =>
                            key_d_held <= not key_f0;
                        when KEY_SPACE =>
                            if key_f0 = '0' then
                                if space_held = '0' then
                                    v_space_pulse := true;
                                end if;
                                space_held <= '1';
                            else
                                space_held <= '0';
                            end if;
                        when KEY_1 | KEY_NUM_1 =>
                            if key_f0 = '0' and state_reg /= ST_PLAY then
                                dif_reg <= 1;
                            end if;
                        when KEY_2 | KEY_NUM_2 =>
                            if key_f0 = '0' and state_reg /= ST_PLAY then
                                dif_reg <= 2;
                            end if;
                        when KEY_3 | KEY_NUM_3 =>
                            if key_f0 = '0' and state_reg /= ST_PLAY then
                                dif_reg <= 3;
                            end if;
                        when others =>
                            null;
                    end case;
                end if;

                case state_reg is
                    when ST_MENU | ST_GAMEOVER =>
                        space_req <= '0';
                        if v_space_pulse then
                            v_width := plat_width(dif_reg);
                            v_x1    := next_plat_x(8, v_width, lfsr(3 downto 0));
                            v_x2    := next_plat_x(v_x1, v_width, lfsr(7 downto 4));
                            v_x3    := next_plat_x(v_x2, v_width, lfsr(11 downto 8));

                            plat_grid(7) <= (others => '1');
                            plat_grid(6) <= (others => '0');
                            plat_grid(5) <= make_plat_row(v_x1, v_width);
                            plat_grid(4) <= (others => '0');
                            plat_grid(3) <= make_plat_row(v_x2, v_width);
                            plat_grid(2) <= (others => '0');
                            plat_grid(1) <= make_plat_row(v_x3, v_width);

                            last_plat_x  <= v_x3;
                            row_toggle   <= '0';
                            px           <= 9;
                            py           <= 6;
                            jump_rem     <= 0;
                            wall_bounced <= '0';
                            bounce_dir   <= '0';
                            bounce_steps <= 0;
                            abs_row      <= (others => '0');
                            max_floor    <= (others => '0');
                            fl_h         <= (others => '0');
                            fl_t         <= (others => '0');
                            fl_o         <= (others => '0');
                            horiz_cnt    <= 0;
                            vert_cnt     <= 0;
                            state_reg    <= ST_PLAY;
                        end if;

                    when ST_PLAY =>
                        v_px           := px;
                        v_py           := py;
                        v_jump_rem     := jump_rem;
                        v_wall_bounced := wall_bounced;
                        v_bounce_dir   := bounce_dir;
                        v_bounce_steps := bounce_steps;
                        v_abs_row      := abs_row;

                        if v_space_pulse then
                            space_req <= '1';
                        end if;

                        -- Tick generators
                        v_horiz_tick := false;
                        if horiz_cnt = G_HORIZ_DIV - 1 then
                            horiz_cnt    <= 0;
                            v_horiz_tick := true;
                        else
                            horiz_cnt <= horiz_cnt + 1;
                        end if;

                        v_vert_tick := false;
                        if vert_cnt = G_VERT_DIV - 1 then
                            vert_cnt    <= 0;
                            v_vert_tick := true;
                        else
                            vert_cnt <= vert_cnt + 1;
                        end if;

                        -- 1. Camera scroll (only when player climbs high; no time-based auto-scroll)
                        if v_py <= 2 then
                            plat_grid(7) <= plat_grid(6);
                            plat_grid(6) <= plat_grid(5);
                            plat_grid(5) <= plat_grid(4);
                            plat_grid(4) <= plat_grid(3);
                            plat_grid(3) <= plat_grid(2);
                            plat_grid(2) <= plat_grid(1);

                            if row_toggle = '0' then
                                plat_grid(1) <= (others => '0');
                                row_toggle   <= '1';
                            else
                                v_width      := plat_width(dif_reg);
                                v_next_x     := next_plat_x(last_plat_x, v_width, lfsr(3 downto 0));
                                plat_grid(1) <= make_plat_row(v_next_x, v_width);
                                last_plat_x  <= v_next_x;
                                row_toggle   <= '0';
                            end if;

                            v_py := v_py + 1;
                        else
                            -- Check ground contact before movement
                            v_on_ground := is_on_ground(plat_grid, v_px, v_py);

                            -- Immediate jump start when SPACE requested on ground
                            if (space_req = '1' or v_space_pulse) and v_on_ground and v_jump_rem = 0 then
                                if v_py > 1 then
                                    v_py := v_py - 1;
                                end if;
                                v_abs_row      := v_abs_row + 1;
                                v_jump_rem     := 2;
                                v_wall_bounced := '0';
                                space_req      <= '0';
                                vert_cnt       <= 0;
                                v_vert_tick    := false;
                                v_on_ground    := false;
                            end if;

                            -- 2. Horizontal movement and wall bounce (+1 row jump height)
                            if v_horiz_tick then
                                v_on_ground := is_on_ground(plat_grid, v_px, v_py);
                                if v_bounce_steps > 0 then
                                    if v_bounce_dir = '1' then
                                        if v_px < 18 then
                                            v_px := v_px + 1;
                                        end if;
                                    else
                                        if v_px > 1 then
                                            v_px := v_px - 1;
                                        end if;
                                    end if;
                                    v_bounce_steps := v_bounce_steps - 1;
                                elsif key_a_held = '1' and key_d_held = '0' then
                                    if v_px > 1 then
                                        v_px := v_px - 1;
                                    elsif (not v_on_ground or v_jump_rem > 0) and v_wall_bounced = '0' then
                                        v_px           := 2;
                                        v_bounce_dir   := '1';
                                        v_bounce_steps := 2;
                                        if v_jump_rem < 5 then
                                            v_jump_rem := v_jump_rem + 1;
                                        end if;
                                        v_wall_bounced := '1';
                                    end if;
                                elsif key_d_held = '1' and key_a_held = '0' then
                                    if v_px < 18 then
                                        v_px := v_px + 1;
                                    elsif (not v_on_ground or v_jump_rem > 0) and v_wall_bounced = '0' then
                                        v_px           := 17;
                                        v_bounce_dir   := '0';
                                        v_bounce_steps := 2;
                                        if v_jump_rem < 5 then
                                            v_jump_rem := v_jump_rem + 1;
                                        end if;
                                        v_wall_bounced := '1';
                                    end if;
                                end if;
                            end if;

                            -- 3. Vertical movement (rising passes through platforms; falling lands on them)
                            if v_vert_tick then
                                if v_jump_rem > 0 then
                                    space_req <= '0';
                                    if v_py > 1 then
                                        v_py := v_py - 1;
                                    end if;
                                    v_abs_row  := v_abs_row + 1;
                                    v_jump_rem := v_jump_rem - 1;
                                else
                                    v_on_ground := is_on_ground(plat_grid, v_px, v_py);
                                    if v_on_ground then
                                        v_wall_bounced := '0';
                                    else
                                        space_req <= '0';
                                        if v_py < 7 then
                                            v_py := v_py + 1;
                                            if v_abs_row > 0 then
                                                v_abs_row := v_abs_row - 1;
                                            end if;
                                        else
                                            state_reg <= ST_GAMEOVER;
                                            space_req <= '0';
                                        end if;
                                    end if;
                                end if;
                            end if;

                            -- 4. Floor score and BEST update when standing safely on a platform
                            v_on_ground := is_on_ground(plat_grid, v_px, v_py);
                            if v_on_ground and v_jump_rem = 0 then
                                v_wall_bounced := '0';
                                v_cur_floor    := v_abs_row(11 downto 1);
                                if v_cur_floor > max_floor then
                                    max_floor <= max_floor + 1;

                                    v_fl_h := fl_h;
                                    v_fl_t := fl_t;
                                    v_fl_o := fl_o;
                                    if not (v_fl_h = 9 and v_fl_t = 9 and v_fl_o = 9) then
                                        if v_fl_o = 9 then
                                            v_fl_o := (others => '0');
                                            if v_fl_t = 9 then
                                                v_fl_t := (others => '0');
                                                v_fl_h := v_fl_h + 1;
                                            else
                                                v_fl_t := v_fl_t + 1;
                                            end if;
                                        else
                                            v_fl_o := v_fl_o + 1;
                                        end if;
                                    end if;

                                    fl_h <= v_fl_h;
                                    fl_t <= v_fl_t;
                                    fl_o <= v_fl_o;

                                    v_fl_all   := v_fl_h & v_fl_t & v_fl_o;
                                    v_best_all := best_h & best_t & best_o;
                                    if v_fl_all > v_best_all then
                                        best_h <= v_fl_h;
                                        best_t <= v_fl_t;
                                        best_o <= v_fl_o;
                                    end if;
                                end if;
                            end if;
                        end if;

                        px           <= v_px;
                        py           <= v_py;
                        jump_rem     <= v_jump_rem;
                        wall_bounced <= v_wall_bounced;
                        bounce_dir   <= v_bounce_dir;
                        bounce_steps <= v_bounce_steps;
                        abs_row      <= v_abs_row;

                    when others =>
                        state_reg <= ST_MENU;
                end case;
            end if;
        end if;
    end process;

    game_state <= state_reg;
    dif_out    <= std_logic_vector(to_unsigned(dif_reg, 2));
    px_out     <= std_logic_vector(to_unsigned(px, 5));
    py_out     <= std_logic_vector(to_unsigned(py, 3));
    fl_bcd     <= std_logic_vector(fl_h) & std_logic_vector(fl_t) & std_logic_vector(fl_o);
    best_bcd   <= std_logic_vector(best_h) & std_logic_vector(best_t) & std_logic_vector(best_o);

    GEN_PLAT_ROWS : for r in 1 to 7 generate
        GEN_PLAT_COLS : for c in 1 to 18 generate
            plat_flat((r - 1) * 18 + (c - 1)) <= plat_grid(r)(c);
        end generate;
    end generate;

end Behavioral;
