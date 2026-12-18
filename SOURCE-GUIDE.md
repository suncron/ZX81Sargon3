# Source guide

[`source/SARGON-EXPANDED.asm`](source/SARGON-EXPANDED.asm) contains the Z80 engine and ZX81 interface. [`source/SARGON-EXPANDED.bas`](source/SARGON-EXPANDED.bas) is the loader: line 1 holds the assembled machine code in a `REM`, line 10 calls its entry point, and line 20 returns control to the BASIC prompt through `STOP`.

| Area | Entry points | Role |
| --- | --- | --- |
| Startup and keys | `entry`, `key_sample` | Take over display and read keys using the ZX81 ROM's keyboard scan. |
| Turns and book | `turn_search`, `book_lookup` | Obtain a legal computer move from the book or the search. |
| Chess rules | `mg_generate`, `mg_apply`, `mg_unmake` | Generate legal candidates and apply or reverse moves, including special-move state. |
| Evaluation and search | `ec_leaf`, `sc_search` | Apply positional evaluation, deepen the search and retain a completed result when interrupted. |
| Clock and statistics | `lv_periods`, `stat_visit`, `stat_paint` | Set the level's time bank, count searched nodes and display the result. |
| Move list | `list_page` | Draw the retained half-moves as numbered rows in separate White and Black columns. |
| Cold-start overlay | `ov_load`, `ov_stream` | Unpack initialization code into memory that is later reused by the search. |

See [BUILDING.md](BUILDING.md) for the standalone build.
