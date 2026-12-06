# UCISW 1 - Laboratorium 6: Prosta gra (Icy Tower)

Ten dokument opisuje pełny zamysł, wymagania, zasady gry oraz architekturę sprzętową dla projektu z Laboratorium 6 przedmiotu Układy Cyfrowe i Systemy Wbudowane 1 (PWr WIT).
Pliki `CLAUDE.md` oraz `AGENTS.md` w tym katalogu zawierają tę samą specyfikację, aby dowolny agent (Claude Code, Antigravity) mógł niezależnie opracować, zweryfikować i rozwinąć projekt.

---

## 1. Cel zadania i priorytety

- **Źródło wymagań:** `Lab-6.pdf` (w tym katalogu) - opracować zasady i zaimplementować w VHDL prostą grę z mechanizmem rozpoczęcia, zakończenia, zbierania punktów oraz prezentacji wyniku, spiętą z gotowymi modułami przystawki AUP-ZU3.
- **Zadanie główne (priorytet):** gra zręcznościowa **Icy Tower** w trybie tekstowym 2D na wyświetlaczu OLED (`OLED_Txt`) sterowana z klawiatury PS/2 (`PS2_Kbd`), ze sprzętowym resetem pod `PB0`.
- **Zadania dodatkowe na później (nie implementować bez osobnego polecenia):** Ping-Pong 2D dla dwóch graczy oraz Mastermind.

---

## 2. Platforma sprzętowa i dostępne moduły

- **Płyta bazowa:** RealDigital AUP-ZU3 (`xczu3eg-sfvc784-2-e`) + przystawka `ZU3-Expansion`.
- **Gotowe moduły VHDL** znajdują się w katalogu `../../data/ZU3-Expansion/`:
  - `PS2_Kbd.vhd` - dekoder klawiatury PS/2:
    - Porty: `Clk_100MHz`, `PS2_Clk`, `PS2_Data` (WE); `Key_Code(7 downto 0)`, `E0`, `F0`, `Key_Rdy` (WY).
    - `Key_Rdy` to jednotaktowy impuls w domenie `100 MHz`. `F0 = '0'` oznacza naciśnięcie (make), `F0 = '1'` oznacza puszczenie klawisza (break).
  - `OLED_Txt.vhd` - wyświetlacz tekstowy OLED **8 wierszy × 21 kolumn** z wewnętrznym buforem obrazu (wpis znaku w 1 takt zegara, brak sygnału `Busy`):
    - Porty: `Clk_100MHz`, `Goto00`, `NewLine`, `Home`, `ASCII_WE`, `ASCII(7 downto 0)` (WE); `OLED_SDA`, `OLED_SCL` (`inout`).
    - Priorytet komend kursora: `Goto00` > `NewLine` > `Home`.
    - **KRYTYCZNE:** Po zapisaniu ostatniego znaku ostatniej linii (wiersz 7, kolumna 20) `OLED_Txt` wykonuje automatyczny scroll w górę. Dlatego podczas odrysowywania klatki należy zapisywać wiersze 0-6 (po 21 znaków lub 20 + `NewLine`), a w **wierszu 7 zapisać maksymalnie 20 znaków (kolumny 0-19)** i **nie zapisywać kolumny 20** (lub zakończyć odświeżanie przed 21. znakiem wiersza 7).

### Wykorzystywane wyprowadzenia (XDC)

| Sygnał top-level | Pin | Standard | Funkcja |
| :--- | :--- | :--- | :--- |
| `CLK_100MHz_P` | `D7` | `LVDS` | Zegar systemowy 100 MHz (+) |
| `CLK_100MHz_N` | `D6` | `LVDS` | Zegar systemowy 100 MHz (-) |
| `PL_USER_PB(0)` | `AB6` | `LVCMOS12` | Reset całego układu (aktywny `'1'`) |
| `PS2A_Clk` | `AB9` | `LVCMOS33` | Zegar portu PS/2 A |
| `PS2A_Data` | `AB10` | `LVCMOS33` | Dane portu PS/2 A |
| `OLED_SCL` | `AE12` | `LVCMOS33` | Zegar I2C wyświetlacza OLED |
| `OLED_SDA` | `AF12` | `LVCMOS33` | Dane I2C wyświetlacza OLED |

