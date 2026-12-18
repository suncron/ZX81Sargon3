# Loading and playing

Connect a 16 KiB RAM expansion to the Sinclair ZX81. Use `LOAD ""` and feed the ZX81 tape signal to the EAR input. Use a ZX81-compatible tape interface that supports `.p` images, or convert [Sargon-III-ZX81-16K.p](Sargon-III-ZX81-16K.p) to ZX81 tape audio and play it through a suitable cable. The program starts after loading. The `.p` can also be mounted in a ZX81 emulator configured for 16 KiB.

Enter a move such as `E2E4` and press **NEW LINE** to request a reply. To castle, enter the king's start and destination squares. Promotion defaults to queen; append `N`, `R` or `B` to choose another piece.

| Input | Action |
| --- | --- |
| **NEW LINE** with no input | Play one computer half-move for the side to move. |
| `1`–`9` + **NEW LINE** | Select a level. |
| `T` while the computer is thinking | Stop the search and play the available move. |
| `U` + **NEW LINE** | Undo one half-move, up to four retained half-moves. |
| `L` + **NEW LINE** | Open the move list; press **NEW LINE** again to return. |
| `R` + **NEW LINE** | Start a new game. |
| `X` + **NEW LINE** | Return to BASIC; enter `RUN` to restart. |

## Move list and search statistics

Each move row starts with the move number, then White on the left and Black on the right. A missing half-move leaves its column blank. The **MOVES** panel and the separate list show the last four half-moves.

After the computer plays, `PLY` shows the farthest point reached in half-moves from the starting position. `D` shows the deepest fully completed regular search, in half-moves. The Level 1 preliminary pass is not counted as a regular depth. `NODES` counts position visits, including repeated visits. An actual zero is shown as `0`; a book move, Undo or reset clears the display to dashes.

## Thinking time

Start with Level 1 for shorter replies. Timed levels share a time allowance across several computer turns; individual turns can use more or less time. A measured tactical Level 1 turn took about 12 seconds, and a measured Level 3 opening reply took about one minute. These are examples from PAL emulation, not fixed waiting times. Level 8 checks its time allowance at the end of a completed search round. Level 9 is untimed; use `T` to stop it early.
