# Sargon III for the Sinclair ZX81 (16 KiB)

The initial release of an unofficial Z80 port of parts of *Sargon III*, the Apple II chess program by **Dan and Kathe Spracklen**, published by **Hayden** in 1983. This release is for non-commercial academic study and instruction. See [NOTICE.md](NOTICE.md) for attribution, rights, and warranty information.

## Features

- A chessboard with coordinates that stays visible while the computer thinks. Outside search, the side panel shows the current level and recent moves.
- Native Z80 search with iterative deepening and alpha-beta pruning, backed by Sargon III's positional evaluation and attack maps.
- Nine thinking levels, a compact opening book based on the Apple II book root, and a command to play exactly one computer half-move.
- Castling, en passant, and all four promotion choices.
- Undo and a dedicated move-list view for the last four committed half-moves.

## Load and play

Use a Sinclair ZX81 with a **16 KiB RAM expansion**. Select [Sargon-III-ZX81-16K.p](Sargon-III-ZX81-16K.p) in a ZX81-compatible tape-image loader and load it with `LOAD ""`. The program starts automatically. The same image can be mounted in a ZX81 emulator configured for 16 KiB. If using a cassette interface, use a loader or conversion tool that can feed the `.p` image as a ZX81 tape signal; the ZIP is not an audio file.

Type `E2E4` and press **NEW LINE** to move from E2 to E4 and request a computer reply. Append `N`, `R`, or `B` for underpromotion (e.g. `E7E8N`). Queen is the default. To castle, enter the king's start and destination squares.

| Input | Action |
| --- | --- |
| **NEW LINE** with no input | Let the computer play one half-move for the side to move. |
| `1`–`9` + **NEW LINE** | Select the thinking level. |
| `T` while the computer is thinking | End the search early and play the available move. |
| `U` + **NEW LINE** | Undo one half-move, up to four retained half-moves. |
| `L` + **NEW LINE** | Open the move list; press **NEW LINE** again to return. |
| `R` + **NEW LINE** | Start a new game. |
| `X` + **NEW LINE** | Return to BASIC. Enter `RUN` to restart the program. |

Start with level 1. It checks all legal moves in a short opening pass before searching selected lines more deeply. The computer normally continues thinking after that pass. A difficult position can take several minutes; two measured PAL emulator examples took about 110 and 225 seconds. Actual time varies with the position and the remaining time allowance.

## Source and build

- [BUILDING.md](BUILDING.md): rebuild the same `.p` from the included Z80 and BASIC files.
- [SOURCE-GUIDE.md](SOURCE-GUIDE.md): English walkthrough of the loader, move rules, evaluation, search, and display.
- [RELEASE-NOTES.md](RELEASE-NOTES.md): release overview and original-software references.

## Original software

- [*Sargon III: Computer Chess*, original Apple II manual (Hayden, 1983)](https://www.gamesdatabase.org/Media/SYSTEM/Apple_II/manual/Formated/Sargon_3_-_Hayden_Software.pdf)
- [*Sargon III* for Apple II, WOZ-a-Day archival record](https://archive.org/details/wozaday_Sargon_III)
- [Apple II disassembly and book documentation](https://github.com/Oric4ever/sargon3_disassembly/tree/611b296df7ab40b8fd95518f9ee5af388e631572) (independent technical reference)