- **NIE używamy** diod RGB (`PL_LEDRGB*`), białych diod LED (`PL_USER_LED*`) ani przełączników suwakowych (`PL_USER_SW*`).
- Zegar LVDS konwertujemy na pojedynczy sygnał `clk` przez prymitywy `IBUFDS` + `BUFG` (wzór w `../lab5/licznik_ps2_top.vhd`).
- Wszystkie asynchroniczne wejścia (`PS2A_Clk`, `PS2A_Data`, `PL_USER_PB(0)`) przepuszczamy przez 2-przerzutnikowe synchronizatory.

---

## 3. Zasady gry „Icy Tower”

### 3.1. Cel gry
Gracz steruje postacią `@` wewnątrz szybu wieży i wskakuje coraz wyżej po kolejnych losowo generowanych platformach `=`, dążąc do osiągnięcia jak najwyższego piętra (`FL`) oraz pobicia rekordu (`BEST`).

### 3.2. Układ ekranu OLED (8 wierszy × 21 kolumn)
- **Wiersz 0 (górny pasek statusu - dokładnie 21 znaków):**
  `FL:000 BEST:000 DIF:1`
  - `FL:XXX` - aktualna liczba zdobytych pięter w bieżącej rozgrywce (`000`-`999`).
  - `BEST:XXX` - najlepszy wynik ze wszystkich rozegranych gier (`000`-`999`, jeden wspólny rekord niezależny od poziomu trudności; zerowany wyłącznie sprzętowym resetem `PB0`).
  - `DIF:X` - wybrany poziom trudności jako jedna cyfra (`1`, `2` lub `3`).
- **Wiersze 1-7 (plansza / ekrany stanu, kolumny 0-19):**
  - Kolumna `0` i kolumna `19`: boczne ściany szybu `|`.
  - Kolumny `1..18` (szerokość 18 znaków): przestrzeń gry.
  - Kolumna `20` w wierszu 7 pozostaje niezapisywana (ochrona przed auto-scrollem `OLED_Txt`).

#### Ekran startowy (`ST_MENU`)
```text
FL:000 BEST:000 DIF:1
|                   |
|     ICY TOWER     |
|                   |
|  1:EASY  (4 zn.)  |
|  2:MED   (3 zn.)  |
|  3:HARD  (2 zn.)  |
|  [SPACJA - START] |
```

#### Rozgrywka (`ST_PLAY`)
```text
FL:014 BEST:028 DIF:2
|      ===          |
|        @          |
|            ===    |
|                   |
|   ===             |
|                   |
|================== |
```

#### Ekran końcowy (`ST_GAMEOVER`)
```text
FL:014 BEST:028 DIF:2
|                   |
|     GAME OVER     |
|                   |
|   WYNIK:   014    |
|   REKORD:  028    |
|  1/2/3 - POZIOM   |
|  [SPACJA - AGAIN] |
```

### 3.3. Sterowanie (PS/2 Set 2 + Reset PB0)
| Wejście | Kod skanowania (Set 2) | Działanie |
| :--- | :--- | :--- |
| `A` | `x"1C"` | Ruch postaci w lewo (obsługa trzymania klawisza przez `F0`) |
| `D` | `x"23"` | Ruch postaci w prawo (obsługa trzymania klawisza przez `F0`) |
| `SPACJA` | `x"29"` | W `ST_MENU`: start gry; w `ST_PLAY`: skok; w `ST_GAMEOVER`: nowa gra |
| `1` | `x"16"` | Wybór poziomu `DIF = 1` (platformy **4 znaki**: `====`) - tylko przed startem (`ST_MENU` / `ST_GAMEOVER`) |
| `2` | `x"1E"` | Wybór poziomu `DIF = 2` (platformy **3 znaki**: `===`) - tylko przed startem (`ST_MENU` / `ST_GAMEOVER`) |
| `3` | `x"26"` | Wybór poziomu `DIF = 3` (platformy **2 znaki**: `==`) - tylko przed startem (`ST_MENU` / `ST_GAMEOVER`) |
| `PB0` | przycisk na płytce | Reset całego układu: powrót do `ST_MENU`, `FL <= 0`, `BEST <= 0`, `DIF <= 1` |

*Uwaga:* W trakcie aktywnej rozgrywki (`ST_PLAY`) klawisze `1`, `2`, `3` są ignorowane (poziom trudności wybiera się wyłącznie przed rozpoczęciem gry). Opcjonalnie można też rozpoznać kody z klawiatury numerycznej (`x"69"`, `x"72"`, `x"7A"`), ale podstawowe są górne cyfry `1`, `2`, `3`.

