# Sargon III for the Sinclair ZX81 (16 KiB)

An unofficial Z80 port of parts of *Sargon III*, the Apple II chess program by **Dan and Kathe Spracklen**, published by **Hayden** in 1983. This release is for non-commercial academic study and instruction. See [NOTICE.md](NOTICE.md) for attribution, rights, and warranty information.

## Features

- Native Z80 chess engine with Sargon III's positional evaluation, iterative deepening and alpha-beta pruning. Level 1 starts with a short tactical pass over the legal moves before searching deeper.
- Nine levels based on the original time controls and a compact opening book based on the Apple II book root.
- A board that stays visible during search, a numbered move list with White and Black in separate columns, and search statistics after the computer plays.
- Castling, en passant, four promotion choices, and Undo for the last four half-moves.

Use [Sargon-III-ZX81-16K.p](Sargon-III-ZX81-16K.p) with a Sinclair ZX81 and a 16 KiB RAM expansion. See the [playing guide](PLAYING.md) for loading and controls.

## Source and build

- [BUILDING.md](BUILDING.md): rebuild the tape image from the included Z80 and BASIC sources.
- [SOURCE-GUIDE.md](SOURCE-GUIDE.md): a guide to the loader, search, evaluation and display routines.
- [RELEASE-NOTES.md](RELEASE-NOTES.md): release description and references to the original software.
