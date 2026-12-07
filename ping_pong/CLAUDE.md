# UCISW 1 - Laboratorium 6: Ping-Pong 2D dla 2 graczy (AUP-ZU3)

Specyfikacja gry **Ping-Pong 2D (Pong)** na płytkę RealDigital AUP-ZU3 (`xczu3eg-sfvc784-2-e`) + przystawkę `ZU3-Expansion`.
Pliki `CLAUDE.md` oraz `AGENTS.md` w tym katalogu zawierają tę samą specyfikację.

---

## 1. Platforma sprzętowa i peryferia

- **Zegar:** 100 MHz LVDS (`CLK_100MHz_P` = `D7`, `CLK_100MHz_N` = `D6`, `IBUFDS` + `BUFG`).
- **Sterowanie:** klawiatura PS/2 na porcie A (`PS2A_Clk` = `AB9`, `PS2A_Data` = `AB10`, moduł `PS2_Kbd.vhd`) + przycisk reset `PL_USER_PB[0]` (`AB6`, `LVCMOS12`).
- **Wyświetlacz:** OLED 2.4" 8×21 znaków (`OLED_SCL` = `AE12`, `OLED_SDA` = `AF12`, moduł `OLED_Txt.vhd`).
  - **Ochrona przed auto-scrollem `OLED_Txt`:** zapisywać dokładnie 167 znaków na klatkę (wiersze 0-6 po 21 znaków + wiersz 7 kolumny 0-19; **nie zapisywać kolumny 20 w wierszu 7**).
- **Sygnalizacja LED i RGB:**
  - 8 białych diod `PL_USER_LED(7 downto 0)` (`LVCMOS12`).
  - 4 diody RGB `PL_LEDRGB0..3(2 downto 0)` (`LVCMOS12`), kolejność bitów `(2 downto 0) = (B, G, R)`.

---

## 2. Zasady gry „Ping-Pong 2D”

1. **Cel gry:** Dwóch graczy odbija piłkę `o` swoimi 2-znakowymi paletkami `|` na boisku 2D (7 wierszy × 20 kolumn). Mecz toczy się **do 5 punktów** (`P1 = 5` lub `P2 = 5`).
2. **Sterowanie (PS/2 Set 2 + Reset `PB0`):**
   - **Gracz 1 (lewa paletka, kol. 0):** `W` (`x"1D"`, `E0='0'`) = góra, `S` (`x"1B"`, `E0='0'`) = dół.
   - **Gracz 2 (prawa paletka, kol. 19):** strzałka w górę `↑` (`x"75"`, `E0='1'`) = góra, strzałka w dół `↓` (`x"72"`, `E0='1'`) = dół.
   - **Wybór prędkości (tylko przed meczem w `ST_MENU` / `ST_WIN`):** `1` (`x"16"`, `E0='0'`) = wolna, `2` (`x"1E"`, `E0='0'`) = średnia, `3` (`x"26"`, `E0='0'`) = szybka.
   - **Start / kolejny mecz:** `SPACJA` (`x"29"`, `E0='0'`).
   - **Reset układu:** `PL_USER_PB(0)` (powrót do `ST_MENU`, zerowanie wyniku, `SPD = 1`).
3. **Układ ekranu OLED (8 × 21 znaków):**
   - Wiersz 0 (21 znaków): `P1:0  PONG  S:1  P2:0`
   - Wiersze 1-7 (kolumny 0-19):
     - `ST_MENU`: tytuł, wybór prędkości `1:SLOW`, `2:MED`, `3:FAST` ze wskaźnikiem `>`, opis klawiszy `P1:W/S  P2:UP/DN`, `[SPACJA - START]`.
     - `ST_PLAY` / `ST_SERVE`: lewa paletka `|` (kol. 0), prawa paletka `|` (kol. 19), siatka `:` (kol. 10), piłka `o`.
     - `ST_WIN`: komunikat `P1 WYGRAL!` lub `P2 WYGRAL!`, wynik końcowy, wybór `1/2/3 - PREDKOSC`, `[SPACJA - AGAIN]`.
4. **Fizyka odbić i przyspieszanie:**
   - Piłka odbija się sprężyście od górnej (wiersz 1) i dolnej (wiersz 7) krawędzi boiska.
   - Odbicie od górnej połowy paletki kieruje piłkę w górę (`vy = -1`), a od dolnej połowy w dół (`vy = +1`).
   - Co 2 kolejne odbicia w wymianie piłka lekko przyspiesza (aż do limitu), a po zdobyciu punktu prędkość wraca do bazowej dla wybranego `SPD`.
   - Po zdobyciu punktu następuje krótka pauza serwisowa (`ST_SERVE`), po czym piłka startuje ze środka boiska w stronę gracza, który stracił punkt.
5. **Efekty na diodach LED i RGB:**
   - `ST_MENU`: RGB pokazują kolor prędkości (`1` = zielony, `2` = żółty, `3` = czerwony), białe LED pokazują pasek prędkości.
   - `ST_PLAY`: białe LED śledzą poziomą pozycję piłki (`LED7` = lewa strona, `LED0` = prawa strona); RGB dają krótki zielony błysk po stronie gracza, który odbił piłkę.
   - `ST_SERVE`: strona zdobywcy punktu świeci na zielono (RGB + 4 białe LED), druga strona na czerwono.
   - `ST_WIN`: mrugająca celebracja po stronie zwycięzcy (RGB zielony/cyjan, białe LED 4 lewe lub 4 prawe).

---

## 3. Architektura plików

- `src/pong_game.vhd` - FSM (`ST_MENU`, `ST_SERVE`, `ST_PLAY`, `ST_WIN`), obsługa PS/2 (`W`/`S`, `E0` strzałki `↑`/`↓`, `1`/`2`/`3`, `SPACJA`), fizyka piłki i paletek, sterowanie LED/RGB.
- `src/pong_oled.vhd` - sterownik `OLED_Txt` (167 znaków/klatkę).
- `src/pong_top.vhd` - moduł szczytowy (`IBUFDS`+`BUFG`, synchronizatory, `PS2_Kbd`, `pong_game`, `pong_oled`, `OLED_Txt`).
- `sim/pong_tb.vhd` - testbench weryfikujący sterowanie obu graczy, odbicia, przyspieszanie, zdobywanie punktów do 5, `ST_WIN`, LED/RGB oraz 167 znaków/klatkę OLED.
- `constraints/pong.xdc` - pełne przypisanie pinów AUP-ZU3.
- `create_vivado_project.tcl`, `run_sim.tcl` - skrypty projektu i symulacji Vivado.