### 3.4. Fizyka, skok, odbicie od ściany i scrollowanie
1. **Układ startowy:**
   - Wiersz 7 zawiera pełną podłogę startową (wszystkie 18 kolumn `1..18` = `'1'`).
   - Platformy są rozmieszczone co 2 wiersze (na starcie w wierszach 5, 3 i 1).
   - Gracz zaczyna w pozycji `(px = 9, py = 6)` stojąc na podłodze startowej.
2. **Ruch poziomy:**
   - Trzymanie `A` lub `D` przesuwa gracza o 1 kolumnę co ustalony takt ruchu poziomego (np. ok. 100-120 ms), zarówno na platformie, jak i w powietrzu.
   - Zsunięcie się z krawędzi platformy uruchamia spadanie pod wpływem grawitacji.
3. **Skok i grawitacja (platformy jednokierunkowe):**
   - Skok (`SPACJA`) jest możliwy wyłącznie, gdy gracz stoi na podłodze lub platformie (`py < 7` oraz `plat(py + 1)(px) = '1'`).
   - Standardowy skok nadaje graczowi licznik wznoszenia `jump_rem <= 3` (wzniesienie o **3 wiersze** w górę w kolejnych taktach fizyki pionowej, np. co ~130-150 ms).
   - Podczas wznoszenia (`jump_rem > 0`) gracz **przenika przez platformy** znajdujące się nad nim.
   - Gdy `jump_rem = 0`, działa grawitacja (spadanie o 1 wiersz co takt fizyki pionowej). Jeśli komórka bezpośrednio pod graczem `(px, py + 1)` ma bit platformy `'1'`, gracz ląduje i zatrzymuje się na `py`.
4. **Odbicie od ściany (Wall Bounce: +1 wiersz):**
   - Jeśli gracz znajduje się w powietrzu (nie stoi na platformie), porusza się w stronę lewej ściany przy `px = 1` (trzyma `A`) lub prawej ściany przy `px = 18` (trzyma `D`), oraz nie wykorzystał jeszcze odbicia w bieżącym skoku (`wall_bounced = '0'`):
     - Następuje odbicie poziome w przeciwną stronę (przesunięcie o 1 kolumnę od ściany + krótki pęd odbicia, np. 2 takty w stronę przeciwną).
     - Gracz otrzymuje **+1 dodatkowy wiersz wysokości skoku** (`jump_rem <= jump_rem + 1`).
     - Flaga `wall_bounced <= '1'` blokuje wielokrotne wspinanie się po jednej ścianie bez wylądowania (zerowana po wylądowaniu na platformie).
5. **Scrollowanie kamery (WYŁĄCZNIE przy wspinaniu się - BEZ auto-scrolla):**
   - Ekran **nie przesuwa się samoczynnie z czasem**.
   - Gdy gracz wskoczy wysoko na ekranie (np. osiągnie `py <= 2`), kamera przesuwa świat w dół o 1 wiersz (powtarzane, gdy znów wejdzie na `py <= 2`, albo płynnie o 1 wiersz w takcie):
     - Wszystkie wiersze tablicy platform przesuwają się o 1 w dół: `plat(7) <= plat(6)`, ..., `plat(2) <= plat(1)`.
     - Pozycja gracza przesuwa się razem ze światem: `py <= py + 1`.
     - Parzystość generatora platform (`row_toggle`): co 2 przesunięte wiersze na górze (`plat(1)`) pojawia się nowa platforma (o szerokości 4, 3 lub 2 zgodnie z `DIF`), a w pozostałym wierszu wstawiane jest puste powietrze (`(others => '0')`).
     - Wygenerowanie / przekroczenie nowego piętra zwiększa licznik `FL` (z jednoczesną aktualizacją `BEST`, jeśli `FL > BEST`).
6. **Generator pseudolosowy LFSR i gwarancja osiągalności:**
   - 16-bitowy rejestr przesuwny LFSR (taktowany 100 MHz, wielomian np. `x^16 + x^14 + x^13 + x^11 + 1`, niezerowy seed) działa stale w tle, dzięki czemu moment naciśnięcia `SPACJA` daje nieprzewidywalny rozkład platform.
   - Nowa pozycja startowa platformy `new_x` jest ograniczona względem poprzedniej platformy `last_plat_x` (np. przesunięcie w zakresie `-6..+6` kolumn, z zawinięciem lub odbiciem wewnątrz `1 .. (19 - width)`), aby każda kolejna platforma była gwarantowanie w zasięgu skoku gracza nawet na `DIF = 3`.
