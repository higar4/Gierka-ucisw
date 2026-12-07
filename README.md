# UCISW 1 – Lab 6 (RealDigital AUP-ZU3 + ZU3-Expansion)

Trzy samodzielne, gotowe do uruchomienia w Vivado projekty dla płytki **AUP-ZU3 (`xczu3eg-sfvc784-2-e`)**:

| Folder | Gra | Wersja | Top-level | Sterowanie (PS/2 A + PB0) |
| :--- | :--- | :--- | :--- | :--- |
| `icy_towera/` | Icy Tower | Antigravity | `icy_tower_top` | `A`/`D` ruch, `SPACJA` start/skok, `1`/`2`/`3` trudność (w menu), `PB0` reset |
| `icy_towerc/` | Icy Tower | Claude | `icy_tower_top` | `A`/`D` ruch, `SPACJA` start/skok, `1`/`2`/`3` trudność (w menu), `PB0` reset |
| `ping_pong/` | Ping-Pong 2D | 2 graczy + LED/RGB | `pong_top` | P1: `W`/`S`, P2: `↑`/`↓`, `1`/`2`/`3` prędkość (w menu), `SPACJA` start, `PB0` reset |

Każdy folder zawiera komplet plików źródłowych (wraz z `PS2_Kbd.vhd` i `OLED_Txt.vhd`), plik ograniczeń `.xdc`, testbench `sim/` oraz skrypty `create_vivado_project.tcl` i `run_sim.tcl`.

## Jak uruchomić w laboratorium (Vivado)

> **Ważne:** rozpakuj/sklonuj repozytorium do ścieżki **bez spacji i polskich znaków** (np. `C:/lab6/Gierka-ucisw`).

1. Otwórz **Vivado** i przejdź do zakładki **Tcl Console** na dole okna.
2. Wpisz (wybierając odpowiedni folder: `icy_towera`, `icy_towerc` lub `ping_pong`):
   ```tcl
   cd C:/lab6/Gierka-ucisw/icy_towera
   source create_vivado_project.tcl
   ```
3. *(Opcjonalnie)* Symulacja: **Flow Navigator → Run Simulation → Run Behavioral Simulation** (a następnie **Run All** / `F3`).
4. Generacja pliku na FPGA: **Generate Bitstream** → **Open Hardware Manager → Auto Connect → Program Device**.
5. Klawiaturę podłącz do portu **PS/2 A**, po wgraniu naciśnij **PB0**.
