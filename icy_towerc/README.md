# UCISW1 Lab 6 - Icy Tower (OLED + PS/2)

Prosta gra tekstowa na OLED (8x21) wg specyfikacji z `CLAUDE.md`.

| Plik | Opis |
|---|---|
| `src/icy_tower_pkg.vhd` | typy (plansza, stany, BCD) i funkcje pomocnicze |
| `src/icy_tower_game.vhd` | klawiatura, takty ruchu, FSM gry, platformy, FL/BEST |
| `src/icy_tower_oled.vhd` | odswiezanie ekranu `OLED_Txt` co 25 ms |
| `src/icy_tower_top.vhd` | zegar, synchronizatory, polaczenie modulow |
| `sim/icy_tower_tb.vhd` | testbench logiki gry |
| `constraints/lab6.xdc` | piny |

Vivado: dodac `src/*`, z `data/ZU3-Expansion/` pliki `PS2_Kbd.vhd` i `OLED_Txt.vhd`,
ograniczenia `constraints/lab6.xdc`, top = `icy_tower_top`.
Symulacja: top = `icy_tower_tb`, czas ok. 10 us.

Sterowanie: A/D - ruch, SPACJA - start/skok, 1/2/3 - poziom (w menu), PB0 - reset.