7. **Zakończenie gry (`ST_GAMEOVER`):**
   - Gdy początkowa pełna podłoga zostanie przewinięta poza dolną krawędź, a gracz spadnie poniżej wiersza 7 (próba ruchu w dół z `py = 7`), gra przechodzi do stanu `ST_GAMEOVER`.
   - `BEST` jest już zaktualizowany. Naciśnięcie `SPACJA` rozpoczyna nową grę, a klawisze `1`/`2`/`3` pozwalają przed kolejnym startem zmienić poziom trudności.

---

## 4. Proponowana architektura VHDL

Projekt dzielimy na czytelne, testowalne moduły (wszystkie w jednej domenie zegarowej `clk = 100 MHz` z impulsami `tick` / `clock enable` - bez zegarów pochodnych):

1. `src/icy_tower_top.vhd`
   - `IBUFDS` + `BUFG` dla zegara 100 MHz LVDS.
   - Synchronizatory 2-FF dla `PS2A_Clk`, `PS2A_Data`, `PL_USER_PB(0)`.
   - Instancje: `PS2_Kbd`, `icy_tower_game`, `icy_tower_oled`, `OLED_Txt`.
2. `src/icy_tower_game.vhd`
   - Maszyna stanów: `ST_MENU`, `ST_PLAY`, `ST_GAMEOVER`.
   - Dekoder zdarzeń PS/2 (`key_a_held`, `key_d_held`, `space_pulse`, `dif1/2/3_pulse`).
   - Dzielniki czasu (parametryzowane przez `generic` dla szybkiej symulacji w testbenchu!):
     - `G_HORIZ_DIV` - takt ruchu poziomego (na sprzęcie np. `11_000_000` = 110 ms),
     - `G_VERT_DIV` - takt fizyki pionowej (na sprzęcie np. `14_000_000` = 140 ms).
   - 16-bitowy LFSR + generator osiągalnych platform.
   - Tablica platform `plat_grid` (`array(1 to 7) of std_logic_vector(1 to 18)`).
   - Liczniki BCD (3 cyfry: setki, dziesiątki, jedności) dla `FL` oraz `BEST` - brak operacji dzielenia/modulo w syntezie!
   - Wyjścia do renderera OLED: `game_state`, `px`, `py`, `plat_grid`, `fl_bcd`, `best_bcd`, `dif`.
3. `src/icy_tower_oled.vhd`
   - Prosta maszyna stanów cyklicznie odświeżająca bufor `OLED_Txt` (co ok. 20-30 ms):
     - `Goto00 = '1'` (1 takt), następnie zapis wierszy `0..6` (kolumny `0..20`) i wiersza `7` (kolumny `0..19`, **bez kolumny 20**).
   - Generuje znaki ASCII dla paska statusu `FL:XXX BEST:XXX DIF:X` oraz dla ekranów `ST_MENU`, `ST_PLAY` i `ST_GAMEOVER`.
4. `sim/icy_tower_tb.vhd`
   - Testbench dla `icy_tower_game` (z małymi wartościami `G_HORIZ_DIV`, `G_VERT_DIV`), sprawdzający:
     - reset i stan początkowy `ST_MENU`,
     - wybór trudności `1`/`2`/`3` i szerokość platform,
     - start gry (`SPACJA`), ruch `A`/`D`, skok, lądowanie na wyższej platformie,
     - odbicie od ściany (+1 wiersz skoku),
     - scroll ekranu i inkrementację `FL` oraz `BEST`,
     - spadek poniżej wiersza 7 -> `ST_GAMEOVER` i zachowanie `BEST` przy nowej grze,
     - reset `PB0` zerujący `BEST`.
5. `constraints/lab6.xdc`
   - Ograniczenia pinów dokładnie wg tabeli z sekcji 2.

---

## 5. Zasady kodowania VHDL (dla Vivado)

- Używać standardowych bibliotek `IEEE.STD_LOGIC_1164.ALL` i `IEEE.NUMERIC_STD.ALL` (bez `std_logic_arith` / `std_logic_unsigned`).
- Wszystkie procesy sekwencyjne synchroniczne na `rising_edge(clk)` z jednolitym resetem `rst` (zsynchronizowanym z `PL_USER_PB(0)`).
- Unikać dzielenia (`/`) i reszty (`mod`/`rem`) na wektorach niebędących potęgą dwójki - wyniki `FL` i `BEST` trzymać od razu jako 3 cyfry BCD (`0..9`).
- Przed generacją bitstreamu w Vivado zweryfikować logikę symulacją behawioralną (`icy_tower_tb.vhd`).
