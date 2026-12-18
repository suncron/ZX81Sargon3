# Source guide

[`source/SARGON-EXPANDED.asm`](source/SARGON-EXPANDED.asm) is the exact, fully linked-input Z80 listing for the shipped image. It contains the complete code, fixed tables, and memory layouts. Search for the labels below in the assembly file. [`source/SARGON-EXPANDED.bas`](source/SARGON-EXPANDED.bas) is the complete BASIC shell; it is not the chess engine on its own. [`rebuild.py`](rebuild.py) turns these two files into the runnable tape image.

| Area | Where to start | What to look for |
| --- | --- | --- |
| BASIC handoff | BASIC lines `1`, `10`, `20`; `entry` | The build embeds the resident machine code in the line-1 `REM`. Line 10 calls its decimal entry address, `16514`, and line 20 is the ordinary BASIC `STOP` after return. |
| Keys and coordinates | `key_sample`, `square`, `keyboard_turn` | The native frontend reads the ROM keyboard state and decodes move coordinates. The engine's 0x88 square notation makes rank/file boundary checks cheap. |
| Turn and book | `ui_turn`, `turn_search`, `book_lookup` | Real turns are distinct from speculative search moves. The book provides a compact first-move table and selected replies; a miss goes through normal search. |
| Move rules | `mg_generate`, `mg_test`, `mg_apply`, `mg_unmake` | Move generation and legality checks share the board and rule state. The make/unmake routines implement the state changes that a genuine or speculative move requires. |
| Two-square legality probe | `mg_try_legal`, `mg_probe` | To test the king after an ordinary move, temporarily replace only the departure and destination squares, then restore both. King moves (including castling) and en passant use the full test path. This probe does not commit a move. |
| Sliding-piece attack rays | `mg_attacked`, `mg_at_ray` | Convert a valid 0x88 square to the packed board index directly in the sliding-piece ray loop. The board's page placement keeps this address calculation within a single page. This king-safety checker is distinct from the evaluator's attack-map maintenance. |
| Evaluation and search | `ec_transition`, `ec_leaf`, `sc_search` | Track positional state as search moves are made or unmade, and evaluate leaves through the Sargon-derived scoring path. The search uses the fixed arena at `search_arena` and observes the selected time budget. |
| Level 1 first pass | `sc_store_depth`, `sc_pass`, `sc_root_candidate` | Visit the legal root moves with a two-half-move continuation limit in this opening pass. The pass uses the same evaluator and comparison as the main search and carries its root ordering forward. A time stop retains the last complete pass; if none completed, a fully evaluated incumbent can be used. |
| Drawing and history | `live_search_begin`, `live_search_end`, `text_moves`, `list_open` | A shorter raster preserves the board and coordinates while searching. The regular screen returns after the search; the move display reads the committed history. |
| Cold-start overlay | `ov_load`, `ov_stream`, `ov_target` | The resident stream contains packed root-preparation code. It is decoded into temporary workspace for root setup. The uncompressed block at the end of the assembly is also emitted by the assembler for build-time verification; it is not appended to the `.p` image. |

See [BUILDING.md](BUILDING.md) to reproduce the delivered binary and [NOTICE.md](NOTICE.md) for the scope of the port and third-party rights.
