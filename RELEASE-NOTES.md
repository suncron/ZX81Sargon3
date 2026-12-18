# Sargon III for the Sinclair ZX81 (16 KiB) — Initial Release

**Unofficial, non-commercial release for academic study and instruction only. No warranty.**

This is the first release of an independent Z80 port of parts of *Sargon III*, the Apple II chess program by **Dan and Kathe Spracklen**, originally published by **Hayden** in 1983.

## Features

- A chessboard that stays visible while the computer thinks.
- Nine timed levels, positional evaluation, and a compact opening book based on the Apple II book root.
- Castling, en passant, and all four promotion choices.
- Single computer half-move, undo, and a move list for the last four committed half-moves.

## Download and play

Load `Sargon-III-ZX81-16K.p` on a Sinclair ZX81 with a 16 KiB RAM expansion, or a compatible emulator configured for 16 KiB. Use `LOAD ""`; the program starts automatically. Enter a move such as `E2E4` and press **NEW LINE**. See the included `README.md` for controls and `BUILDING.md` for the source build.

The `.p` image is 13,455 bytes. SHA-256: `e8bd7f934381bd8b3233b32b4966a6385aca28e77f89351b39ba444b91fb25bd`.

## Rights and warranty notice

This project is unofficial. It is not affiliated with, authorized, sponsored, or endorsed by the original authors, publisher, or other rights holders. No ownership or other rights in *Sargon III* or third-party material are claimed or granted. All such rights remain with their respective holders. The original Apple II manual records copyright © 1983 Hayden Book Company, Inc. All rights reserved.

This release is intended solely for non-commercial academic study, research, and instruction. **Commercial use is not permitted.** This notice is not a license to use or redistribute third-party material, and an academic or non-commercial purpose does not by itself establish permission. Obtain any permissions required from the relevant rights holders.

The port is provided **AS IS**, without warranties or guarantees of any kind, express or implied, including merchantability, fitness for a particular purpose, and non-infringement, to the extent permitted by applicable law.

## References to the original software

- [*Sargon III: Computer Chess*, original Apple II manual (Hayden, 1983)](https://www.gamesdatabase.org/Media/SYSTEM/Apple_II/manual/Formated/Sargon_3_-_Hayden_Software.pdf) — original author credits, publisher, and copyright notice.
- [*Sargon III* Apple II software, WOZ-a-Day collection](https://archive.org/details/wozaday_Sargon_III) — archival record of the original release.
- [Apple II *Sargon III* disassembly and book documentation](https://github.com/Oric4ever/sargon3_disassembly/tree/611b296df7ab40b8fd95518f9ee5af388e631572) — independent technical reference, not an official release.

The Apple II disk image, the original manual, and ROM images are not included.
