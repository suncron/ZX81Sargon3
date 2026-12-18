turn_arena: equ 29952
ev_zp_base: equ 30976
history: equ 32513
LIST_BYTES: equ 110
ev_early: equ 16444
human_undo: equ 16484
live_undo: equ 16493
clock_before: equ 16502
ev_bulk_base: equ 31232
ev_material_base: equ 31616
ev_material_high: equ 31008
context_zp: equ 31072
context_bulk: equ 31488
context_promo: equ 31133
ev_route_base: equ 32512
EV_BULK_PAGE_DELTA: equ 104
turn_arena_end: equ 30976
ov_target: equ 29952
overlay_begin: equ 29952
history_limit: equ 32593
HIST_PLIES: equ 4
clock_end: equ 32593
overlay_stack_floor: equ 32705
    org 16514
; Native keyboard front end. The installed
; video continuation does the ROM's normal once-per-frame matrix scan.
; We never scan the port ourselves (a scan also starts video sync).
last_k: equ 0x4025
frames: equ 0x4034
cdflag: equ 0x403b
rom_decode: equ 0x07bd
rom_collapse: equ 0x0a52

; Let ROM RUN/CLEAR finish first. Its full D_FILE may sit in the overlay.
; Leave the real USR machine/error stack at RAMTOP, above the overlay.
entry:
    ld hl,0
    add hl,sp
    ld de,overlay_stack_floor
    or a
    sbc hl,de
    jr c,overlay_refuse        ; no overlay write if the native SP is too low
    call rom_fast               ; no ROM display walk while reclaiming D_FILE
    ld hl,(0x400c)
    inc hl
    ld (0x400e),hl
    ld de,24
    add hl,de
    ex de,hl
    ld hl,(0x4010)
    or a
    sbc hl,de
    jr z,overlay_check
    ld hl,(0x400e)
    ld b,24
    call rom_collapse           ; remove old display rows via ROM POINTERS
 overlay_check:
    ld hl,(0x401c)              ; live ROM calculator end (never falsified)
    ld de,search_arena
    or a
    sbc hl,de
    jr nc,overlay_refuse_fast
 overlay_claim:
    ld hl,(0x400c)
    ld (rom_dfile),hl
    ld a,30
    ld i,a
 rom_entry_armed:
    call ui_reset               ; reset already arms the recreated display
    jr clear_input
 overlay_refuse_fast:
    call rom_slow
 overlay_refuse:
    jp restore
clear_input:
    xor a
    ld (key_count),a
wait_up:
    call key_sample
    jr nz,wait_up
wait_down:
    call key_sample
    jr z,wait_down
    ld a,(cdflag)
    rra
    jr nc,wait_down              ; ROM hasn't reported stable press yet
    call rom_decode             ; BC = raw LAST_K; CY = single key (+SHIFT)
    jr nc,wait_up
    ld a,(hl)                   ; ROM character tables, not BASIC tokens
    cp 0x76                     ; NEW LINE
    jr z,submit
    ld hl,key_count
    cp 0x77                     ; SHIFT+0 (RUBOUT)
    jr z,rubout
    ld e,(hl)
    ld d,0
    ld c,a
    ld a,e
    cp 6
    jr nc,wait_up               ; absorbing overflow until Enter/Rubout
    inc (hl)
    cp 5
    jr z,wait_up
    ld hl,key_text
    add hl,de
    ld (hl),c
    jr wait_up
rubout:
    ld a,(hl)
    or a
    jr z,wait_up
    cp 6
    jr z,clear_input            ; no truncated command after overflow
    dec (hl)
    jr wait_up

submit:
    ld a,(key_count)
    or a
    jr z,keyboard_auto
    ld hl,key_text
    cp 1
    jr nz,coordinates
    ld a,(hl)
    sub 29                      ; entire line is a digit 1..9
    cp 9
    jr nc,command_letter
    inc a
    call clock_select
    call live_snapshot
    jr clear_input
command_letter:
    add a,29
    cp 55                       ; R (only when the entire line is R)
    jr z,new_game
    cp 58                       ; U
    jr z,keyboard_undo
    cp 49                       ; L
    jr z,keyboard_list
    cp 61                       ; X
    jr nz,clear_input
    ; Don't leak the submitted Enter to the standard ROM command editor.
exit_release:
    call key_sample
    jr nz,exit_release
    call rom_fast
    ld hl,(rom_dfile)
    ld (0x400c),hl
    call rom_slow
restore:
    ld a,30
    ld i,a
    ld ix,641
    ld bc,0
overlay_released:
    ret                         ; RAND USR returns to ordinary BASIC STOP
keyboard_auto:
    ld a,1
    jr keyboard_turn
keyboard_undo:
    ld a,2
    jr keyboard_turn
keyboard_list:
    call list_open
    jr retry
new_game:
    call ui_reset
    jp clear_input
coordinates:
    sub 4
    cp 2
    jr nc,retry
    ld b,a
    call square
    jr c,retry
    ld (src_sq),a
    call square
    jr c,retry
    ld (dst_sq),a
    xor a
    cp b
    jr z,play
    ld a,(hl)
    ld hl,promotion_keys
    ld bc,4
    cpir
    jr nz,retry
    ld hl,promotion_codes
    add hl,bc
    ld a,(hl)
play:
    ld (ui_promo),a
ui_move:
    xor a
keyboard_turn:
    call ui_turn
retry:
    jp clear_input

; A1=00h; A8=70h. CY for invalid file or rank. BC preserved except C.
square:
    ld a,(hl)
    inc hl
    sub 38
    cp 8
    ccf
    ret c
    ld c,a
    ld a,(hl)
    inc hl
    sub 29
    cp 8
    ccf
    ret c
    rlca
    rlca
    rlca
    rlca
    or c
    ret

; Only examine each ROM keyboard scan once. The raw low byte is FF
; when no non-shift key is down. Polling does not turn off slow video.
key_sample:
    ld a,(frames)
    ld hl,key_frame
    cp (hl)
    jr z,key_sample
    ld (hl),a
    ld bc,(last_k)
    ld a,c
    inc a
    ret
promotion_keys:
    defb 54,51,55,39             ; Q N R B
promotion_codes:
    defb 10,8,2,6                ; reverse (CPIR returns remaining count)
key_frame: equ 16508
key_count:
    defb 0
key_text: equ human_undo
keyboard_end:

src_sq: equ 16505
dst_sq: equ 16506

image_end:
; Opening fixture: same slot and type layout as the Apple-II original.
; Kept separate from future engine-owned lists; this is not a game engine.
sync_fixture: equ t6100+120
sync_fixture_types:
    defb 0,0,0,0,0,0,0,0,2,2,10,10,8,8,6,4
    defb 1,1,1,1,1,1,1,1,3,3,11,11,9,9,7,5

; All fixed-raster writes occur only after FAST or before ROM SLOW.
; All primary registers volatile. No IX/IY or alternate register use.
fixed_decode:
    ld a,(hl)
    inc hl
    or a
    ret z
    jp m,fixed_match
    ld c,a
    ld b,0
    ldir
    jr fixed_decode
fixed_match:
    and 127
    ld c,a
    ld b,0
    ld a,(hl)
    inc hl
    push hl
    ld l,a
    ld h,0
    inc hl
    push de
    ex de,hl
    or a
    sbc hl,de
    pop de
    ldir
    pop hl
    jr fixed_decode


rules_reset:
    ld hl,mg_board
    ld bc,64
    ld a,255
    call turn_fill
    ld hl,sync_fixture
    ld de,sync_fixture_types
    ld b,32
ui_place:
    ld a,(hl)
    push hl
    call mg_get
    ld a,(de)
    ld (hl),a
    pop hl
    inc hl
    inc de
    djnz ui_place
    xor a
    ld (mg_side),a
    ld (mg_clock),a
    ld (mg_clock+1),a
    ld a,15
    ld (mg_castling),a
    ld a,255
    ld (mg_ep),a
    ld hl,0x7404
    ld (mg_wking),hl
    ret

; Translate 0x88 current state into the installed artwork's 64-byte view.
ui_draw: equ live_snapshot

; BASIC puts native 0x88 squares in src_sq/dst_sq; promo=0 defaults to Q.
ui_legal:
    ld hl,turn_arena
    ld a,255
    call mg_generate
    jr c,ui_reject
    or a
    jr z,ui_reject
    ld b,a
    ld hl,turn_arena
ui_scan:
    push hl
    ld a,(src_sq)
    cp (hl)
    jr nz,ui_next
    inc hl
    ld a,(dst_sq)
    cp (hl)
    jr nz,ui_next
    inc hl
    ld a,(ui_promo)
    or a
    jr nz,ui_exact
    ld a,(hl)
    or a
    jr z,ui_commit
    ld a,6
ui_exact:
    cp (hl)
    jr nz,ui_next
ui_commit:
    pop hl
    ld bc,1
    ret
ui_next:
    pop hl
    inc hl
    inc hl
    inc hl
    djnz ui_scan
ui_reject:
    ld bc,0
    ret
ui_promo: equ 16507

; Emit from [DE,DE+28), into [HL,HL+32). Clobbers A/BC/DE/HL.
; Seven legal display selectors hide one extra selector using their free bit 6.
; No flags, alternate registers or IX/IY needed by caller.
; Native committed halfmoves. Requires HIST_PLIES, rules_reset (no paint),
; and the 16 KiB link's phase/lean/root/direct/narrow/work/tight layout.
rom_fast: equ 0x0f23
rom_slow: equ 0x0f2b

ui_reset:
    call history_reset
    ld a,(lv_level)
    call clock_select
    jp live_snapshot
; HIST_PLIES entries, oldest first; no hidden move log. Rules 9 + evaluator 8 + clock 3.
; Full window rotates only at a real commit, never before resource rollback.
history_reset:
    ld hl,history
    ld (history_next),hl
    xor a
    ld (turn_status),a
    ld h,a
    ld l,a
    ld (history_base),hl
    ; turn_reset_state immediately follows

turn_reset_state:
    ld hl,sync_fixture
    ld de,context_zp
    ld bc,32
    ldir
    ld hl,context_bulk
    ld bc,32
    call turn_zero
    ld hl,sync_fixture_types
    ld bc,32
    ldir
    ld hl,0
    ld (context_promo),hl
    jp rules_reset
ui_turn:
    ld (turn_action),a
    call turn_inner
    jp live_snapshot

; 0=rejected/empty undo, 1=played, 2=mate at search root, 3=search failure,
; 4=stalemate at search root, 5=history full, 6=undone. For typed input
; reserve two plies up front; a failed reply rolls back the human move.
turn_inner:
    xor a
    ld (turn_status),a
    ld a,(turn_action)
    cp 2
    jp z,history_undo
turn_play:
    call turn_load
    ld a,(turn_action)
    or a
    jr z,turn_typed
    call book_lookup
    jr z,turn_search
    jr turn_stage
turn_typed:
    call ui_legal
    ld a,b
    or c
    ret z
turn_stage:
    ; Root decoder takes the list's arena: stage this move in local undo.
    ld de,human_undo
    ld bc,3
    ldir
    call ec_root
    ld hl,human_undo
human_commit:
    call turn_apply
    ld a,(turn_action)
    or a
    jp nz,book_finish
    call live_snapshot ; publish the accepted human move before root/search
search_arena: equ 29907
turn_search:
    call ec_root
    call clock_checkpoint
    call lv_prepare
    ld hl,(lv_soft)
    ld (sc_budget),hl
    ld a,(lv_level)
    ld (sc_level),a
    ld hl,search_arena
    ld de,turn_arena_end
    ld a,20                     ; original upper depth, bounded by arena
    call sc_search
    ld a,(sc_status)
    ld (turn_status),a
    cp 1
    jr z,turn_selected
    cp 2
    jr z,turn_terminal
    cp 4
    jr z,turn_terminal
    call clock_restore
    ld a,3
    ld (turn_status),a
    ld a,(turn_action)
    or a
    ret nz
    ld hl,human_undo
    jp ec_unmake_selected        ; restores board AND evaluator; no journal write
turn_terminal:
    call clock_restore
    ld a,(turn_action)
    or a
    ret nz
    jp history_append
turn_selected:
    ld a,(turn_action)
    or a
    call z,history_append
computer_commit:
    ld de,human_undo
    call ec_make_selected
    call history_append
    call lv_poll
    jp lv_commit
; AUTO-only. Z=miss, NZ=HL points to a true native legal move.
book_lookup:
    ld hl,(history_base)
    ld a,h
    or l
    jr nz,book_miss
    ld de,history
    ld hl,(history_next)
    sbc hl,de
    jr z,book_white
    ld a,l
    xor 20
    or h
    jr nz,book_miss
    ld hl,(history)
    ld de,0x3212
    sbc hl,de
    ld a,h
    cp l
    jr nz,book_miss
    ld a,l
    cp 3
    jr nc,book_miss
    call book_mix
    and 2
    add a,0x42                  ; c5/e5 were authenticated for all three roots
    jr book_coords
book_white:
    call book_mix
    and 15                        ; five recommended roots get a second slot
    cp 11
    jr c,book_white_index
    sub 11
book_white_index:
    ld e,a
    ld d,0
    ld hl,book_roots
    add hl,de
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    jr book_store_coords
book_coords:
    ld d,a
    xor 32
    ld e,a
book_store_coords:
    ld (src_sq),de              ; dst_sq immediately follows src_sq
    xor a
    ld (ui_promo),a
    call ui_legal
    ld a,b
    or c
    ret
book_miss:
    xor a
    ret
book_mix:
    ld hl,(frames)
    ld a,l
    rrca
    xor l
    xor h
    ret
book_finish:
    ld a,1
    ld (turn_status),a
    call clock_checkpoint
    call lv_prepare             ; period rollover uses the normal account
    call history_append
    call clock_cancel_timer     ; HL=0; do not make a search clock poll
    jp lv_commit                ; count this computer move, charge zero seconds
book_roots:
    defb 20,52,19,51,18,50,6,37,21,53,17,33,17,49,22,38,19,35,1,34,20,36
book_end:

turn_load:
    ld hl,(context_promo)
    push hl
    ld hl,ev_early
    ld bc,40
    call turn_zero
    ld hl,ev_zp_base
    ld bc,96
    call turn_zero
    ld hl,context_zp+32
    ld bc,context_bulk-context_zp-32
    call turn_zero
    ld hl,context_bulk+64
    ld bc,ev_route_base-context_bulk-64+1
    call turn_zero
    pop hl
    ld (context_promo),hl
    ret
turn_zero:
    xor a
turn_fill:
    ld (hl),a
    ld d,h
    ld e,l
    inc de
    dec bc
    ldir
    ret

turn_apply:
    ld de,human_undo
    call mg_make
    ld hl,human_undo
    ld a,1
    jp ec_transition_selected


; Append from human_undo, ec_journal, clock_before. Leaves the core intact.
history_append:
    ld hl,(history_next)
    ld de,history_limit
    or a
    sbc hl,de
    jr nz,history_append_room
    ld hl,history+20
    ld de,history
    ld bc,(HIST_PLIES-1)*20
    ldir
    ld hl,(history_base)
    inc hl
    ld a,h
    or l
    jr nz,history_store_base
    dec hl
history_store_base:
    ld (history_base),hl
    ex de,hl
    jr history_append_at
history_append_room:
    add hl,de
history_append_at:
    ex de,hl
    ld hl,human_undo
    ld bc,9
    ldir
    ld hl,ec_journal
    ld c,8
    ldir
    ld hl,clock_before
    ld c,3
    ldir
    ld (history_next),de
    ret

history_undo:
    ld hl,(history_next)
    ld de,history
    or a
    sbc hl,de
    ret z
    add hl,de
    ld de,-20
    add hl,de
    ld (history_next),hl
    call turn_load
    call ec_root
    ld hl,(history_next)
    push hl
    ld de,9
    add hl,de
    ld de,ec_journal
    ld bc,8
    ldir
    ld de,clock_before
    ld c,3
    ldir
    call clock_restore
    pop hl
    call ec_unmake_selected
    ld a,6
    ld (turn_status),a
    ret

; Explicit level change resets any retained pre-level snapshot to the
; new pristine clock. Undo can never reenter a discarded clock segment.
clock_select:
    call lv_select
    call clock_checkpoint
    ld de,history+17
clock_select_loop:
    ld hl,clock_before
    ld bc,3
    ldir
    ld hl,17
    add hl,de
    ex de,hl
    ld a,e
    cp 255&(history_limit+17)
    jr nz,clock_select_loop
    jr clock_cancel_timer
clock_checkpoint:
    ld hl,(lv_bank)
    ld (clock_before),hl
    ld a,(lv_moves)
    ld (clock_before+2),a
    ret
clock_restore:
    ld hl,(clock_before)
    ld (lv_bank),hl
    ld a,(clock_before+2)
    ld (lv_moves),a
clock_cancel_timer:
    xor a
    ld (tm_key),a
    jp lv_clock_start
history_base: defw 0

turn_action: defb 0
history_next: defw history
; history and its matching journal live outside the SAVEd payload.
live_top:
    ld a,r
    ld bc,0x0b01                ; leading HALT and ten visible rows
    ld a,0xf5
    call 0x02b5
live_lower:
    ld ix,live_gap
    ld a,-111                   ; first border interval replaces 14*8 lines
    jr live_border
live_board_top:
    ; Same 26 T-state first-fetch setup as live_top. D_FILE still points
    ; to live_banks; setting bit 4 jumps over the padded title character row.
    set 4,l
    ld bc,0x0a01
    ld a,b
    cpl
    call 0x02b5
    jr live_lower
live_gap:
    ld ix,live_bottom
    ld a,(0x4028)
    neg
    inc a
live_border:
    ex af,af'
    out (0xfe),a
    jp 0x02a4

; $0220 saves the current primary registers a second time and runs the
; original FRAMES/keyboard/VSYNC code. Once that copy is restored, re-arm
; our top continuation (the stock code just loaded $0281 into IX).
live_bottom:
    ld (nmi_iy),iy
    ld iy,0x4000
    call 0x0220
    ld ix,live_top
    ld a,(live_thinking)
    or a
    jr z,live_idle_top
; The ROM has already scanned/debounced the full matrix and set the
; start-of-frame phase. Consume its result here, without a second call.
tm_key_capture:
    ld a,(cdflag)
    and 1                       ; clears carry for the exact LAST_K comparison
    jr z,live_search_top
    ld hl,(last_k)
    ld de,0xdffb                ; unshifted T, as before
    sbc hl,de
    jr nz,live_search_top
    ld (tm_key),a
after_key_latch:
live_search_top:
    ex af,af'
    sub 8
    ex af,af'
    ld ix,live_board_top
live_idle_top:
    ld iy,(nmi_iy)
    jp 0x02a4
nmi_iy: defw 0

; Stock ZX81 text board. The field marker beside the letter is invariant.
text_arm:
    call rom_slow
    ld ix,live_top
    ret
live_search_begin:
    ld hl,0x0100
    ld (tm_key),hl               ; publish the stop latch and active state atomically
    ld h,l
    ld (live_digit-1),hl
    ld de,text_recent-33
    ld b,5
    jp text_move_row
live_search_end:
    xor a
icon_set:
    ld (live_thinking),a
    ret

live_snapshot:
    push iy
    ld iy,0x4000
    call rom_fast
live_fast_paint:
    ld de,text_rows+2
    ld hl,mg_board+56
    ld c,8
text_rank:
    ld b,8
text_file:
    ld a,(hl)
    inc hl
    inc a
    jr z,text_empty
    push hl
    push bc
    ld c,a
    ld b,0
    ld hl,live_piece_glyphs-1
    add hl,bc
    ld a,(hl)
    pop bc
    pop hl
    jr text_store
text_empty:
    inc de
    ld a,(de)                   ; mirror the permanent field marker
    dec de
text_store:
    ex de,hl
    cp (hl)
    jr z,text_same
    ld (hl),a
text_same:
    inc hl
    inc hl
    ex de,hl
    djnz text_file
    dec c
    jr z,text_status
    ld a,l
    sub 16
    ld l,a
    jr nc,text_row_address
    dec h
text_row_address:
    ld a,c
    push bc
    ex de,hl
    ld bc,17                    ; remaining five rows have 33-byte stride
    cp 5
    jr c,text_row_wide
    ld c,3                      ; ranks 7 and 6 have 19-byte stride
    cp 7
    jr nz,text_row_wide
    ld c,8                      ; rank 8 has 24-byte stride
text_row_wide:
    add hl,bc
    ex de,hl
    pop bc
    jr text_rank
text_status:
    call text_moves
    ld a,(lv_level)
    add a,28
    ld h,a
    ld l,49
    ld (live_digit-1),hl
    ld hl,text_legend_data
    ld de,text_legend
    ld bc,10
    ldir
    ld hl,live_banks
    ld (0x400c),hl
live_paint_armed:
    call text_arm
    pop iy
    ret

; The retained real-move journal is read only. The panel lists the four
; halfmoves in order; an uncommitted input during search is not a list entry.
text_moves:
    ld hl,(history_base)
    srl h
    rr l
    sbc a,a
    and 1
    inc hl
    ld (text_number),hl
    ld hl,history
    ld de,text_recent
    ld (text_side),a
    ld b,4
text_move_row:
    push bc
    push de
    push hl
    ld b,14
    xor a
text_move_clear:
    ld (de),a
    inc de
    djnz text_move_clear
    pop hl
    pop de
    push de
    ld a,h                      ; HL=0 for the five clearing-only rows
    or a
    jr z,text_move_next
    call list_has_move
    jr z,text_move_next
    push hl
    ld hl,(text_number)
    push de
    call list_number_digits
    pop hl
    ld b,4                     ; suppress leading zeros, but never the units digit
text_move_pad:
    ld a,(hl)
    cp 28
    jr nz,text_move_label
    ld (hl),0
    inc hl
    djnz text_move_pad
text_move_label:
    ld a,(text_side)
    or a
    ld a,60                    ; W
    jr z,text_move_flip
    ld a,39                    ; B
    ld hl,(text_number)
    inc hl
    ld (text_number),hl
text_move_flip:
    ld (de),a
    inc de
    xor a
    ld (de),a
    inc de
    ld a,(text_side)
    xor 1
    ld (text_side),a
    pop hl
    call list_move
text_move_next:
    pop de
    push hl
    ld hl,33
    add hl,de
    ex de,hl
    pop hl
    pop bc
    djnz text_move_row
    ret
text_legend_data:
    defb 49,38,56,57,0,50,52,59,42,56
text_number: equ 16493
text_side: equ 16495

LIVE_THINK: equ live_icon-live_banks
LIVE_SIZE: equ live_banks_end-live_banks

; ROM-glyph modal window, generated in borrowed evaluator memory in FAST.
list_dfile: equ turn_arena
; Header 31 + at most 58 move-row bytes + 19 newlines + 2 counter bytes.
; Four plies can occupy three rows when the first move is Black.
list_ext_end: equ list_dfile+LIST_BYTES
list_number: equ list_ext_end-2
list_open:
    call rom_fast
list_fast_open:
    ld hl,(0x400c)
    push hl
    call list_page
    ld hl,list_dfile
    ld (0x400c),hl
list_text_armed:
    call text_arm
list_up:
    call key_sample
    jr nz,list_up
list_down:
    call key_sample
    jr z,list_down
    ld a,(cdflag)
    rra
    jr nc,list_down
    call rom_decode
    jr nc,list_up
    ld a,(hl)
    cp 118
    jr nz,list_up
list_exit_up:
    call key_sample
    jr nz,list_exit_up
    call rom_fast
list_fast_close:
    pop hl
    ld (0x400c),hl
list_board_armed:
    jp text_arm

list_page:
    ld hl,list_header
    ld de,list_dfile
    ld bc,list_header_end-list_header
    ldir
    ld hl,(history_base)
    srl h
    rr l
    inc hl
    ld (list_number),hl
    sbc a,a                         ; initial fragment: Black only
    ld hl,history
    ld b,3
list_row:
    push bc
    push af
    call list_has_move
    jr z,list_empty
    push hl
    ld hl,(list_number)
    push hl
    inc hl
    ld (list_number),hl
    pop hl
    call list_number_digits
    xor a
    ld (de),a
    inc de
    pop hl
    pop af
    or a
    jr z,list_white
    ld b,8
list_white_blank:
    xor a
    ld (de),a
    inc de
    djnz list_white_blank
    jr list_black
list_white:
    call list_move
    call list_has_move
    jr z,list_row_end
    xor a
    ld (de),a
    inc de
list_black:
    call list_move
    jr list_row_end
list_empty:
    pop af
list_row_end:
    ld a,118
    ld (de),a
    inc de
    pop bc
    xor a
    djnz list_row
    ld b,19
    ld a,118
list_blank:
    ld (de),a
    inc de
    djnz list_blank
    ret
list_has_move:
    ld bc,(history_next)
    ld a,h
    cp b
    ret nz
    ld a,l
    cp c
    ret
list_number_digits:
    ld bc,-10000
    call list_digit
    ld bc,-1000
    call list_digit
    ld bc,-100
    call list_digit
    ld bc,-10
    call list_digit
    ld a,l
    add a,28
    ld (de),a
    inc de
    ret
list_digit:
    ld a,27
list_digit_loop:
    inc a
    add hl,bc
    jr c,list_digit_loop
    or a
    sbc hl,bc
    ld (de),a
    inc de
    ret
live_banks:
    defb 118,0,0,56,38,55,44,52,51,0,46,46,46,0,0,0
live_title_end:
    defb 118,0,0,38,0,39,0,40,0,41,0,42,0,43,0,44,0,45,118
text_rows:
    defb 36,0,0,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8,0,0,0,49
live_digit: defb 29
    defb 118
    defb 35,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8,0,0
live_icon: defb 118
    defb 34,0,0,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8
live_icon_low: defb 118
    defb 33,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8,0,0,0,0,0
text_legend:
    defs 10
    defb 0,118
    defb 32,0,0,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8
text_recent:
    defb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,118
    defb 31,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8,0,0

    defb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,118
    defb 30,0,0,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8

    defb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,118
    defb 29,0,8,8,0,0,8,8,0,0,8,8,0,0,8,8,0,0

    defb 0,0,0,0,0,0,0,0,0,0,0,0,0,0,118
live_banks_end:

list_move:
    ld a,(hl)
    call list_square
    inc hl
    ld b,(hl)
    inc hl
    ld c,(hl)
    inc hl
    inc hl
    ld a,(hl)
    inc a
    ld a,22
    jr z,list_separator
    ld a,61
list_separator:
    ld (de),a
    inc de
    ld a,b
    call list_square
    push hl
    ld a,c
    rrca
    ld c,a
    ld b,0
    ld hl,list_promos
    add hl,bc
    ld a,(hl)
    ld c,a
    or a
    jr z,list_suffix
    ld a,20
list_suffix:
    ld (de),a
    inc de
    ld a,c
    ld (de),a
    inc de
    pop hl
    ld bc,16
    add hl,bc
    ret
list_square:
    push af
    and 7
    add a,38
    ld (de),a
    inc de
    pop af
    rrca
    rrca
    rrca
    rrca
    and 7
    add a,29
    ld (de),a
    inc de
    ret
list_promos: defb 0,51,0,54,55,39
list_header:
    defb 118,50,52,59,42,0,49,46,56,57,118,51,52,0,0,0,0,60,45,46,57,42,0,0,0,39,49,38,40,48,118
list_header_end:

ui_end:
ev_root:
    call ov_load
    ld hl,v838d
    jr public_normal
ev_leaf:
    ld hl,v6fbf
    jr public_normal
ev_pst_add:
    ld hl,v6751
    jr public_pst
ev_pst_remove:
    ld hl,v6776
public_pst:
    jr public_common
public_normal:
    ld bc,0
public_common:
    push iy
    ld iy,ev_zp_base+128
    ld de,public_exit
    push de
    ld d,0
    xor a
    scf
    jp (hl)
public_exit:
    pop iy
    ret
v6349:
    ld a,0
    jr cover_tail_1

v689d:
    ld a,1
cover_tail_1:
    ld (ev_route),a
    ret
ptrbe:
    push af
    ld hl,(ev_zp_base+190)
    dec h
    jp outline_056
ptrb8:
    push af
    ld hl,(ev_zp_base+184)
    jp outline_056
ptrfc:
    push af
    ld hl,(ev_zp_base+252)
    ld e,c
    add hl,de
    ld de,t783f-30783
    add hl,de
    ld d,0
    pop af
    ret
v6444:
    ld a,(ev_zp_base+201)
    ld e,c
    ld hl,ev_bulk_base+448
    add hl,de
    cp (hl)
    ret c
    jr nz,v6456
    ld e,c
    ld hl,ev_bulk_base+416
    add hl,de
    ld a,(hl)
    cp (iy+72)
    ret nc
    ld a,(ev_zp_base+201)
v6456:
    ld e,c
    ld hl,ev_bulk_base+450
    call outline_036
v645e:
    ret
v6484:
    xor a
    ld e,c
    ld hl,ev_material_high+31
    call outline_036
    xor 255
    ld e,c
    ld hl,ev_bulk_base+417
    add hl,de
    ld (hl),a
    ld a,(ev_zp_base+201)
    ld e,c
    ld hl,ev_bulk_base+450
    add hl,de
    ld (hl),a
    xor 255
    ld e,c
    ld hl,ev_bulk_base+449
    add hl,de
    ld (hl),a
    ret
v6751:
    call outline_005
    ld b,a
    call outline_003
    scf
    call ptrbe
    ld a,(hl)
    inc a
    dec a
    jp m,v676c
    call outline_072
    jr c,v67a0
    jr nc,v679e
v676c:
    call outline_072
    jr nc,v67a0
    dec (iy+75)
    jr c,v67a0
v6776:
    call outline_005
    ld b,a
    call outline_003
    call ptrbe
    ld a,(hl)
    or a
    jp m,v6795
    call outline_027
    jr nc,v67a0
    dec (iy+75)
    jr c,v67a0
v6795:
    call outline_027
    jr c,v67a0
v679e:
    inc (iy+75)
v67a0:
    ld e,a
    ld a,b
    cp 2
    ld a,e
    jr c,v67a9
    ld a,(ev_zp_base+6)
    or a
    jr nz,v67c5
    ret
v67a9:
    ld a,c
    call outline_067
    ld e,b
    ld hl,t6100+216
    add hl,de
    or (hl)
    ld (ev_zp_base+248),a
    ld a,c
    and 15
    ld b,a
    call cover_fact_82




    ld b,(iy+120)
    call outline_039
    xor (hl)
    call outline_039
    ld (hl),a
v67c2:
    inc (iy-102)
    ret
v67c5:
    ld a,b
    srl a
    cp 2
    jr z,v67c2
    ret
v6fbf:
    ld a,(ev_zp_base+139)
    or a
    jr nz,v6fcd
    ld a,(ev_zp_base+202)
    ld (ev_zp_base+200),a
    ld a,(ev_zp_base+203)
    or a
    ld (ev_zp_base+201),a
    jr nz,v6fde
v6fcd:
    ld a,(ev_zp_base+202)
    call outline_063
    ld (ev_zp_base+200),a
    ld a,(ev_zp_base+203)
    cpl
    ccf
    adc a,0
    ld (ev_zp_base+201),a
v6fde:
    xor a
    call outline_043
    ld (ev_zp_base+9),a
    ld a,(ev_zp_base+6)
    or a
    jr z,v7032
    ld b,7
v6ff0:
    inc b
    call outline_021
    jp m,v6ff0
    ld e,a
    ld a,b
    cp 15
    ld a,e
    jr nz,v700b
    ld b,7
v6ffb:
    call outline_021
    jp m,v7004
    call outline_005
    or a
    jr nz,v700b
v7004:
    dec b
    jp p,v6ffb
    ld a,128
    ld (ev_zp_base+7),a
v700b:
    ld b,23
v700d:
    inc b
    call outline_021
    jp m,v700d
    ld e,a
    ld a,b
    cp 31
    ld a,e
    jr nz,v7029
    ld b,7
v7018:
    call outline_015
    jp m,v7022
    ld e,b
    ld hl,ev_bulk_base+304
    add hl,de
    ld c,(hl)
    dec c
    jr nz,v7029
v7022:
    dec b
    jp p,v7018
    ld a,128
    ld (ev_zp_base+8),a
v7029:
    call v71a2
    ld a,(ev_zp_base+6)
    xor (iy-119)
    ld (ev_zp_base+9),a
v7032:
    call outline_045
    jp p,v7081
    call outline_006
    jr c,v7078
    jr nz,v7052
    call outline_050
    jr nc,v7078
v7052:
    ld a,(ev_zp_base+4)
    add a,64
    ccf
    ld (ev_zp_base+248),a
    ld a,(ev_zp_base+5)
    ccf
    adc a,0
    call outline_061
    sub (iy+72)
    ld (ev_zp_base+248),a
    ld a,(ev_zp_base+249)
    call outline_048
    jr c,v7078
    jr nz,v7081
    call outline_017
    jr c,v7081
v7078:
    ld a,(ev_zp_base+7)
    or (iy-120)
    jr nz,v70e8
    jp v7141
v7081:
    xor a
    ld (ev_zp_base+248),a
    ld b,7
    ld a,(ev_zp_base+139)
    or a
    jr z,v7090
    call v77d9
    jp m,v7093
v7090:
    call v780c
v7093:
    ld b,(iy+120)
    inc b
    dec b
    jr z,v70a5
    ld a,(ev_zp_base+200)
    ld e,b
    ld hl,t6100+23
    add hl,de
    sbc a,(hl)
    call outline_062
    sbc a,0
    ld (ev_zp_base+201),a
v70a5:
    ld a,(ev_zp_base+7)
    or (iy-120)
    jr nz,v70e8
    ld a,(ev_zp_base+26)
    or a
    jr z,v70eb
    call outline_045
    jp p,v70e8
    call outline_006
    jp c,v7141
    jr nz,v70cf
    call outline_050
    jp nc,v7141
v70cf:
    ld a,(ev_zp_base+4)
    sub (iy+72)
    ld (ev_zp_base+248),a
    ld a,(ev_zp_base+5)
    call outline_048
    jr c,v7141
    jr nz,v70e8
    call outline_017
    jr nc,v7141
v70e8:
    call v71f3
v70eb:
    ld a,(ev_zp_base+139)
    or a
    jr nz,v70ff
    ld a,(ev_zp_base+200)
    add a,(iy-116)
    ccf
    call outline_062
    ccf
    adc a,(iy-115)
    ld (ev_zp_base+201),a
    jr v710c
v70ff:
    ld a,(ev_zp_base+200)
    sub (iy-116)
    call outline_062
    sbc a,(iy-115)
    ld (ev_zp_base+201),a
v710c:
    ld a,(ev_zp_base+28)
    or (iy-99)
    jr nz,v7141
    ld a,(ev_zp_base+12)
    ld (ev_zp_base+250),a
    ld a,(ev_zp_base+13)
    or a
    ld (ev_zp_base+251),a
    jp p,v712d
    ld a,(ev_zp_base+250)
    call outline_063
    ld (ev_zp_base+250),a
    ld a,(ev_zp_base+251)
    cpl
    ccf
    adc a,0
    ld (ev_zp_base+251),a
v712d:
    cp (iy-123)
    jr c,v7141
    jr nz,v7139
    ld a,(ev_zp_base+250)
    cp (iy-124)
    jr c,v7141
v7139:
    ld hl,(ev_zp_base+250)
    ld (ev_zp_base+4),hl
    ld a,h
v7141:
    ld hl,ev_zp_base+9
    bit 7,(hl)
    jr nz,v714d
    bit 6,(hl)
    jr z,v7165
    jr v7147
v7147:
    ld a,(ev_zp_base+139)
    or a
    jr nz,v7159
    jr z,v7153
v714d:
    bit 6,(hl)
    jr nz,v715d
    ld a,(ev_zp_base+139)
    or a
    jr z,v7159
v7153:
    ld a,(ev_zp_base+201)
    or a
    jp p,v7165
    jp m,v715d
v7159:
    ld a,(ev_zp_base+201)
    or a
    jp m,v7165
v715d:
    ld a,128
    ld (ev_zp_base+201),a
    xor a
    ld (ev_zp_base+200),a
v7165:
    ld c,(iy+12)
    ld a,(ev_zp_base+200)
    ld e,c
    ld hl,ev_bulk_base+319
    add hl,de
    ld (hl),a
    call outline_063
    ld (ev_zp_base+248),a
    ld a,(ev_zp_base+201)
    ld e,c
    ld hl,ev_bulk_base+351
    push af
    add hl,de
    pop af
    ld (hl),a
    cpl
    ccf
    adc a,0
    ld e,c
    ld hl,ev_material_high+31
    add hl,de
    ld b,(hl)
    inc b
    dec b
    jp p,v719c
    ld e,c
    ld hl,ev_bulk_base+449
    add hl,de
    cp (hl)
    jr c,v7199
    jr nz,v718f
    call outline_017
    jr nc,v7199
v718f:
    ld e,a
    ld a,c
    cp 31
    ld a,e
    jr nc,v7199
    call v6444
    jp v689d
v7199:
    jp v6349
v719c:
    call v6484
    jp v689d
v71a2:
    ld b,7
v71a4:
    call outline_021
    jp p,v71c9
    dec b
    jp p,v71a4
    xor a
    ld (ev_zp_base+249),a
    ld b,6
v71b1:
    ld a,b
    add a,104
    call outline_022
    jp p,v71b1
    ld a,(ev_zp_base+249)
    xor 127
    cp 5
    jr c,v71c5
    cp 8
    jr nz,v71c9
v71c5:
    ld a,64
    ld (ev_zp_base+9),a
v71c9:
    ld b,7
v71cb:
    call outline_015
    ret p
    dec b
    jp p,v71cb
    xor a
    ld (ev_zp_base+249),a
    ld b,6
v71d8:
    ld a,b
    add a,120
    call outline_022
    jp p,v71d8
    ld a,(ev_zp_base+249)
    xor 127
    cp 5
    jr c,v71ec
    cp 8
    ret nz
v71ec:
    ld a,(ev_zp_base+9)
    or 128
    ld (ev_zp_base+9),a
v71f2:
    ret
v71f3:
    xor a
    ld (ev_zp_base+26),a
    ld (ev_zp_base+253),a
    ld hl,(ev_zp_base+234)
    ld (ev_zp_base+12),hl
    ld a,h
    xor a
    ld (ev_bulk_base+478),a
    ld c,6
v7208:
    ld (ev_zp_base+248),a
    call cover_fact_26


    and (hl)
    jr z,v7221
    ld (ev_zp_base+249),a
    ld hl,ev_bulk_base+478
    or (hl)
    ld (ev_bulk_base+478),a
    call pawn_down2
v7221:
    call outline_037
    dec c
    jr nz,v7208
    ld (ev_zp_base+30),a
    srl a
    and (iy-98)
    cpl
    and (iy-98)
    ld (ev_zp_base+249),a
    ld a,(ev_zp_base+30)
    add a,a
    and (iy-98)
    cpl
    and (iy+121)
    ld (ev_bulk_base+472),a
    jr z,v7264
    ld (ev_zp_base+249),a
    ld hl,ev_bulk_base+478
    and (hl)
    ld (ev_zp_base+252),a
    call pawn_down2
    ld a,(ev_zp_base+252)
    or a
    jr z,v7264
v7257:
    ld a,(ev_zp_base+253)
    sub 4
    ld (ev_zp_base+253),a
v725e:
    ld hl,ev_zp_base+252
    srl (hl)
    ccf
    jr c,v725e
    jr nz,v7257
v7264:
    ld c,0
    ld hl,ev_zp_base+248
    ld (hl),c
    inc c
v7269:
    call outline_037
    ld (ev_zp_base+248),a
    srl a
    call outline_073
    call outline_061
    add a,a
    call outline_073
    and (iy+121)
    jr z,v72b0
    ld (ev_zp_base+249),a
    ld (ev_zp_base+252),a
    call pawn_down1
    xor a
    ld hl,ev_zp_base+249
    ld (hl),c
v7296:
    call cover_fact_31


    or (hl)
    inc c
    ld e,a
    ld a,c
    cp 7
    ld a,e
    jr c,v7296
    call outline_051
    jr z,v72b0
    ld (ev_zp_base+249),a
    call pawn_down1
v72b0:
    inc c
    ld e,a
    ld a,c
    cp 7
    ld a,e
    jr c,v7269
    xor a
    ld (ev_zp_base+248),a
    ld (ev_bulk_base+454),a
    ld (ev_bulk_base+474),a
    ld (ev_bulk_base+476),a
v72c2:
    call outline_038
    ld (ev_zp_base+248),a
    dec c
    call outline_013
    call cover_fact_26


    and (hl)
    jr z,v72df
    call v7573
    jr z,v72ef
v72df:
    ld a,(ev_zp_base+6)
    or a
    jr z,v72ef
    ld a,(ev_zp_base+248)
    xor 255
    call cover_fact_26


    and (hl)
    call nz,v7611
v72ef:
    ld a,c
    or a
    jr nz,v72c2
    ld a,(ev_bulk_base+474)
    or a
    jr z,v7300
    call v775f
    ld a,c
    add a,(iy+125)
    ld (ev_zp_base+253),a
v7300:
    xor a
    ld c,6
    ld (ev_bulk_base+479),a
v7307:
    ld (ev_zp_base+248),a
    call cover_fact_31


    and (hl)
    jr z,v7320
    ld (ev_zp_base+249),a
    ld hl,ev_bulk_base+479
    or (hl)
    ld (ev_bulk_base+479),a
    call pawn_up2
v7320:
    call outline_038
    dec c
    jr nz,v7307
    ld (ev_zp_base+31),a
    srl a
    and (iy-97)
    cpl
    and (iy-97)
    ld (ev_zp_base+249),a
    ld a,(ev_zp_base+31)
    add a,a
    and (iy-97)
    cpl
    and (iy+121)
    ld (ev_bulk_base+473),a
    jr z,v7363
    ld (ev_zp_base+249),a
    ld hl,ev_bulk_base+479
    and (hl)
    ld (ev_zp_base+252),a
    call pawn_up2
    ld a,(ev_zp_base+252)
    or a
    jr z,v7363
v7356:
    ld a,(ev_zp_base+253)
    add a,4
    ld (ev_zp_base+253),a
v735d:
    ld hl,ev_zp_base+252
    srl (hl)
    ccf
    jr c,v735d
    jr nz,v7356
v7363:
    ld c,6
    xor a
    ld (ev_zp_base+248),a
v7369:
    call outline_038
    ld (ev_zp_base+248),a
    srl a
    call outline_074
    call outline_061
    add a,a
    call outline_074
    and (iy+121)
    jr z,v73ae
    ld (ev_zp_base+249),a
    ld (ev_zp_base+252),a
    call pawn_up1
    xor a
    ld hl,ev_zp_base+249
    ld (hl),c
v7396:
    call cover_fact_26


    or (hl)
    dec c
    jr nz,v7396
    call outline_051
    jr z,v73ae
    ld (ev_zp_base+249),a
    call pawn_up1
v73ae:
    dec c
    jr nz,v7369
    xor a
    ld (ev_zp_base+248),a
    ld (ev_bulk_base+475),a
    ld (ev_bulk_base+463),a
    ld (ev_bulk_base+477),a
v73be:
    call outline_037
    ld (ev_zp_base+248),a
    inc c
    call outline_013
    call cover_fact_31


    and (hl)
    jr z,v73db
    call v7665
    jr z,v73eb
v73db:
    ld a,(ev_zp_base+6)
    or a
    jr z,v73eb
    ld a,(ev_zp_base+248)
    xor 255
    call cover_fact_31


    and (hl)
    call nz,v7706
v73eb:
    ld e,a
    ld a,c
    cp 7
    ld a,e
    jr c,v73be
    ld c,0
    ld a,(ev_bulk_base+475)
    or a
    jr z,v7402
    call v775f
    ld hl,ev_zp_base+248
    ld (hl),c
    ld a,(ev_zp_base+253)
    sub (iy+120)
    ld (ev_zp_base+253),a
v7402:
    xor a
    ld hl,ev_zp_base+253
    sla (hl)
    ccf
    jr c,v740a
    ld a,255
v740a:
    ld (ev_zp_base+254),a
    ld hl,ev_zp_base+254
    ccf
    rl (hl)
    ld hl,ev_zp_base+253
    sla (hl)
    ccf
    ld hl,ev_zp_base+254
    ccf
    rl (hl)
    ld a,(ev_zp_base+12)
    add a,(iy+125)
    ccf
    ld (ev_zp_base+12),a
    ld a,(ev_zp_base+13)
    ccf
    adc a,(iy+126)
    ld (ev_zp_base+13),a
    ld a,(ev_zp_base+6)
    or a
    ret z
v7424:
    ld c,(iy-100)
    inc c
    dec c
    jr z,v743b
    inc (iy-102)
    ld e,c
    ld hl,t6f97+33
    add hl,de
    ld a,(hl)
    add a,(iy-116)
    ccf
    ld (ev_zp_base+12),a
    ld e,c
    ld hl,t6f97+27
    push af
    add hl,de
    pop af
    ld a,(hl)
    ccf
    adc a,(iy-115)
    ld (ev_zp_base+13),a
    inc (iy-102)
v743b:
    ld c,(iy-99)
    inc c
    dec c
    jr z,v7452
    inc (iy-102)
    ld a,(ev_zp_base+12)
    ld e,c
    ld hl,t6f97+33
    add hl,de
    sbc a,(hl)
    ld (ev_zp_base+12),a
    ld a,(ev_zp_base+13)
    ld e,c
    ld hl,t6f97+27
    push af
    add hl,de
    pop af
    sbc a,(hl)
    ld (ev_zp_base+13),a
    inc (iy-102)
v7452:
    ld hl,ev_bulk_base+454
    ld b,(hl)
    inc b
    dec b
    jr z,v7468
    ld a,(ev_bulk_base+463)
    or a
    jr nz,v7468
    ld a,(ev_zp_base+7)
    or a
    jr z,v7468
    ld a,(ev_zp_base+8)
    or a
    jr z,v7468
    ld a,(ev_zp_base+28)
    or a
    jr z,v746b
v7468:
    jp v74e3
v746b:
    ld a,(ev_bulk_base+455)
    and 7
    jr z,v74b4
    cp 7
    jr z,v74c6
    ld a,(ev_zp_base+127)
    and 240
    ld (ev_zp_base+248),a
    ld a,(ev_bulk_base+455)
    and 240
    cp (iy+120)
    jr c,v748b
    jr nz,v74df
    ld a,(ev_zp_base+139)
    or a
    jr z,v74df
v748b:
    ld a,(ev_bulk_base+455)
    cp 64
    jr c,v7498
    and 7
    or 96
    jr nz,v749b
v7498:
    add a,32
v749b:
    cp (iy-17)
    jr z,v74df
    ld b,a
    inc b
    ld e,a
    ld a,b
    cp (iy-17)
    ld a,e
    jr z,v74df
    ld b,a
    dec b
    ld e,a
    ld a,b
    cp (iy-17)
    ld a,e
    jr z,v74df
    cp 96
    jr nc,v74e3
    add a,16
    jr nz,v749b
v74b4:
    ld a,(ev_zp_base+127)
    and 15
    jr z,v74da
    ld a,(ev_zp_base+111)
    cp 113
    jr z,v74df
    cp 97
    jr z,v74df
    jr nz,v74e3
v74c6:
    ld a,(ev_zp_base+127)
    and 15
    cp 7
    jr z,v74da
    ld a,(ev_zp_base+111)
    cp 118
    jr z,v74df
    cp 102
    jr z,v74df
    jr nz,v74e3
v74da:
    dec (iy-115)
    jr v74e3
v74df:
    inc (iy-115)
    inc (iy-115)
v74e3:
    ld hl,ev_bulk_base+463
    ld b,(hl)
    inc b
    dec b
    ret z
    ld a,(ev_bulk_base+454)
    or a
    ret nz
    ld a,(ev_zp_base+7)
    or a
    ret z
    ld a,(ev_zp_base+8)
    or a
    ret z
    ld a,(ev_zp_base+29)
    or a
    jr z,v74fa
v74f9:
    ret
v74fa:
    ld a,(ev_bulk_base+464)
    and 7
    jr z,v7543
    cp 7
    jr z,v7555
    ld a,(ev_zp_base+111)
    and 240
    ld (ev_zp_base+248),a
    ld a,(ev_bulk_base+464)
    and 240
    cp (iy+120)
    jr c,v756e
    jr nz,v751a
    ld a,(ev_zp_base+139)
    or a
    jr nz,v756e
v751a:
    ld a,(ev_bulk_base+464)
    cp 48
    jr nc,v7527
    and 7
    or 16
    jr nz,v752a
v7527:
    sub 32
v752a:
    cp (iy-1)
    jr z,v756e
    ld b,a
    inc b
    ld e,a
    ld a,b
    cp (iy-1)
    ld a,e
    jr z,v756e
    ld b,a
    dec b
    ld e,a
    ld a,b
    cp (iy-1)
    ld a,e
    jr z,v756e
    cp 32
    ret c
    sub 16
    jr nz,v752a
v7543:
    ld a,(ev_zp_base+111)
    and 15
    jr z,v7569
    ld a,(ev_zp_base+127)
    cp 1
    jr z,v756e
    cp 17
    jr z,v756e
    ret nz
v7555:
    ld a,(ev_zp_base+111)
    and 15
    cp 7
    jr z,v7569
    ld a,(ev_zp_base+127)
    cp 6
    jr z,v756e
    cp 22
    jr z,v756e
    ret nz
v7569:
    inc (iy-115)
    jr v7572
v756e:
    dec (iy-115)
    dec (iy-115)
v7572:
    ret
v7573:
    ld (ev_zp_base+249),a
    ld hl,ev_bulk_base+474
    or (hl)
    ld (ev_bulk_base+474),a
    ld a,(ev_zp_base+249)
    ld hl,ev_bulk_base+472
    call outline_014
v758b:
    ld a,(ev_zp_base+6)
    or a
    jr nz,v7593
    ld a,12
    or a
    jr nz,v7596
v7593:
    ld e,c
    ld hl,t6f97+0
    add hl,de
    ld a,(hl)
v7596:
    ld (ev_zp_base+25),a
    xor a
    ld (ev_zp_base+24),a
    ld hl,ev_bulk_base+454
    inc (hl)
    ld hl,ev_bulk_base+454
    ld b,(hl)
v75a2:
    call outline_010
    jr nc,v75ac
    call outline_029
    jr c,v75a2
v75ac:
    ld a,(ev_zp_base+252)
    or (iy+126)
    ld e,b
    ld hl,ev_bulk_base+454
    add hl,de
    ld (hl),a
    ld b,a
    call outline_029
    jr c,v75ba
    call cover_fact_49

v75ba:
    ld a,(ev_zp_base+12)
    add a,(iy-103)
    ccf
    ld (ev_zp_base+12),a
    jr c,v75c5
    inc (iy-115)
v75c5:
    ld hl,ev_zp_base+249
    sla (hl)
    ccf
    call nc,outline_032
v75cd:
    ld hl,ev_zp_base+249
    ccf
    rr (hl)
    ld l,b
    ld h,(ev_bulk_base+0)/256
    ld a,(hl)
    or (iy+29)
    xor (iy+29)
    jr z,v75da
    inc (iy-104)
v75da:
    ld a,(ev_zp_base+6)
    or a
    jr z,v75e8
    ld e,b
    call cover_fact_53


    srl a
    ccf
    call nc,outline_032
v75e8:
    ld b,(iy-104)
    inc b
    dec b
    jr z,v75fe
    call outline_023
v75f2:
    add a,(iy-103)
    ccf
    jr c,v75f9
    inc (iy-115)
v75f9:
    dec b
    jr nz,v75f2
    ld (ev_zp_base+12),a
v75fe:
    ld a,(ev_zp_base+8)
    or a
    jr z,v7609
    ld a,(ev_zp_base+28)
    or a
    call z,v776e
v7609:
    ld a,(ev_zp_base+249)
    or a
    ret z
    jp v758b
v7611:
    call outline_069
v7617:
    call outline_010
    jr c,v7617
    ld a,c
    ld b,a
    xor a
v7621:
    call outline_039
    or (hl)
    dec b
    jr nz,v7621
    call outline_002
    jr z,v7645
    ld a,(ev_zp_base+254)
    and (iy+127)
    jr nz,v764b
    jr z,v7660
v7645:
    and (iy+127)
    cp (iy+126)
    jr nz,v7660
v764b:
    ld a,(ev_zp_base+253)
    ld e,c
    ld hl,t6f97+6
    add hl,de
    adc a,(hl)
    ld (ev_zp_base+253),a
    ld a,(ev_bulk_base+476)
    or a
    jr nz,v7660
    call outline_049
    ld (ev_bulk_base+476),a
v7660:
    ld a,(ev_zp_base+249)
    or a
    jr nz,v7617
    ret
v7665:
    ld (ev_zp_base+249),a
    ld hl,ev_bulk_base+475
    or (hl)
    ld (ev_bulk_base+475),a
    ld a,(ev_zp_base+249)
    ld hl,ev_bulk_base+473
    call outline_014
v767d:
    ld a,(ev_zp_base+6)
    or a
    jr nz,v7685
    ld a,12
    or a
    jr nz,v768b
v7685:
    call outline_064
    ld b,(hl)
    ld e,b
    ld hl,t6f97+0
    add hl,de
    ld a,(hl)
v768b:
    ld (ev_zp_base+25),a
    xor a
    ld (ev_zp_base+24),a
    ld hl,ev_bulk_base+463
    inc (hl)
    ld hl,ev_bulk_base+463
    ld b,(hl)
v7697:
    call outline_010
    jr nc,v76a1
    call outline_029
    jr c,v7697
v76a1:
    ld a,(ev_zp_base+252)
    or (iy+126)
    ld e,b
    ld hl,ev_bulk_base+463
    add hl,de
    ld (hl),a
    ld b,a
    call outline_029
    jr c,v76af
    call cover_fact_49

v76af:
    ld a,(ev_zp_base+12)
    sub (iy-103)
    ld (ev_zp_base+12),a
    jr nc,v76ba
    dec (iy-115)
v76ba:
    ld hl,ev_zp_base+249
    sla (hl)
    ccf
    call nc,outline_032
v76c2:
    ld hl,ev_zp_base+249
    ccf
    rr (hl)
    ld e,b
    ld hl,ev_bulk_base+128
    add hl,de
    ld a,(hl)
    or (iy+30)
    xor (iy+30)
    jr z,v76cf
    inc (iy-104)
v76cf:
    ld a,(ev_zp_base+6)
    or a
    jr z,v76dd
    ld e,b
    call cover_fact_58


    srl a
    ccf
    call nc,outline_032
v76dd:
    ld b,(iy-104)
    inc b
    dec b
    jr z,v76f3
    call outline_023
v76e7:
    sub (iy-103)
    jr nc,v76ee
    dec (iy-115)
v76ee:
    dec b
    jr nz,v76e7
    ld (ev_zp_base+12),a
v76f3:
    ld a,(ev_zp_base+7)
    or a
    jr z,v76fe
    ld a,(ev_zp_base+29)
    or a
    call z,v77a2
v76fe:
    ld a,(ev_zp_base+249)
    or a
    ret z
    jp v767d
v7706:
    call outline_069
v770c:
    call outline_010
    jr c,v770c
    ld a,c
    ld b,a
    xor a
v7716:
    ld e,b
    ld hl,ev_bulk_base+488
    add hl,de
    or (hl)
    inc b
    ld e,a
    ld a,b
    cp 7
    ld a,e
    jr nz,v7716
    call outline_002
    jr z,v773c
    ld a,(ev_zp_base+254)
    and (iy+127)
    jr nz,v7742
    jr z,v775a
v773c:
    and (iy+127)
    cp (iy+126)
    jr nz,v775a
v7742:
    call outline_064
    ld b,(hl)
    ld a,(ev_zp_base+253)
    ld e,b
    ld hl,t6f97+6
    add hl,de
    sbc a,(hl)
    ld (ev_zp_base+253),a
    ld a,(ev_bulk_base+477)
    or a
    jr nz,v775a
    call outline_049
    ld (ev_bulk_base+477),a
v775a:
    ld a,(ev_zp_base+249)
    or a
    jr nz,v770c
    ret
v775f:
    ret z
    srl a
    ccf
    jr c,v775f
    srl a
    ccf
    jr c,v775f
    ld c,1
    srl a
    ccf
    jr c,v775f
    inc c
v776d:
    ret
v776e:
    ld a,(ev_zp_base+127)
    and 240
    sub (iy+126)
    jp p,v777f
    cp 240
    jr nz,v779f
    ld a,(ev_zp_base+139)
    or a
    jr z,v779f
v777f:
    ld a,(ev_zp_base+127)
    and 15
    sub (iy+124)
    jp p,v778d
    neg
v778d:
    ld (ev_zp_base+24),a
    call outline_064
    ld a,(hl)
    sub (iy-104)
    ret p
    cp 255
    jr nz,v779f
    ld a,(ev_zp_base+139)
    or a
    ret nz
v779f:
    ld hl,ev_zp_base+28
    ld (hl),c
v77a1:
    ret
v77a2:
    ld a,(ev_zp_base+111)
    and 240
    sub (iy+126)
    jp m,v77b5
    jr z,v77b5
    cp 16
    jr nz,v77d3
    ld a,(ev_zp_base+139)
    or a
    jr nz,v77d3
v77b5:
    ld a,(ev_zp_base+111)
    and 15
    sub (iy+124)
    jp p,v77c3
    neg
v77c3:
    ld (ev_zp_base+24),a
    ld a,c
    sub (iy-104)
    ret p
    cp 255
    jr nz,v77d3
    ld a,(ev_zp_base+139)
    or a
    ret z
v77d3:
    call outline_064
    ld a,(hl)
    ld (ev_zp_base+29),a
v77d8:
    ret
v77d9:
    push af
    ld a,b
    add a,120
    ld l,a
    ld h,(ev_zp_base+0)/256
    pop af
    ld c,(hl)
    inc c
    dec c
    jp m,v7808
    ld l,c
    ld h,(ev_bulk_base+0)/256
    ld a,(hl)
    or a
    jr nz,v7806
    ld e,c
    call cover_fact_53


    or a
    jr z,v7808
    ld e,c
    ld hl,ev_bulk_base+128
    add hl,de
    ld a,(hl)
    or a
    jr nz,v77f1
    ld e,c
    call cover_fact_58


    or a
    jr z,v7806
v77f1:
    ld e,a
    ld a,b
    cp 4
    ld a,e
    jr c,v7808
    ld e,c
    call cover_fact_53


    cp 16
    jr nc,v7806
    ld e,a
    ld a,b
    cp 6
    ld a,e
    jr c,v7808
    jr nz,v7806
    cp 4
    jr c,v7808
v7806:
    inc (iy+120)
v7808:
    dec b
    jp p,v77d9
    ret
v780c:
    push af
    ld a,b
    add a,104
    ld l,a
    ld h,(ev_zp_base+0)/256
    pop af
    ld c,(hl)
    inc c
    dec c
    jp m,v783b
    ld e,c
    ld hl,ev_bulk_base+128
    add hl,de
    ld a,(hl)
    or a
    jr nz,v7839
    ld e,c
    call cover_fact_58


    or a
    jr z,v783b
    ld l,c
    ld h,(ev_bulk_base+0)/256
    ld a,(hl)
    or a
    jr nz,v7824
    ld e,c
    call cover_fact_53


    or a
    jr z,v7839
v7824:
    ld e,a
    ld a,b
    cp 4
    ld a,e
    jr c,v783b
    ld e,c
    call cover_fact_58


    cp 16
    jr nc,v7839
    ld e,a
    ld a,b
    cp 6
    ld a,e
    jr c,v783b
    jr nz,v7839
    cp 4
    jr c,v783b
v7839:
    inc (iy+120)
v783b:
    dec b
    jp p,v780c
    ret
v78df:
    ret p
    xor 255
    add a,1
v78e6:
    ret
v78e7:
    xor a
    ld (ev_early+5),a
    ld a,10
    ld (ev_zp_base+24),a
    ld c,10
    call v83f1
    ld c,17
    call v847e
    ld c,22
    call v847e
    ld c,26
    call v83f1
    ld c,97
    call v847e
    ld c,102
    call v847e
    ld c,0
v7910:
    ld hl,ev_early+39
    ld (hl),c
    ld e,c
    ld hl,t783f+41
    add hl,de
    ld a,(hl)
    or a
    ret z
    call v7a99
    call nc,v7ad3
v7920:
    ld hl,ev_early+39
    ld c,(hl)
    inc c
    jp p,v7910
v7926:
    ret
v7927:
    ld b,a
    call outline_005
    cp 1
    jp m,v7950
    call outline_012
    ld hl,ev_bulk_base+489
    add hl,de
    and (hl)
    jr nz,v7950
    ld hl,ev_zp_base+25
    ld (hl),c
    call outline_024
    scf
    ccf
    ret
v7950:
    scf
    ret
v7952:
    ld b,3
v7954:
    ld hl,ev_zp_base+248
    ld (hl),b
    ld e,b
    ld hl,t783f+4
    add hl,de
    ld c,(hl)
    call cover_fact_0



    and 136
    jr nz,v7983
    ld a,c
    cp 32
    jr nc,v7975
    add a,16
    ld hl,ev_bulk_base+520
    jr pst_development_store
v7975:
    sub 16
    ld hl,ev_bulk_base+648
pst_development_store:
    ld b,a
    ld e,a
    add hl,de
    ld a,240
    ld (hl),a
    inc h
    inc h
    ld (hl),a
    dec h
    ld (hl),a
v7983:
    ld b,(iy+120)
    dec b
    jp p,v7954
    ret
v7989:
    ld c,(iy-105)
    call outline_055
    ld e,b
    ld hl,t6100+218
    add hl,de
    ld a,(hl)
    ld hl,ev_zp_base+254
    ld (hl),b
    ld b,a
v7999:
    ld a,(ev_zp_base+25)
    ld (ev_zp_base+2),a
v799d:
    call cover_fact_63



    or a
    ret z
    add a,(iy-126)
    ld c,a
    and 136
    jr nz,v79ba
    ld hl,ev_zp_base+2
    ld (hl),c
    call v847e
    call cover_fact_0



    or a
    jp p,v79ba
    ld a,(ev_zp_base+254)
    cp 6
    jr nc,v799d
v79ba:
    inc b
    jr nz,v7999
v79bd:
    ret
v79be:
    ld a,51
v79c0:
    call outline_044
    call outline_005
    or a
    jr nz,v79cd
    call v84cb
    jr nc,v79d2
v79cd:
    call cover_fact_10



    or a
    jp p,v79c0
v79d2:
    ld a,51
v79d4:
    call outline_044
    inc b
    dec b
    jp m,v79e5
    call outline_005
    cp 1
    jr nz,v79e5
    call v7927
    ret nc
v79e5:
    call cover_fact_10



    or a
    jp p,v79d4
v79ea:
    ret
v79eb:
    ld a,(ev_bulk_base+477)
    or a
    jr nz,v79f9
    ld a,(ev_bulk_base+476)
    ld (ev_zp_base+25),a
    jp v8209
v79f9:
    ld a,(ev_bulk_base+476)
    or a
    jr nz,v7a07
    ld a,(ev_bulk_base+477)
    ld (ev_zp_base+25),a
    jp v8209
v7a07:
    call v7f88
    jp v7f88
v7a0e:
    ld a,(ev_zp_base+22)
    xor 15
    jr z,v7a16
    ld a,1
v7a16:
    ld b,a
    call v83f4
    ld hl,ev_early+4
    ld b,(hl)
    ld a,3
    ld (ev_zp_base+249),a
v7a21:
    ld e,b
    ld hl,ev_early+16
    add hl,de
    ld c,(hl)
    inc c
    dec c
    jp m,v7a2c
    ld a,(ev_early+7)
    add a,a
    call ptrbe
    ld (hl),a
v7a2c:
    inc b
    dec (iy+121)
    jr nz,v7a21
    ret
v7a32:
    call outline_041
    xor a
v7a39:
    ld c,a
    ld a,244
    ld (ev_zp_base+24),a
    ld b,2
    call v83f4
    call v847e
    ld a,246
    ld (ev_zp_base+24),a
    ld b,10
    call v83f4
    call v847e
    call cover_fact_10



    or a
    jp p,v7a39
    call v7952
    ld a,(ev_zp_base+27)
    and 3
    jr z,v7a65
    ld c,14
    call v83ff
v7a65:
    ld a,(ev_zp_base+27)
    and 12
    jr z,v7a70
    ld c,30
    call v83ff
v7a70:
    ld c,15
    ld l,c
    ld h,(ev_bulk_base+256)/256
    ld a,(hl)
    or a
    call z,v7dc9
v7a7a:
    ld c,31
    ld l,c
    ld h,(ev_bulk_base+256)/256
    ld a,(hl)
    or a
    call z,v7dc9
v7a84:
    ld b,3
v7a86:
    ld hl,ev_zp_base+250
    ld (hl),b
    ld e,b
    ld hl,t783f+0
    add hl,de
    ld a,(hl)
    ld (ev_zp_base+25),a
    ld e,b
    ld hl,t783f+66
    add hl,de
    ld a,(hl)
    call v7c56
    ld b,(iy+122)
    dec b
    jp p,v7a86
    ret
v7a99:
    ld (ev_early+6),a
    xor a
    ld (ev_zp_base+250),a
    ld e,c
    ld hl,t783f+48
    add hl,de
    ld b,(hl)
    ld e,c
    ld hl,t783f+23
    add hl,de
    ld a,(hl)
    ld (ev_zp_base+249),a
v7aa8:
    call outline_039
    ld a,(hl)
    ld e,b
    ld hl,ev_bulk_base+488
    add hl,de
    or (hl)
    and (iy+121)
    jr z,v7abc
    ld a,(ev_zp_base+250)
    cp 4
    ret nc
    ld a,255
    ld (ev_zp_base+250),a
v7abc:
    inc (iy+122)
    ld a,b
    call outline_057
    ld b,a
    inc b
    dec b
    jp m,v7ace
    cp 8
    jr nc,v7ace
    call outline_004
    jr c,v7aa8
v7ace:
    ld a,(ev_zp_base+250)
    cp 4
v7ad2:
    ret
v7ad3:
    ld a,3
    ld (ev_zp_base+24),a
    call outline_041
    ld c,10
    call v83f1
    ld hl,ev_early+39
    ld b,(hl)
    ld e,b
    ld hl,t783f+29
    add hl,de
    ld a,(hl)
    ld (ev_early+6),a
    ld e,b
    ld hl,t783f+35
    add hl,de
    ld c,(hl)
v7aed:
    call v847e
    ld a,c
    call outline_057
    ld c,a
    inc c
    dec c
    ret m
    and 8
    jr z,v7aed
v7afc:
    ret
v7afd:
    xor a
    ld h,a
    ld l,a
    ld (ev_early+11),hl
    ld (ev_zp_base+6),a
    ld (ev_zp_base+248),a
    ld b,15
v7b0b:
    call outline_021
    jp m,v7b26
    call cover_fact_36


    ld c,(hl)
    inc c
    dec c
    jr z,v7b1e
    call outline_058
    or a
    ld hl,ev_early+11
    adc a,(hl)
    ld (ev_early+11),a
v7b1e:
    call outline_058
    add a,(iy+120)
    ld (ev_zp_base+248),a
v7b26:
    call outline_015
    jp m,v7b43
    ld e,b
    ld hl,ev_bulk_base+304
    add hl,de
    ld c,(hl)
    ld e,a
    ld a,c
    cp 1
    ld a,e
    jr z,v7b3b
    call outline_058
    or a
    ld hl,ev_early+12
    adc a,(hl)
    ld (ev_early+12),a
v7b3b:
    ld a,(ev_zp_base+248)
    ld e,c
    ld hl,t6100+152
    add hl,de
    sbc a,(hl)
    ld (ev_zp_base+248),a
v7b43:
    dec b
    jp p,v7b0b
    call v7b68
    ld a,(ev_early+12)
    or a
    ld hl,ev_early+11
    adc a,(hl)
    ld (ev_early+2),a
    cp 59
    ret nc
    xor a
    ld (ev_zp_base+9),a
    call v71a2
    ld a,(ev_zp_base+9)
    or a
    jr z,v7b65
    ld (ev_zp_base+6),a
    ret
v7b65:
    inc (iy-122)
v7b67:
    ret
v7b68:
    ld b,31
v7b6a:
    call outline_000
    ld c,(hl)
    inc c
    dec c
    jp m,v7b7d
    call cover_fact_36


    ld c,(hl)
    ld e,c
    ld hl,t6100+164
    add hl,de
    ld a,(hl)
    call cover_fact_69


    ld (hl),a
    ld e,c
    ld hl,t6100+176
    add hl,de
    ld a,(hl)
    call outline_040
    ld (hl),a
v7b7d:
    dec b
    jp p,v7b6a
    ld a,(ev_zp_base+248)
    or a
    jp m,v7b94
    cp 2
    jr nc,v7b90
    cp 1
    ret c
    ld a,248
    or a
    jp m,v7b9e
v7b90:
    ld a,240
    or a
    jp m,v7b9e
v7b94:
    cp 255
    jr nz,v7b9c
    ld a,8
    or a
    jp p,v7b9e
v7b9c:
    ld a,16
v7b9e:
    ld (ev_zp_base+248),a
    ld b,14
v7ba2:
    call outline_021
    jp m,v7bb9
    ld a,(ev_zp_base+248)
    or a
    jp p,v7bad
    call outline_040
    dec (hl)
v7bad:
    call outline_033
    jr c,v7bb9
    call outline_040
    inc (hl)
v7bb9:
    dec b
    ld e,a
    ld a,b
    cp 8
    ld a,e
    jr nc,v7ba2
    ld a,(ev_zp_base+248)
    neg
    ld (ev_zp_base+248),a
v7bc7:
    call outline_021
    jp m,v7bde
    ld a,(ev_zp_base+248)
    or a
    jp p,v7bd2
    call outline_040
    dec (hl)
v7bd2:
    call outline_033
    jr c,v7bde
    call outline_040
    inc (hl)
v7bde:
    dec b
    jp p,v7bc7
v7be1:
    ret
v7be2:
    ld a,(ev_zp_base+30)
    or (iy-97)
    jr nz,v7bf3
    call outline_053
    jp p,v7c00
    jp m,v7c0f
v7bf3:
    call outline_053
    jp m,v7c08
    cp 5
    jr c,v7c17
v7c00:
    ld a,15
    ld (ev_zp_base+22),a
    jr v7c3c
v7c08:
    call v78df
    cp 5
    jr c,v7c17
v7c0f:
    ld a,31
    ld (ev_zp_base+22),a
    jr v7c3c
v7c17:
    call v82e8
    ld a,(ev_bulk_base+454)
    ld hl,ev_bulk_base+463
    or (hl)
    jp nz,v81a3
v7c26:
    ld a,(ev_bulk_base+476)
    ld hl,ev_bulk_base+477
    or (hl)
    jp nz,v79eb
v7c32:
    call v7f88
    call v7f88
    jp v79be
v7c3c:
    ld a,(ev_zp_base+22)
    xor 16
    ld (ev_early+1),a
    ld c,a
    call v83f1
    xor a
    ld (ev_early+5),a
    call v7f92
    call v7da9
    jp v7da9
v7c56:
    ld (ev_zp_base+249),a
    call v82d7
    ld c,(iy-103)
    call cover_fact_0



    and 14
    cp 10
    ret nz
    ld c,(iy+121)
    call cover_fact_0



    ld c,a
    and 136
    jr nz,v7c90
    call v83f1
    ld a,2
    ld hl,ev_early+9
    cp (hl)
    jr nc,v7c7c
    ld a,5
v7c7c:
    ld (ev_early+9),a
    call v8262
    ld c,(iy+121)
    call ptrbe
    ld a,(hl)
    add a,2
    ld c,(iy-107)
    call outline_042
v7c90:
    ld b,(iy-103)
    push af
    ld a,b
    add a,128
    ld l,a
    ld h,(ev_zp_base+0)/256
    pop af
    ld c,(hl)
    call v83f1
    ld c,(iy+121)
    ld a,10
    call outline_042
v7ca0:
    ret
v7ca1:
    call v840b
v7ca4:
    ld hl,ev_early+38
    ld (hl),c
    ld (ev_zp_base+250),a
    ld a,(ev_early+38)
    ld c,(iy+62)
    inc c
    dec c
    jr z,v7cb2
    or 112
v7cb2:
    ld c,a
    call v847e
    call outline_068
    ret z
    call v8410
    jr v7ca4
ov_resume:
    jr nc,v8016
    ld e,a
    ld a,b
    cp 15
    ld a,e
    jr nz,v8012
    ld b,3
    inc b
    dec b
    jr nz,v8020
v8012:
    ld b,9
    inc b
    dec b
    jr nz,v8026
v8016:
    cp 5
    ret c
    ld e,a
    ld a,b
    cp 15
    ld a,e
    jr nz,v8024
    ld b,0
v8020:
    ld a,16
    or a
    jr nz,v8028
v8024:
    ld b,6
v8026:
    ld a,240
v8028:
    call outline_019
v802e:
    ret
v802f:
    ld b,6
    xor a
    ld (ev_early+5),a
v8036:
    ld hl,ev_zp_base+254
    ld (hl),b
    call v83f4
    ld a,51
v803d:
    ld (ev_zp_base+25),a
    call v808a
    jr v8062
v8062:
    ld a,(ev_zp_base+20)
    ld b,(iy+126)
    ld e,a
    ld a,b
    cp 8
    ld a,e
    jr c,v8078
    ld e,a
    ld a,b
    cp 10
    ld a,e
    jr c,v8077
    ld (ev_zp_base+24),a
    add a,a
    add a,(iy-104)
    jr v8078
v8077:
    add a,a
v8078:
    call outline_001
    jp p,v803d
    inc b
    ld e,a
    ld a,b
    cp 12
    ld a,e
    jr c,v8036
    ret
v808a:
    xor a
    ld (ev_zp_base+20),a
    ld e,b
    ld hl,t6100+218
    add hl,de
    ld a,(hl)
    ld b,a
v8092:
    ld hl,ev_zp_base+248
    ld (hl),b
    ld a,(ev_zp_base+25)
    ld (ev_zp_base+2),a
v8098:
    call cover_fact_63



    or a
    ret z
    add a,(iy-126)
    ld c,a
    and 136
    jr nz,v8107
    ld hl,ev_zp_base+2
    ld (hl),c
    call cover_fact_0



    or a
    jp m,v8101
    ld b,a
    ld a,(ev_zp_base+254)
    call cover_fact_36


    cp (hl)
    jr z,v8101
    call cover_fact_36


    xor (hl)
    and 1
    jr z,v80bf
    inc (iy-108)
    jr nz,v8107
v80bf:
    call outline_005
    and 254
    ld (ev_zp_base+255),a
    ld a,(ev_zp_base+254)
    and 254
    cp 2
    jr z,v8107
    cp 10
    jr z,v80fb
    cp 8
    jr z,v80fb
    ld b,(iy+120)
    call cover_fact_63



    cp 255
    jr z,v80f3
    cp 1
    jr z,v80f3
    cp 16
    jr z,v80f3
    cp 240
    jr z,v80f3
    ld a,(ev_zp_base+255)
    cp 10
    jr z,v8101
    jr nz,v8107
v80f3:
    ld a,(ev_zp_base+255)
    cp 8
    jr z,v8101
    jr nz,v8107
v80fb:
    ld a,(ev_zp_base+255)
    cp 6
    jr nz,v8107
v8101:
    ld b,(iy+120)
    inc (iy-108)
    jp nz,v8098
v8107:
    ld b,(iy+120)
    inc b
    jp v8092
v810e:
    ld b,1
v8110:
    call v83f4
    ld c,51
v8115:
    call ptrbe
    ld a,(hl)
    neg
    call ptrbe
    ld (hl),a
    call cover_fact_10



    ld c,a
    inc c
    dec c
    jp p,v8115
    inc b
    inc b
    ld e,a
    ld a,b
    cp 12
    ld a,e
    jr c,v8110
    ret
v812b:
    ld a,8
    ld (ev_zp_base+24),a
    call outline_041
    ld hl,ev_early+38
    ld c,(hl)
v8137:
    ld hl,ev_zp_base+25
    ld (hl),c
    ld c,12
    call outline_055
    ld a,c
    add a,16
    ld c,a
    inc c
    dec c
    jp p,v8137
    xor a
    ld (ev_early+5),a
    ld a,22
    ld (ev_zp_base+24),a
    ld c,28
    call v83f1
    ld a,(ev_early+38)
    or 16
    ld c,a
    call v847e
    xor a
    ld (ev_zp_base+190),a
    ld a,(ev_early+38)
    or 96
    ld c,a
    jp v847e
v816f:
    xor a
    ld h,a
    ld l,a
    ld (ev_zp_base+250),hl
    ld b,3
v8177:
    ld e,b
    ld hl,ev_zp_base+104
    call root_unmoved
    jr nz,v8182
    inc (iy+122)
v8182:
    ld hl,ev_zp_base+120
    call root_unmoved
    jr nz,v818d
    inc (iy+123)
v818d:
    dec b
    jp p,v8177
    ld b,(iy+122)
    ld e,b
    ld hl,t783f+18
    add hl,de
    ld a,(hl)
    ld (ev_zp_base+248),a
    ld b,(iy+123)
    ld e,b
    ld hl,t783f+18
    add hl,de
    ld a,(hl)
    add a,a
    add a,a
    or (iy+120)
    ld (ev_zp_base+27),a
    ret
v81a3:
    ld a,(ev_bulk_base+463)
    or a
    jr nz,v81c4
v81a8:
    ld a,(ev_bulk_base+455)
    call outline_026
    ret c
    xor a
    call outline_035
v81c3:
    ret
v81c4:
    ld a,(ev_bulk_base+454)
    or a
    jr nz,v81e5
v81c9:
    ld a,(ev_bulk_base+464)
    call outline_026
    ret c
    ld a,128
    call outline_035
v81e4:
    ret
v81e5:
    ld a,(ev_bulk_base+455)
    and 119
    call v82d7
    ld a,7
    or a
    ld hl,ev_early+9
    sbc a,(hl)
    ld (ev_zp_base+249),a
    ld a,(ev_bulk_base+464)
    and 119
    call v82d7
    cp (iy+121)
    jr c,v81c9
    jr z,v8205
    jr nc,v81a8
v8205:
    jp v7f88
v8209:
    call outline_024
    call outline_052
    jp v7d40
v8220:
    ld hl,ev_early+4
    ld (hl),b
    ld (ev_early+6),a
    ld hl,773
    ld (ev_zp_base+249),hl
    ld a,3
v822e:
    ld a,3
    ld (ev_zp_base+251),a
    ld e,b
    ld hl,t783f+54
    add hl,de
    ld c,(hl)
v8235:
    ld a,c
    call outline_057
    ld c,a
    call cover_fact_0



    or a
    jp m,v8244
    and 8
    jr z,v8256
v8244:
    dec (iy+121)
    dec (iy+123)
    jr nz,v8235
    ld a,128
    ld e,b
    ld hl,ev_early+16
    add hl,de
    ld (hl),a
    dec (iy+121)
    dec (iy+121)
    jr v825a
v8256:
    ld a,c
    ld e,b
    ld hl,ev_early+16
    add hl,de
    ld (hl),a
v825a:
    inc b
    dec (iy+122)
    jr nz,v822e
    ld a,(ev_zp_base+249)
    ret
v8262:
    ld a,(ev_early+9)
    add a,a
    add a,a
    add a,a
    add a,a
    ccf
    ld hl,ev_early+8
    jr nc,lc8269
    or (hl)
    scf
    jr ld8269
lc8269:
    or (hl)
ld8269:
    ld (ev_zp_base+21),a
    ret
v826f:
    ld b,0
    ld a,3
    ld (ev_early+8),a
v8276:
    ld a,4
    ld (ev_early+9),a
v827b:
    call v8262
    ld c,a
    ld e,b
    ld hl,t783f+140
    push af
    add hl,de
    pop af
    ld a,(hl)
    ld e,c
    ld hl,ev_bulk_base+546
    push af
    add hl,de
    pop af
    ld (hl),a
    ld a,c
    jr nc,lc8286
    xor 255
    scf
    jr ld8286
lc8286:
    xor 255
ld8286:
    ccf
    adc a,82
    ccf
    ld hl,ev_early+8
    ccf
    adc a,(hl)
    ccf
    ld hl,ev_early+8
    ccf
    adc a,(hl)
    ld c,a
    ld e,b
    ld hl,t783f+140
    add hl,de
    ld a,(hl)
    ld e,c
    ld hl,ev_bulk_base+640
    add hl,de
    ld (hl),a
    inc b
    ld hl,ev_early+9
    dec (hl)
    jp p,v827b
    ld hl,ev_early+8
    dec (hl)
    jp p,v8276
    ret
v82a3:
    call v826f
    ld hl,ev_bulk_base+454
    ld b,(hl)
    inc b
    dec b
    jr z,v82be
    ld a,240
    ld (ev_zp_base+249),a
v82af:
    ld hl,ev_zp_base+248
    ld (hl),b
    ld e,b
    ld hl,ev_bulk_base+454
    call outline_028
    jr nz,v82af
v82be:
    ld hl,ev_bulk_base+463
    ld b,(hl)
    inc b
    dec b
    ret z
    ld a,16
    ld (ev_zp_base+249),a
v82c7:
    ld hl,ev_zp_base+248
    ld (hl),b
    ld e,b
    ld hl,ev_bulk_base+463
    call outline_028
    jr nz,v82c7
v82d6:
    ret
v82d7:
    ld (ev_zp_base+248),a
    and 15
    ld (ev_early+8),a
    ld a,(ev_zp_base+248)
    call outline_067
    ld (ev_early+9),a
    ret
v82e8:
    call v802f
    call v8414
    call v78e7
    ld b,3
    ld a,(ev_zp_base+27)
    and 12
    jr nz,v8306
    call v7f9e
    ld c,15
    ld a,30
    call v8322
    jr v8309
v8306:
    call v7fb2
v8309:
    ld b,2
    ld a,(ev_zp_base+27)
    and 3
    jr nz,v831e
    call v7f9e
    ld c,31
    ld a,14
    call v8322
    jr v8321
v831e:
    call v7fb2
v8321:
    ret
v8322:
    ld (ev_zp_base+23),a
    ld e,c
    ld hl,ev_zp_base+96
    add hl,de
    call outline_025
    xor a
    ld (ev_early+5),a
    ld c,(iy-105)
    call v83f1
    ld hl,30885
    call outline_020
    call v7cde
    dec (iy-105)
    ld c,(iy-105)
    call v83f1
    ld hl,30877
    call outline_020
    call v7cde
    ld c,(iy-105)
    dec c
    dec c
    dec c
    dec c
    call v83f1
    ld hl,30893
    call outline_020
    jp v7cc4
v836d:
    ld hl,ev_zp_base+25
    ld (hl),c
    ld a,(ev_early+1)
    ld (ev_zp_base+23),a
    call outline_018
    call outline_018
    call outline_018
    jp v7989
v838d:
    call v84f4
    call v816f
    call v7afd
    call v83bb
    call v82a3
    ld a,(ev_zp_base+6)
    or a
    jr z,v83a6
    call v7be2
    jr v83b8
v83a6:
    ld a,(ev_early+12)
    call v7de8
    ld a,(ev_early+11)
    call v7eb7
    call v82e8
    call v7a32
v83b8:
    call v810e
v83bb:
    call v849b
    xor a
    ld h,a
    ld l,a
    ld (ev_zp_base+234),hl
    call outline_043
    call v71f3
    ld a,(ev_zp_base+12)
    call outline_063
    ld (ev_zp_base+234),a
    ld a,(ev_zp_base+13)
    cpl
    ccf
    adc a,0
    ld (ev_zp_base+235),a
    ld a,(ev_zp_base+12)
    add a,(iy+74)
    ccf
    ld (ev_zp_base+202),a
    ld a,(ev_zp_base+13)
    ccf
    adc a,(iy+75)
    ld (ev_zp_base+203),a
    jp v71f3
v83f1:
    ld e,c
    ld hl,ev_bulk_base+288
    add hl,de
    ld b,(hl)
v83f4:
    jp outline_003
v83ff:
    call outline_054
    ld c,a
    ld a,15
    call ptrbe
    ld (hl),a
    ret
v840b:
    ld c,0
v840d:
    add a,a
    ccf
    ret nc
v8410:
    inc c
    jp p,v840d
v8413:
    ret
v8414:
    ld c,12
    call v83f1
    ld a,(ev_zp_base+30)
    cpl
    ld (ev_zp_base+250),a
    ld a,(ev_zp_base+31)
    cpl
    and (iy+122)
    jr z,v843f
    call v840b
v842a:
    ld hl,ev_early+38
    ld (hl),c
    ld (ev_zp_base+250),a
    call v812b
    call outline_068
    ret z
    call v8410
    jr v842a
v843f:
    ld a,3
    ld (ev_zp_base+24),a
    xor a
    ld (ev_early+5),a
    ld a,(ev_zp_base+30)
    xor (iy-97)
    ld (ev_zp_base+251),a
    and (iy-97)
    call nz,v7ca1
v8455:
    ld a,128
    ld (ev_zp_base+190),a
    ld a,(ev_zp_base+251)
    and (iy-98)
    ret z
    call v7ca1
v8462:
    ret
v8463:
    ld c,(iy-107)
    call outline_041
    ld a,10
    ld (ev_zp_base+24),a
    ld b,8
    call v83f4
v8473:
    call v847e
    ld a,c
    add a,(iy+121)
    ld c,a
    inc c
    dec c
    jp p,v8473
    ret
v847e:
    ld a,c
    or a
    ret m
    and 8
    ret nz
    ld a,(ev_early+5)
    or a
    jr z,v8493
    call v8493
    ld a,(ev_zp_base+190)
    xor 128
    ld (ev_zp_base+190),a
v8493:
    call ptrbe
    ld a,(hl)
    add a,(iy-104)
    call ptrbe
    ld (hl),a
v849a:
    ret
v849b:
    ld b,15
    xor a
v849f:
    call outline_039
    ld (hl),a
    dec b
    jp p,v849f
    ld (ev_zp_base+202),a
    ld a,128
    ld (ev_zp_base+203),a
    ld b,31
v84ad:
    ld hl,ev_zp_base+249
    ld (hl),b
    call outline_000
    ld c,(hl)
    inc c
    dec c
    jp m,v84c5
    call cover_fact_69


    ld a,(hl)
    add a,(iy+74)
    ccf
    ld (ev_zp_base+202),a
    ld e,b
    ld hl,ev_material_high
    push af
    add hl,de
    pop af
    ld a,(hl)
    ccf
    adc a,(iy+75)
    ld (ev_zp_base+203),a
    call v6751
v84c5:
    ld b,(iy+121)
    dec b
    jp p,v84ad
    ret
v84cb:
    ld b,a
    call outline_005
    or a
    jr nz,v84f2
    call outline_012
    ld hl,ev_bulk_base+479
    add hl,de
    and (hl)
    jr nz,v84f2
    ld hl,ev_zp_base+25
    ld (hl),c
    call outline_052
    call v7d40
    scf
    ccf
    ret
v84f2:
    scf
    ret
v84f4:
    ld b,0
    ld a,b
v84f7:
    ld l,b
    ld h,(ev_bulk_base+512)/256
    ld (hl),a
    ld l,b
    ld h,(ev_bulk_base+768)/256
    ld (hl),a
    ld l,b
    ld h,(ev_bulk_base+1024)/256
    ld (hl),a
    dec b
    jr nz,v84f7
    ret
outline_000:
    push af
    ld a,b
    add a,96
    ld l,a
    ld h,(ev_zp_base+0)/256
    pop af
    ret
outline_001:
    ld (ev_zp_base+24),a
    ld c,(iy-103)
    call v847e
    ld e,c
    ld hl,t6100+0
    jp cover_tail_2



outline_002:
    ld (ev_zp_base+255),a
    ld b,(iy+124)
    ld a,b
    call cover_fact_82




    ld (ev_zp_base+254),a
    srl a
    ld hl,ev_zp_base+254
    sla (hl)
    or (iy+126)
    ld (ev_zp_base+254),a
    and (iy+120)
    cp (iy+126)
    ret
outline_003:
    ld e,b
    ld hl,t6100+264
    add hl,de
    ld a,(hl)
    ld (ev_zp_base+190),a
    ld a,b
    and 12
    rrca
    rrca
    add a,21
    ld (ev_zp_base+191),a
    ret
outline_004:
    ld hl,ev_zp_base+249
    srl (hl)
    ccf
    ret
outline_005:
    call cover_fact_36


    ld a,(hl)
    ret
outline_006:
    ld a,(ev_zp_base+200)
    add a,(iy-124)
    ccf
    ld (ev_zp_base+248),a
    ld a,(ev_zp_base+201)
    ccf
    adc a,(iy-123)
    ld e,c
    ld hl,ev_bulk_base+448
    add hl,de
    cp (hl)
    ret
outline_007:
    ld a,(ev_early+7)
    xor 255
    add a,1
    ret
outline_010:
    inc (iy+124)
    ld hl,ev_zp_base+249
    jp cover_tail_3


outline_012:
    ld a,c
    call v82d7
    ld hl,ev_early+8
    ld b,(hl)
    ld e,b
    ld hl,t783f+10
    add hl,de
    ld a,(hl)
    ld hl,ev_early+9
    ld b,(hl)
    ld e,b
    ret
outline_013:
    ld (ev_zp_base+249),a
    srl a
    or (iy+121)
    ld hl,ev_zp_base+249
    sla (hl)
    or (iy+121)
    xor 255
    ret
outline_014:
    and (hl)
    ld (ev_zp_base+255),a
    ld a,255
    ld (ev_zp_base+252),a
    ld e,c
    ld hl,t6f97+12
    add hl,de
    ld a,(hl)
    ld (ev_zp_base+254),a
    ret
outline_015:
    push af
    ld a,b
    add a,112
    ld l,a
    ld h,(ev_zp_base+0)/256
    pop af
    ld a,(hl)
    or a
    ret
outline_016:
    call v83f1
    xor a
    ld (ev_early+5),a
    call outline_007
    ld (ev_zp_base+24),a
    ld (ev_zp_base+248),a
    ret
outline_017:
    ld e,c
    ld hl,ev_bulk_base+417
    jp cover_tail_0



outline_018:
    dec (iy-105)
    call v7989
    dec (iy-105)
    ret
outline_019:
    call v8220
    jp v7a0e
outline_020:
    ld (ev_zp_base+252),hl
    ld a,120
    ret
outline_021:
    call outline_000
    ld a,(hl)
    or a
    ret
outline_022:
    ld l,a
    ld h,(ev_zp_base+0)/256
    ld a,(hl)
    add a,a
    ld hl,ev_zp_base+249
    rl (hl)
    dec b
    ret
outline_023:
    call cover_fact_49

    call cover_fact_49

    ld a,(ev_zp_base+12)
    ret
outline_024:
    ld a,15
    ld (ev_zp_base+22),a
    ld a,128
    ld (ev_zp_base+184),a
    jp v7d40
outline_025:
    ld a,(hl)
    call v82d7
    ld (ev_zp_base+250),a
    ld a,(ev_early+8)
    ld (ev_zp_base+251),a
    ret
outline_026:
    and 119
    ld (ev_zp_base+25),a
    call v8209
    ld a,(ev_early+2)
    cp 34
    ret
outline_027:
    ld a,(ev_zp_base+202)
    scf
    ccf
    call ptrbe
    sbc a,(hl)
    jp cover_tail_4

outline_028:
    add hl,de
    ld a,(hl)
    ld (ev_zp_base+21),a
    call v8463
    ld b,(iy+120)
    dec b
    ret
outline_029:
    ld hl,ev_zp_base+255
cover_tail_3:
    sla (hl)
    ccf
    ret
outline_032:
    inc (iy-104)
    inc (iy-104)
    ret
outline_033:
    scf
    call cover_fact_69


    ccf
    adc a,(hl)
    ccf
    call cover_fact_69


    ld (hl),a
    ret
outline_034:
    ld a,(ev_zp_base+24)
    add a,(iy+120)
    ld (ev_zp_base+24),a
    ld a,c
    or a
    ret
outline_035:
    ld (ev_zp_base+190),a
    ld c,(iy-103)
    xor a
    call ptrbe
    ld (hl),a
    ret
outline_036:
    add hl,de
    ld (hl),a
    ld a,(ev_zp_base+200)
    ld e,c
    ld hl,ev_bulk_base+418
    add hl,de
    ld (hl),a
    ret
outline_037:
    ld a,(ev_zp_base+248)
    call cover_fact_26


    or (hl)
    ret
outline_038:
    ld a,(ev_zp_base+248)
    call cover_fact_31


    or (hl)
    ret
outline_039:
    ld e,b
    ld hl,ev_bulk_base+480
    add hl,de
    ret
outline_040:
    ld e,b
    ld hl,ev_material_high
    add hl,de
    ret
outline_041:
    ld a,1
    ld (ev_early+5),a
    ret
outline_042:
    scf
    call ptrbe
    ccf
    adc a,(hl)
    call ptrbe
    ld (hl),a
    ret
outline_043:
    ld h,a
    ld l,a
    ld (ev_zp_base+7),hl
    ld h,a
    ld l,a
    ld (ev_zp_base+28),hl
    ret
outline_044:
    ld c,a
    push af
    ld a,c
    add a,128
    ld l,a
    ld h,(ev_zp_base+0)/256
    pop af
    ld b,(hl)
    ret
outline_045:
    ld c,(iy+12)
    ld e,c
    ld hl,ev_material_high+31
cover_tail_2:
    add hl,de
    ld a,(hl)
    or a
    ret
outline_046:
    call outline_020
    jp v7d1f
outline_047:
    sub 15
    srl a
    srl a
    ld (ev_early+7),a
    ret
outline_048:
    sbc a,(iy+73)
    ld e,c
    ld hl,ev_bulk_base+449
    add hl,de
    cp (hl)
    ret
outline_049:
    ld e,c
    ld hl,t6f97+12
    add hl,de
    ld a,(hl)
    or (iy+124)
    ret
outline_050:
    ld e,c
    ld hl,ev_bulk_base+416
cover_tail_0:
    add hl,de
    ld a,(hl)
    cp (iy+120)
    ret
outline_051:
    ld c,(iy+121)
    and (iy+124)
    xor (iy+124)
    ret
outline_052:
    ld a,31
    ld (ev_zp_base+22),a
    xor a
    ld (ev_zp_base+184),a
    ret
outline_053:
    ld a,(ev_early+11)
    or a
    ld hl,ev_early+12
    sbc a,(hl)
    ret
outline_054:
    call v83f1
    ld e,c
    ld hl,ev_zp_base+96
    add hl,de
    ld a,(hl)
    ret
outline_055:
    call v83f1
    ld c,(iy-103)
    jp v847e
outline_056:
    ld e,c
    add hl,de
    ld a,h
    add a,EV_BULK_PAGE_DELTA
    ld h,a
    pop af
    ret
outline_057:
    or a
    ld hl,ev_early+6
    adc a,(hl)
    ret
outline_058:
    ld e,c
    ld hl,t6100+152
    add hl,de
    ld a,(hl)
    ret
outline_061:
    ld (ev_zp_base+249),a
    ld a,(ev_zp_base+248)
    ret
outline_062:
    ld (ev_zp_base+200),a
    ld a,(ev_zp_base+201)
    ret
outline_063:
    xor 255
    add a,1
    ccf
    ret
outline_064:
    ld e,c
    ld hl,t6f97+20
    add hl,de
    ret
outline_066:
    call outline_007
    ld h,a
    ld l,a
    ret
outline_067:
    srl a
    srl a
    srl a
    srl a
    ret
outline_068:
    ld hl,ev_early+38
    ld c,(hl)
    ld a,(ev_zp_base+250)
    or a
    ret
outline_069:
    ld (ev_zp_base+249),a
    ld a,255
    ld (ev_zp_base+252),a
    ret
outline_072:
    ccf
    adc a,(iy+74)
    ccf
cover_tail_4:
    ld (ev_zp_base+202),a
    ret
outline_073:
    ld hl,ev_bulk_base+480
    jr pawn_rank_mask
outline_074:
    ld hl,ev_bulk_base+488
pawn_rank_mask:
    ld e,c
    add hl,de
    and (hl)
    xor (hl)
    ret
pawn_down2:
    dec (iy+125)
pawn_down1_loop2:
    dec (iy+125)
pawn_downshift2:
    call outline_004
    jr c,pawn_downshift2
    jr nz,pawn_down2
    ret
pawn_down1:
    dec (iy+125)
pawn_downshift1:
    call outline_004
    jr c,pawn_downshift1
    jr nz,pawn_down1
    ret
pawn_up2:
    inc (iy+125)
pawn_up1_loop2:
    inc (iy+125)
pawn_upshift2:
    call outline_004
    jr c,pawn_upshift2
    jr nz,pawn_up2
    ret
pawn_up1:
    inc (iy+125)
pawn_upshift1:
    call outline_004
    jr c,pawn_upshift1
    jr nz,pawn_up1
    ret
root_unmoved:
    add hl,de
    ld a,(hl)
    or a
    ret m
    ld a,l
    and 31
    ld l,a
    ld h,(ev_bulk_base+256)/256
    ld a,(hl)
    or a
    ret
ov_load:
    ld hl,ov_stream
    ld de,ov_target
    jp fixed_decode
ev_code_end:
t6100:
    defb 1,2,3,4,5,6,7,119,2,2,10,10,8,8,6,4
    defb 96,97,98,99,100,101,102,103,32,56,57,58,59,60,61,62
    defb 80,81,82,83,84,85,86,87,0,25,0,37,0,231,0,219
    defb 64,65,66,67,68,69,70,71,8,2,4,2,248,253,252,253
    defb 32,33,34,52,53,36,38,39,44,132,8,16,228,200,48,192
    defb 20,48,55,54,37,35,50,49,1,3,7,14,12,25,42,93
    defb 0,23,22,21,19,18,17,16,7,0,119,112,5,3,117,115
    defb 255,112,113,114,115,116,117,118,16,17,18,19,20,21,22,23
    defb 1,6,2,5,0,7,3,4,96,97,98,99,100,101,102,103
    defb 113,118,114,117,112,119,115,116,1,1,3,3,16,16,9,9
    defb 5,5,3,3,0,0,25,231,0,0,0,0,0,0,37,219
    defb 1,255,3,252,16,240,9,247,5,251,3,252,6,2,8,10
    defb 7,3,9,11,0,0,0,0,1,1,1,1,1,3,2,0
    defb 128,64,32,16,8,4,2,1,0,8,0,3,6,6,25,25
    defb 25,25,20,20,15,15,17,15,0,241,239,0,242,238,225,223
    defb 33,31,18,14,0,241,239,17,15,0,255,240,16,1,0,255
    defb 241,240,239,17,16,15,1,0,0,128,8,136,0,128,8,136
    defb 0,128,8,136
t6f97:
    db 0,12,30,54,84,120,162,0,3,7,12,18,0,16,32,48
    db 64,80,96,112,7,6,5,4,3,2,1,0,0,0,1,2
    db 3,5,0,128,0,0,128,128
t783f:
    db 2,5,114,117,19,20,99,100,18,98,64,160,80,40,20,10
    db 5,2,0,1,2,2,2,128,128,64,128,128,64,17,241,241
    db 241,17,17,0,96,113,112,16,1,1,255,255,255,1,1,0
    db 0,6,7,7,1,0,5,6,7,2,1,0,117,118,119,114
    db 113,112,17,22,97,102,0,3,6,9,9,6,3,0,2,4
    db 8,6,6,8,4,2,0,5,10,15,15,10,5,0,11,9
    db 8,6,5,3,1,0,6,5,4,4,3,2,1,0,17,16
    db 15,13,12,11,10,9,7,6,5,4,3,1,0,28,26,24
    db 22,20,18,16,14,12,10,8,6,4,2,0,12,9,7,5
    db 2,35,28,21,14,7,27,22,16,11,5,20,16,12,8,4
ev_zp: equ ev_zp_base+0
ev_square: equ ev_zp_base+96
ev_occ: equ ev_zp_base+128
ev_material_words: equ ev_material_base+0
ev_attacks: equ ev_bulk_base+0
ev_moved: equ ev_bulk_base+256
ev_type: equ ev_bulk_base+288
ev_pawn_ranks: equ ev_bulk_base+480
ev_pst: equ ev_bulk_base+512
ev_route: equ ev_route_base+0
ev_ram_end: equ ev_route_base+1
ev_endgame: equ ev_zp_base+6
ev_flags: equ ev_zp_base+9
ev_dirty: equ ev_zp_base+26
ev_acc: equ ev_zp_base+202
ev_side: equ ev_zp_base+139
ev_ply: equ ev_zp_base+140
ev_limit: equ ev_zp_base+4
ev_pawn_end_value: equ ev_zp_base+12
ev_score: equ ev_zp_base+200
ev_root_balance: equ ev_zp_base+234
ev_saved_low: equ ev_bulk_base+319
ev_saved_high: equ ev_bulk_base+351
ev_window_low: equ ev_bulk_base+416
ev_window_high: equ ev_bulk_base+448
ov_stream:
    defb 23,62,51,50,25,121,205,73,117,253,134,120,79,205,25,73
    defb 126,205,44,93,242,2,117,201,137,22,20,78,120,95,121,253
    defb 190,121,123,56,20,253,78,121,58,252,121,254,165,32,10,132
    defb 17,6,120,123,32,2,14,0,136,49,21,25,117,201,205,234
    defb 90,253,150,122,205,148,83,50,248,121,58,68,64,253,150,123
    defb 132,11,2,249,121,134,74,131,29,133,94,131,28,4,33,68
    defb 64,78,132,10,131,113,132,58,45,100,117,201,253,78,150,205
    defb 247,91,62,56,50,24,121,62,64,253,78,153,205,10,73,119
    defb 6,25,88,33,245,96,25,126,183,200,253,134,153,79,230,136
    defb 32,100,89,33,128,121,131,15,30,250,195,117,33,248,121,112
    defb 71,205,120,93,254,2,253,70,120,56,75,205,18,73,126,183
    defb 32,68,58,24,121,238,128,131,112,131,61,6,126,183,40,2
    defb 238,128,131,182,2,48,46,131,21,132,78,8,58,25,121,245
    defb 33,25,121,113,131,14,7,245,214,8,254,192,40,11,131,108
    defb 10,120,245,205,152,117,225,124,71,225,124,131,12,131,4,5
    defb 25,121,4,32,137,135,141,22,33,61,64,70,205,35,93,205
    defb 66,94,33,188,120,205,19,94,195,0,117,205,78,95,131,190
    defb 7,6,7,88,33,14,97,25,132,190,12,79,12,13,250,76
    defb 118,230,8,32,6,62,240,132,100,22,5,242,51,118,201,205
    defb 9,95,200,62,15,50,22,121,58,15,123,183,32,111,58,13
    defb 131,5,17,50,58,225,123,33,226,123,182,230,3,254,3,32
    defb 28,58,31,121,133,8,31,19,58,67,64,135,135,103,111,34
    defb 6,125,6,0,62,16,205,13,94,24,9,205,144,95,34,5
    defb 125,50,7,125,58,12,131,55,1,49,136,55,5,224,254,224
    defb 32,27,132,55,5,192,254,192,32,18,131,55,132,54,4,1
    defb 125,6,3,139,54,34,0,125,50,2,125,58,27,121,230,8
    defb 204,181,119,14,15,205,235,93,14,16,205,134,92,12,121,230
    defb 15,32,247,205,145,94,242,222,135,156,1,31,132,156,1,31
    defb 133,156,1,29,133,156,4,238,123,33,237,137,156,1,30,143
    defb 156,3,246,125,6,131,222,137,101,7,245,125,50,247,125,58
    defb 28,132,156,133,55,136,156,131,55,141,156,4,241,125,6,9
    defb 139,54,4,240,125,50,242,133,156,1,2,132,156,1,31,132
    defb 156,1,103,131,156,1,13,131,156,4,254,7,32,245,132,158
    defb 17,123,119,201,6,4,205,253,91,205,209,94,33,149,120,195
    defb 3,95,131,11,6,175,50,65,64,33,133,132,12,132,9,131
    defb 16,2,33,141,132,12,9,58,22,121,71,238,16,50,61,64
    defb 132,21,131,112,24,50,24,121,205,35,93,78,33,63,64,113
    defb 6,7,33,60,64,112,88,33,14,97,25,126,55,131,16,13
    defb 63,142,79,12,13,250,237,119,230,8,204,121,91,131,26,14
    defb 70,5,242,210,119,58,62,64,254,59,216,253,70,150,131,53
    defb 1,126,131,129,4,3,195,235,87,0
; Sargon III integration search control. pyz80 include, no ORG/ROM.
; Links s3_horizon, s3_leaf_route and the mg_* rules ABI. See README.
; Fixed headers: projection/rule state (12), rules undo (9), evaluator journal (6).
; Only the root retains an order table (one original generator ordinal per move).
; The last searched move, in the existing undo, is the generator resume key.
SC_FRAME: equ 27
SC_PLY_LIMIT: equ 32
SC_MAX_ROOT: equ 218           ; maximum legal root width
SC_FIXED: equ SC_FRAME*(SC_PLY_LIMIT-1)+12+SC_MAX_ROOT

; A=depth cap (1..20), HL=arena start, DE=exclusive arena end.
; AF/BC/DE/HL clobbered, iy/IY preserved on return. No UI commit.
sc_search:
    push iy
    call sc_run
    pop iy
    jp ec_map_ready           ; every settled/aborted search publishes the restored root map
sc_run:
    ld (sc_cap),a
    ld (sc_end),de
    push hl
    pop iy
    xor a
    ld l,a
    ld h,a
    ld (sc_out_score),hl
    ld (sc_status),hl            ; adjacent depth byte also starts zero
    ld (sc_abort),a
    ld (tm_reason),a
    dec a
    ld (sc_out_move),a
    ld (sc_out_move+1),a
    ld (sc_out_move+2),a
    ld (sc_pending_move),a        ; no fully searched root candidate yet
    ld a,(sc_cap)
    dec a
    cp 20
    jr c,sc_valid_cap
    xor a
    ret
sc_valid_cap:
    call sc_room
    jp c,sc_fail
    ld (sc_root_list),hl
    ; $A255: collect legal candidates once. mg does its own make/check/undo.
    call mg_generate
    jp c,sc_fail
    ld (sc_count),a
    ld (iy+1),1
    call mg_in_check
    ld (iy+11),a
    ld a,(sc_count)
    or a
    jr nz,sc_first_pass
    call sc_empty_full
    ld (sc_out_score),hl
    ld a,4
    bit 0,(iy+11)
    jp z,sc_exit
    ld a,2
    jp sc_exit
sc_first_pass:
    ld hl,(sc_root_list)         ; keep the initial legal first move independently
    push hl
    ld de,sc_out_move            ; of rotations/work in the unfinished pass
    ld bc,3
    ldir
    ; The temporary root triples may now be overwritten by fixed child frames.
    ld hl,(sc_end)
    ld de,SC_MAX_ROOT
    or a
    sbc hl,de
    ld (sc_root_list),hl
    ld a,(sc_count)
    ld b,a
    xor a
sc_init_order:
    ld (hl),a
    inc a
    inc hl
    djnz sc_init_order
    pop hl
    call sc_init_cache
    call live_search_begin
    call lv_clock_start
    ; Original first pass uses raw horizon 0 ($A264) and root phase 2.
    ld hl,(sc_seed_prev)
    ld (iy+2),l
    ld (iy+3),h
    ld hl,(sc_seed_peer)
    ld (iy+4),l
    ld (iy+5),h
    ld hl,(sc_seed_next)
    call cover_fact_74

    ld a,(sc_level)
    dec a
    jr z,sc_store_depth          ; L1 gets a bounded coverage pass before normal depth 1
sc_one_depth:
    ld a,1
sc_store_depth:
    ld (sc_depth),a
sc_pass:
    ld (iy+0),2
    call cover_fact_89

    xor a
    ld (sc_aa),a
    ld (sc_claimed),a
    ld a,(sc_depth)
    sub 1
    adc a,0                     ; depth 0 and 1 both use raw root horizon 0
    ld (iy+10),a
    ld a,(sc_count)
    ld (sc_remaining),a
    ld hl,(sc_root_list)
    ld (sc_root_cursor),hl

sc_root_candidate:
    ld hl,(sc_root_cursor)
    ld e,(hl)
    ld hl,(sc_root_cache)
    ld a,h
    or a
    jr z,sc_root_seek
    ld d,0
    add hl,de
    add hl,de
    add hl,de
    jr sc_root_have
sc_root_seek:
    ld a,e
    ld b,0
    call mg_seek_move
sc_root_have:
    call sc_child
    jp c,sc_fail
    ld (sc_child_raw),hl
    call sc_unwind_route
    or a
    jr z,sc_root_done_move
    cp 2
    jr z,sc_root_first
    ; $63DF/$63AB: after a winner was claimed, first refresh incumbent
    ; with phase 1 and zero peer; then try the challenger again at phase 0.
    ld a,(sc_claimed)
    or a
    jr z,sc_root_promote
sc_root_refresh:
    call sc_prepare_retry
    ld hl,sc_pending_move
    call sc_child
    jp c,sc_fail
    call sc_unwind_route
    call sc_seed_best
    xor a
    ld (sc_claimed),a
    jr sc_root_candidate
sc_root_first:
    call sc_seed_best
    call sc_copy_candidate
    jr sc_root_done_move
sc_root_promote:
    call sc_seed_best
    call sc_copy_candidate
    ld a,1
    ld (sc_claimed),a
    ; $A306?$A32A: rotate winning record to front; unvisited suffix unchanged.
    ld hl,(sc_root_cursor)

    ld de,(sc_root_list)
    call sc_rotate
sc_root_done_move:
    ld a,(sc_depth)
    cp 4
    jr nz,sc_root_advance
    ld a,(sc_count)
    ld hl,sc_remaining
    cp (hl)
    jr z,sc_root_advance
    call cover_fact_16

    ld de,(sc_child_raw)
    call sc_aa_test
    or a
    jr z,sc_root_advance
    ld (sc_aa),a
sc_root_advance:
    call sc_step_cursor
    jp nz,sc_root_candidate
    call cover_fact_16

    ld (sc_work_score),hl
    call cover_fact_20



    ldir
    ld a,(sc_depth)
    or a
    jr nz,sc_publish_depth
    inc a                       ; published bounded pass is a protected depth-1 result
sc_publish_depth:
    ld (sc_out_depth),a
    ; At this point the entire pass is published and the root is restored.
    call tm_edge
    jr c,sc_fail
sc_published_pass:
    ld a,(sc_depth)
    or a
    jp z,sc_one_depth           ; retain root order and incumbent as for any completed pass
    ld hl,(lv_elapsed)
    ld (sc_elapsed),hl
    call sc_root_stop
    or a
    jr z,sc_complete
    ld a,(sc_depth)
    ld b,a
    ld a,(sc_cap)
    cp b
    jr z,sc_complete
    ld a,b
    inc a
    ld (sc_depth),a
    jp sc_pass
sc_no_legal_fallback:
    ld a,3                      ; never turn root-generation failure into a commit
sc_exit:
    ld (sc_status),a
    jp live_search_end
sc_fail:
    ld a,(sc_abort)
    cp 2
    jr z,sc_keep_partial        ; hard clock: keep its reason and consider a returned move
    jr nc,sc_complete           ; T keeps the published choice or first legal fallback
    ld a,4
    ld (tm_reason),a
sc_keep_partial:
    ld a,(sc_out_depth)
    or a
    jr nz,sc_complete           ; keep the last complete pass unchanged
    ld a,(sc_out_move)           ; untouched sentinel if no complete legal root list
    inc a
    jr z,sc_no_legal_fallback
    ld a,(sc_pending_move)       ; set only after a fully returned root candidate
    inc a
    jr z,sc_complete            ; list is valid; first legal move if no candidate finished
sc_arena_partial:
    call cover_fact_16
    call cover_fact_20
    ldir
sc_complete:
    ld a,1
    jr sc_exit
sc_copy_candidate:
    call sc_undo_addr

    ld de,sc_pending_move
    ld bc,3
    ldir
    ret
; HL=current ordinal address, DE=root order base. Rotate the ordinal,
; leaving the unvisited suffix and the current cursor unchanged.
sc_rotate:
    ld a,(hl)
    or a
    sbc hl,de
    ret z
    ld b,h
    ld c,l
    push af
    push de
    add hl,de
    ld d,h
    ld e,l
    dec hl
    lddr
    pop hl
    pop af
    ld (hl),a
    ret

; Generate child position by real MG make/undo. Parent check freezes horizon.
; In: iy=parent, HL=move triple. Out: HL=child raw, Carry on hard resource stop.
; Parent frame and child arena are disjoint. A leaf can overwrite child peer,
; which aliases parent next in the original; propagate it back after return.
sc_child:
    push hl
    call tm_edge
    jp c,sc_cancel_edge
sc_child_ply_ok:
    ld a,(iy+1)
    cp 26
    jr nz,sc_child_bound
    xor a
    ld (sc_root_cache+1),a
    ld a,26
sc_child_bound:
    cp SC_PLY_LIMIT
    jr nc,sc_child_no_room
    call sc_undo_addr
    ex de,hl
    pop hl
sc_make_site:
    call mg_make
    ld c,1
    call sc_notify
    ld b,(iy+11)
    ld a,(iy+10)
    call sc_margin
    ld b,a
    ld a,(iy+0)
    call sc_child_phase
    ld c,a
    ld a,(iy+1)
    inc a
    ld de,SC_FRAME
    add iy,de
    ld (iy+0),c
    ld (iy+1),a
    ld (iy+10),b
    push iy
    pop hl
    ld de,4-SC_FRAME
    add hl,de
    ld a,(hl)
    inc hl
    ld (iy+2),a
    ld (iy+6),a
    ld a,(hl)
    inc hl
    ld (iy+3),a
    ld (iy+7),a
    ld a,(hl)
    inc hl
    ld (iy+4),a
    ld a,(hl)
    ld (iy+5),a
    jp sc_node
sc_node_done:
    ld c,(iy+4)
    ld b,(iy+5)
    ld de,0-SC_FRAME
    add iy,de
    ld (iy+6),c
    ld (iy+7),b
    push hl
    call sc_undo_addr
sc_undo_site:
    call mg_unmake
    ld c,0
    call sc_notify
    pop hl
    ld a,(sc_abort)
    add a,255                   ; carry iff resource/timer abort (callers consume only CY)
    jr sc_child_return
sc_child_no_room:
    ld a,1
    ld (sc_abort),a
    scf
sc_cancel_edge:
    pop hl
sc_child_return:
    ld a,(iy+1)                 ; root callers still pushed actual return addresses
    dec a                       ; preserve carry across continuation dispatch
    ret z
    jr sc_node_resume

; $62C9: route first. No additional king query before evaluation at $80-$FC.
; If generation follows stand pat, the local value is retained.
sc_node:
    ld a,(sc_depth)
    or a
    jr nz,sc_node_normal
    ld a,(iy+1)
    cp 3
    jr c,sc_node_normal
    call sc_score_leaf
    jp sc_node_best             ; L1 pass 1 only: no further selective extension
sc_node_normal:
    ld a,(iy+10)
    ld b,0
    cp 253
    jr c,sc_node_route
    call mg_in_check
    ld b,a
    ld a,(iy+10)
sc_node_route:
    call s3_horizon
    or a
    jr nz,sc_node_clear
    call sc_score_leaf
    or a
    jr z,sc_node_best
    jr sc_node_gen
sc_score_leaf:
    ld b,(iy+1)
    ld c,(iy+0)
sc_eval_site:
    call ec_leaf
    jp ec_leaf_project
sc_node_clear:
    call cover_fact_89

sc_node_gen:
    call mg_in_check
    ld (iy+11),a
    call sc_node_mode
    xor a
    call mg_seek_move
    or a
    jr nz,sc_node_loop
    bit 0,(iy+11)
    jr nz,sc_node_empty
    bit 7,(iy+10)
    jr z,sc_node_empty
    jr sc_node_best
sc_node_mode:
    ld b,0
    bit 7,(iy+10)
    ret z
    bit 0,(iy+11)
    ret nz
    inc b
    ret
sc_node_loop:
    jp sc_child
sc_node_resume:
    jp c,sc_node_done
    push hl
    call sc_unwind_route
    pop de                    ; raw child for negative phase cutoff
    or a
    jr z,sc_node_next
    cp 2
    jr z,sc_node_seed
    bit 7,(iy+0)
    jr z,sc_node_research
    call sc_negative
    or a
    jr nz,sc_node_best
    jr sc_node_next
sc_node_research:
    ; $63A5/$645F: same candidate, phase 1, peer zero, next=bound.
    call sc_prepare_retry
    call sc_undo_addr
    jr sc_node_loop
sc_node_seed:
    call sc_seed_best
sc_node_next:
    call sc_node_mode
    call sc_undo_addr
    call mg_seek_after
    or a
    jr nz,sc_node_loop
sc_node_best:
    call cover_fact_16

    jp sc_node_done
sc_node_empty:
    call sc_empty_full
    jp sc_node_done

sc_empty_full:
    ld hl,32768
    bit 0,(iy+11)
    ret z
    ld l,(iy+1)
    ld h,0
    ret
sc_prepare_retry:
    ld (iy+0),1
    ld (iy+4),0
    ld (iy+5),0
    call cover_fact_74

    ret
sc_step_cursor:
    ld hl,(sc_root_cursor)

    inc hl
    ld (sc_root_cursor),hl
    ld hl,sc_remaining
    dec (hl)
    ret

; Project the authenticated post-undo branches; HL returns wrapped -child.
; A=0 next, 1 strict improvement, 2 positive-phase forced accept.
sc_unwind_route:
    ex de,hl
    ld hl,0
    or a
    sbc hl,de
    ld a,(iy+0)
    or a
    jr z,sc_unwind_compare
    jp m,sc_unwind_compare
    ld a,2
    ret
sc_unwind_compare:
    ld e,(iy+8)
    ld d,(iy+9)
    call sc_cmp_hl_de
    ld a,0
    ret c
    ret z
    inc a
    ret

; $6380?$639E after a strict improvement in negative phase.
; HL=negated child, DE=raw child; store best, A=1 cut / 0 continue.
sc_negative:
    ld (iy+8),l
    ld (iy+9),h
    push hl
    ex de,hl
    ld e,(iy+4)
    ld d,(iy+5)
    call sc_cmp_hl_de
    pop hl
    ld a,1
    ret c
    ret z                     ; $6396: equality also cuts
    ld e,(iy+2)
    ld d,(iy+3)
    call sc_cmp_hl_de
    jr c,sc_negative_continue
    jr z,sc_negative_continue
    call cover_fact_74

sc_negative_continue:
    xor a
    ret
sc_cmp_hl_de:
    push hl
    or a
    sbc hl,de
    pop hl
    ret
sc_seed_best:
    ; $6484 / $649E: complement peer, copy seed to next and saved value.
    jp s3_leaf_route            ; phase here is always nonnegative
sc_child_phase:
    ; Original table $626A [FF, FF, FF, 02], indexed by parent+1 mod 256.
    cp 2
    ret z
    ld a,255
    ret
sc_margin:
    ; $6283: B is the pre-make check flag, A is the parent horizon.
    inc b
    dec b
    ret nz
    dec a
    ret
sc_aa_test:
    ; $A2C6: (root best + current child's raw) wraps; test high byte <2.
    add hl,de
    ld a,h
    cp 2
    ld a,0
    ret nc
    dec a
    ret
sc_root_stop:
    ; $A143?$A186. sc_soft records the sticky $9F=1 write, not UI status.
    ld a,(sc_work_score+1)
    or a
    jr z,sc_stop
    inc a
    jr z,sc_stop
    ld a,(sc_depth)
    cp 20
    jr nc,sc_stop
    cp 2
    jr nz,sc_stop_level
    ld a,(sc_count)
    cp 1
    jr z,sc_stop
sc_stop_level:
    ld a,(sc_level)
    cp 9
    jr z,sc_again
    ld a,(sc_depth)
    cp 4
    jr nz,sc_stop_budget
    ld a,(sc_aa)
    or a
    jr z,sc_stop
sc_stop_budget:
    ld hl,(sc_budget)
    ld de,(sc_elapsed)
    or a
    sbc hl,de
    jr nc,sc_again
    ld a,1
    ld (tm_reason),a
    jr sc_stop                 ; only foreground search on this image
sc_again:
    ld a,1
    ret
sc_stop:
    xor a
    ret

; Preflight width-independent layout. The initial (one-time) root list
; occupies the otherwise inactive frames and is discarded before descent.
sc_room:
    push iy
    pop hl
    ld de,SC_FIXED
    add hl,de
    ret c
    ld de,(sc_end)
    ex de,hl
    or a
    sbc hl,de
    ret c
    push iy
    pop hl
    ld de,SC_FRAME
    add hl,de
    ld a,255
    ret
; HL=one-time native root list. Discard cache before child 27 even at
; exactly SC_FIXED capacity; search at wider roots never uses this cache.
sc_init_cache:
    xor a
    ld (sc_root_cache+1),a
    ld a,(sc_count)
    cp 43
    ret nc
    ld c,a
    add a,a
    add a,c
    ld c,a
    ld b,0
    push hl
    ld hl,(sc_root_list)
    ld de,-126
    add hl,de
    ld (sc_root_cache),hl
    ex de,hl
    pop hl
    ldir
    ret
sc_notify:
    call sc_undo_addr
    ld b,(iy+1)
    ld a,c
    jp ec_transition            ; sole stock transition (search is never reentrant)

sc_undo_addr:
    push iy
    pop hl
    ld de,12
    add hl,de
    ret

; Optional commit seam. DE=9 user undo bytes. Only successful search (1).
; Caller must still have the same root position; no draw/history/UI policy.
sc_make_selected:
    ld a,(sc_status)
    cp 1
    jr z,sc_commit_once
    xor a
    ret
sc_commit_once:
    xor a
    ld (sc_status),a
    ld hl,sc_out_move
    call mg_make
    xor a
    inc a
    ret

sc_code_end:
sc_level:        defb 9
sc_budget:       defw 0
sc_seed_prev:    defw 0
sc_seed_peer:    defw 0
sc_seed_next:    defw 0
sc_status:       defb 0
sc_out_depth:    defb 0
sc_out_move:     defb 255,255,255
sc_out_score:    defw 0
sc_cap:          defb 0
sc_end:          defw 0
sc_root_list:    defw 0
sc_root_cursor:  defw 0
sc_root_cache:   defw 0
sc_remaining:    defb 0
sc_count:        defb 0
sc_depth:        defb 0
sc_elapsed:      defw 0
sc_work_score:   defw 0
sc_aa:           defb 0
sc_claimed:      defb 0
sc_abort:        defb 0
sc_child_raw:    defw 0
sc_pending_move: defb 0,0,0
sc_globals_end:

; Sargon III search decision slice, not a standalone chess search.
; All addresses in the comments refer to the Apple II's relocated code.

; $62C9-$62D8. A=raw horizon byte $8F, B=raw side-to-move attack mask.
; Return A=0 evaluate now, A=1 stage the node for generation.
; The caller need only query attacks for raw $FD..$FF; B is ignored otherwise.
; No writes. AF clobbered; other registers preserved.
s3_horizon:
        or   a
        jp   p,s3_generate
        cp   253
        jr   c,s3_evaluate
        ld   a,b
        or   a
        jr   nz,s3_generate
s3_evaluate:
        xor  a
        ret
s3_generate:
        ld   a,1
        ret

; $7165-$71A1 and $6444-$645E / $6484-$649D.
; HL=raw evaluator result. iy addresses this 10-byte caller-owned frame:
; +0 phase ($0E3F+ply), +1 original 1-based ply ($8C),
; +2 previous bound ($145E/$147E+ply), +4 peer bound ($145F/$147F+ply),
; +6 next bound ($1460/$1480+ply), +8 raw saved value ($133F/$135F+ply).
; Words little endian. Fields are a projection, not the actual Apple II memory map.
; Returns A=0 unwind, A=1 generation; AF/DE/HL clobbered, iy/IY preserved.
; Comparisons are unsigned, negation wraps, and complement is NOT negation.
s3_leaf_route:
        ld   (iy+8),l
        ld   (iy+9),h
        bit  7,(iy+0)
        jr   z,s3_leaf_seed
        ex   de,hl
        ld   hl,0
        or   a
        sbc  hl,de                 ; -raw evaluator result
        ld   e,(iy+4)
        ld   d,(iy+5)
        or   a
        sbc  hl,de                 ; -result must strictly exceed peer bound
        jr   c,s3_leaf_unwind
        jr   z,s3_leaf_unwind
        ld   a,(iy+1)
        cp   31
        jr   nc,s3_leaf_unwind
        ld   l,(iy+8)
        ld   h,(iy+9)
        ld   e,(iy+2)
        ld   d,(iy+3)
        or   a
        sbc  hl,de                 ; raw value must strictly exceed previous bound
        jr   c,s3_generate
        jr   z,s3_generate
        ld   l,(iy+8)
        ld   h,(iy+9)
        jr   s3_leaf_next
s3_leaf_seed:
        ld   (iy+0),0
        ld   a,l
        cpl
        ld   (iy+4),a
        ld   a,h
        cpl
        ld   (iy+5),a
s3_leaf_next:
        ld   (iy+6),l
        ld   (iy+7),h
        jr   s3_generate
s3_leaf_unwind:
        xor  a
        ret
s3_search_end:

; Sargon III ZX81 rules component (pyz80 include, no ORG/ROM calls).
; Board: 0x88 A1=0, empty=255, P/N/K/Q/R/B doubled + black bit.
; All public calls clobber AF/BC/DE/HL. iy/IY and alternates untouched.
; Caller owns output/undo memory. Globals are scratch, not reentrant.
;
; mg_generate: HL list, A capacity in records (0..255). Return A count,
; HL one past output, carry iff legal moves were truncated. Position unchanged.
; Each record: from, to, promotion (0 or even native piece type).
; mg_generate_tactical: same ABI, captures/promotions only, or all evasions
; if in check. Mirrors the candidate classes at $6974/$6B00, not their order.
mg_generate_tactical:
    push hl
    push af
    call mg_in_check
    ld b,0
    jr nz,mg_tactical_ready
    inc b
mg_tactical_ready:
    pop af
    pop hl
    jr mg_gen_setup
mg_generate:
    ld b,0
mg_gen_setup:
    ld de,0xff77
    ld (mg_seek_key),de
    push af
    xor a
    ld (mg_seek_sp+1),a
    pop af
    jr mg_gen_start
; A=ordinal; B=0 full or B=1 tactical (non-check only).
mg_seek_move:
    ld de,0xff77
    jr mg_seek_setup
; HL=rules undo. Restart on previous origin, ignore its pseudo prefix (before
; legality testing), then return the next legal move. Promo distinguishes all
; four variants; king routes and pawn lists preserve their original order.
mg_seek_after:
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld a,(hl)
    ld (mg_seek_promo),a
    xor a
mg_seek_setup:
    ld (mg_seek_key),de
    ld (mg_seek_sp),sp
    ld hl,mg_seek_record
mg_gen_start:
    ld (mg_out),hl
    ld (mg_room),a
    ld a,b
    ld (mg_tactical),a
    xor a
    ld (mg_count),a
    ld (mg_overflow),a
    ld a,(mg_seek_begin)
mg_gen_square:
    ld (mg_from),a
    call mg_get
    cp 255
    jr z,mg_gen_next
    ld b,a
    ld a,(mg_side)
    xor b
    bit 0,a
    jr nz,mg_gen_next
    xor a
    ld (mg_promo),a
    ld a,b
    and 254
    ld (mg_kind),a
    jr nz,mg_gen_piece
    call mg_gen_pawn
    jr mg_gen_next
mg_gen_piece:
    call mg_gen_dirs
    ld a,(mg_tactical)
    or a
    jr nz,mg_gen_next
    ld a,(mg_kind)
    cp 4
    call z,mg_castles
mg_gen_next:
    ld a,(mg_overflow)
    or a
    jr nz,mg_gen_done
    ld a,(mg_from)
    sub 1
    jr c,mg_gen_done
    bit 3,a
    jr z,mg_gen_square
    sub 8
    jr mg_gen_square
mg_gen_done:
    ld hl,(mg_out)
    ld a,(mg_overflow)
    rrca
    ld a,(mg_count)
    ret

; Get board byte and pointer for valid A; BC/DE survive.
mg_get:
    ; 0x88 (16*rank+file) plus file is even and fits in a byte.
    ; Rotate right to get the same 8*rank+file packed index.
    ld l,a
    and 7
    add a,l
    rrca
    ld hl,mg_board
    add a,l
    ld l,a
    jp nc,mg_get_nowrap
    inc h
mg_get_nowrap:
    ld a,(hl)
    ret

; Candidate A -> C destination; C flag if unusable. Otherwise Z iff empty.
mg_target:
    ld c,a
    and 0x88
    jr nz,mg_target_bad
    ld a,c
    call mg_get
    cp 255
    ret z
    ld b,a
    ld a,(mg_side)
    xor b
    and 1
    jr z,mg_target_bad
    ld a,b
    and 254
    cp 4
    jr z,mg_target_bad
    or 1
    ret
mg_target_bad:
    scf
    ret

mg_gen_dirs:
    ld l,a
    ld h,0
    ld de,mg_dir_ptrs-2
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
mg_dir_loop:
    ld a,(de)
    or a
    ret z
    ld (mg_delta),a
    inc de
    push de
    ld a,(mg_from)
mg_ray_loop:
    ld b,a
    ld a,(mg_delta)
    add a,b
    call mg_target
    jr c,mg_dir_next
    push af
    push bc
    ld a,c
    call mg_try
    pop bc
    pop af
    jr nz,mg_dir_next
    ld a,(mg_kind)
    cp 6
    ld a,c
    jr nc,mg_ray_loop
mg_dir_next:
    pop de
    jr mg_dir_loop

; Pawn travel and diagonal order are <$621C/$621F> in the original.
mg_gen_pawn:
    call mg_forward
    ld (mg_push_delta),a
    ld de,mg_directions
    jr z,mg_pawn_first
    inc de
    inc de
    inc de
mg_pawn_first:
    ld a,(de)
    or a
    jr z,mg_pawn_quiet
    inc de
    push de
    ld c,a
    ld a,(mg_from)
    add a,c
    call mg_target
    jr c,mg_pawn_next
    jr nz,mg_pawn_capture
    ld a,(mg_ep)
    cp c
    jr nz,mg_pawn_next
mg_pawn_capture:
    ld a,c
    call mg_pawn_emit
mg_pawn_next:
    pop de
    jr mg_pawn_first
mg_pawn_quiet:
    ld a,(mg_from)
    ld c,a
    ld a,(mg_push_delta)
    add a,c
    ld c,a
    call mg_get
    cp 255
    ret nz
    ld a,c
    call mg_pawn_emit
    ld a,(mg_from)
    and 0x70
    ld b,a
    ld a,(mg_side)
    or a
    ld a,0x10
    jr z,mg_pawn_home
    ld a,0x60
mg_pawn_home:
    cp b
    ret nz
    ld a,(mg_to)
    ld b,a
    ld a,(mg_push_delta)
    add a,b
    ld c,a
    call mg_get
    cp 255
    ret nz
    ld a,c
    jp mg_try

mg_pawn_emit:
    ld c,a
    and 0x70
    jr z,mg_promote
    cp 0x70
    ld a,c
    jp nz,mg_try
mg_promote:
    ld a,c
    ld (mg_to),a
    ld de,mg_promotions
mg_promo_loop:
    ld a,(de)
    ld (mg_promo),a
    or a
    ret z
    inc de
    push de
    ld a,(mg_to)
    call mg_try
    pop de
    jr mg_promo_loop

; Test the start square, require the rook and a clear corridor, then test
; transit with the king actually moved. mg_try tests the complete final board.
mg_castles:
    ld a,(mg_castling)
    ld b,a
    ld a,(mg_side)
    or a
    ld a,4
    jr z,mg_castle_home
    srl b
    srl b
    ld a,116
mg_castle_home:
    ld c,a
    ld a,(mg_from)
    cp c
    ret nz
    ld a,b
    and 3
    ret z
    push bc
    ld a,(mg_side)
    xor 1
    ld c,a
    ld a,(mg_from)
    call mg_attacked
    pop bc
    ret nz
    push bc
    bit 0,b
    call nz,mg_castle_k
    pop bc
    bit 1,b
    ret z
    ld a,c
    sub 4
    ld c,a
    call mg_castle_rook
    ret nz
    ld c,255
    jr mg_castle_corridor
mg_castle_k:
    ld a,c
    add a,3
    ld c,a
    call mg_castle_rook
    ret nz
    ld c,1
mg_castle_corridor:
    ld a,(mg_from)
    add a,c
    ld b,a
    call mg_get
    cp 255
    ret nz
    ld a,b
    add a,c
    ld d,a
    call mg_get
    cp 255
    ret nz
    bit 7,c
    jr z,mg_castle_test
    ld a,d
    dec a
    call mg_get
    cp 255
    ret nz
mg_castle_test:
    push de
    ld a,b
    ld (mg_to),a
    call mg_test
    pop de
    ret nz
    ld a,d
    jr mg_try
mg_castle_rook:
    ld a,(mg_side)
    or 8
    ld b,a
    ld a,c
    call mg_get
    cp b
    ret

; Apply to the live board, detect enemy attacks on the mover's king, and
; always reverse. Work record survives the attack detector.
mg_in_check:
    ld a,(mg_side)
    jr mg_check_color
mg_test:
    call mg_apply
    ld a,(mg_moved)
    and 1
    call mg_check_color
    push af
    call mg_reverse
    pop af
    ret
mg_check_color:
    call mg_king_ptr
    xor 1
    ld c,a
    ld a,(hl)
    jp mg_attacked

; Generated pseudo move: C = destination, mg_kind = even piece type.
; King moves (including both castle tests) and en passant use the full test.
; For every other move, the defender's king stays put. The attack scanner
; needs only the vacated source and a friendly blocker at the destination.
; Thus a promotion can use its pawn byte: its color/occupancy are identical
; and the scanner never counts friendly pieces as attackers.
; No side, rights, EP, clock, king-cache or undo-record changes on this path.
; Preserves IX/IY and alternate registers, returns A=0/Z iff legal.
mg_probe:
    ld a,(mg_kind)
    cp 4
    jp z,mg_test
    or a
    jr nz,mg_probe_pair
    ld a,(mg_ep)
    cp c
    jp z,mg_test
mg_probe_pair:
    ld a,(mg_from)
    call mg_get
    ld (hl),255
    ld b,a
    push hl
    ld a,c
    call mg_get
    ld (hl),b
    push hl
    push af
    push bc
    ld a,b
    and 1
    call mg_check_color
    ld d,a
    pop bc
    pop af
    pop hl
    ld (hl),a
    pop hl
    ld (hl),b
    ld a,d
    or a
    ret
mg_probe_end:

mg_try:
    ld (mg_to),a
    ld c,a
    ld a,(mg_seek_to)
    inc a
    jr z,mg_try_classify
    dec a
    cp c
    ret nz
    ld a,(mg_seek_promo)
    ld hl,mg_promo
    cp (hl)
    ret nz
    ld a,255
    ld (mg_seek_to),a
    ret
mg_try_classify:
    ld a,(mg_tactical)
    or a
    jr z,mg_try_legal
    ld a,(mg_promo)
    or a
    jr nz,mg_try_legal
    ; C still holds mg_to from mg_try, and mg_get preserves C.
    ld a,c
    call mg_get
    cp 255
    jr nz,mg_try_legal
    ld a,(mg_kind)
    or a
    ret nz
    ld a,(mg_ep)
    cp c
    ret nz
mg_try_legal:
    call mg_probe
    ret nz
    ld a,(mg_room)
    or a
    jr z,mg_try_seek_end
    dec a
    ld (mg_room),a
    ld a,(mg_seek_sp+1)
    or a
    ret nz
    jr mg_store
mg_try_seek_end:
    ld a,(mg_seek_sp+1)
    or a
    jr z,mg_list_full
mg_store:
    ld hl,mg_count
    inc (hl)
    ld hl,(mg_out)
    ld a,(mg_from)
    ld (hl),a
    inc hl
    ld a,(mg_to)
    ld (hl),a
    inc hl
    ld a,(mg_promo)
    ld (hl),a
    inc hl
    ld (mg_out),hl
    ld a,(mg_seek_sp+1)
    or a
    ret z
    ; The rules board has already been reversed. End only this foreground
    ; generator call; all its intervening stack entries are private.
    ld sp,(mg_seek_sp)
    ld hl,mg_seek_record
    ret
mg_list_full:
    ld a,1
    ld (mg_overflow),a
    ret

; mg_make: HL = legal generated record, DE = your 9-byte undo record.
; mg_unmake: HL = undo record, still in immediate post-move position.
; Undo records can outlive subsequent calls (including generation at deeper plies).
mg_make:
    push de
    ld de,mg_from
    ld bc,3
    ldir
    call mg_apply
    pop de
    ld hl,mg_from
mg_copy_undo:
    ld bc,9
    ldir
    ret

mg_apply:
    ld hl,(mg_castling)
    ld (mg_old_castling),hl
    ld hl,(mg_clock)
    ld (mg_old_clock),hl
    ld a,(mg_from)
    call mg_get
    ld (mg_moved),a
    ld (hl),255
    call mg_capture_square
    call mg_get
    ld (mg_taken),a
    ld (hl),255
    ld a,(mg_to)
    call mg_get
    ld a,(mg_moved)
    ld b,a
    ld a,(mg_promo)
    or a
    jr z,mg_apply_piece
    bit 0,b
    jr z,mg_apply_write
    inc a
    jr mg_apply_write
mg_apply_piece:
    ld a,b
mg_apply_write:
    ld (hl),a
    ld a,(mg_from)
    call mg_clear_corner
    ld a,(mg_to)
    call mg_clear_corner
    ld a,255
    ld (mg_ep),a
    ld a,(mg_moved)
    and 254
    jr z,mg_apply_pawn
    cp 4
    jr nz,mg_apply_nonking
    ld a,(mg_side)
    call mg_king_ptr
    ld a,(mg_to)
    ld (hl),a
    ld a,(mg_side)
    or a
    ld b,12
    jr z,mg_apply_king_rights
    ld b,3
mg_apply_king_rights:
    ld a,(mg_castling)
    and b
    ld (mg_castling),a
    ld d,0
    call mg_rook_castle
mg_apply_nonking:
    ld a,(mg_taken)
    cp 255
    jr nz,mg_apply_zero
    ld hl,(mg_clock)
    inc hl
    ld a,h
    or l
    jr nz,mg_apply_clock
    dec hl
    jr mg_apply_clock
mg_apply_pawn:
    call mg_forward
    ld b,a
    ld a,(mg_from)
    add a,b
    ld c,a
    add a,b
    ld b,a
    ld a,(mg_to)
    cp b
    jr nz,mg_apply_zero
    ld a,c
    ld (mg_ep),a
mg_apply_zero:
    ld hl,0
mg_apply_clock:
    ld (mg_clock),hl
    ld a,(mg_side)
    xor 1
    ld (mg_side),a
    ret

mg_unmake:
    ld de,mg_from
    call mg_copy_undo
mg_reverse:
    ld hl,(mg_old_castling)
    ld (mg_castling),hl
    ld hl,(mg_old_clock)
    ld (mg_clock),hl
    ld a,(mg_moved)
    and 1
    ld (mg_side),a
    ld a,(mg_to)
    call mg_get
    ld (hl),255
    call mg_capture_square
    call mg_get
    ld a,(mg_taken)
    ld (hl),a
    ld a,(mg_from)
    call mg_get
    ld a,(mg_moved)
    ld (hl),a
    and 254
    cp 4
    ret nz
    ld a,(mg_side)
    call mg_king_ptr
    ld a,(mg_from)
    ld (hl),a
    ld d,1
    jr mg_rook_castle

; A = capture square. For a valid position and a generated pawn move,
; reaching the previous EP target means the pawn came from an adjacent file.
mg_capture_square:
    ld a,(mg_to)
    ld b,a
    ld a,(mg_old_ep)
    cp b
    ld a,b
    ret nz
    ld a,(mg_moved)
    cp 2
    ld a,b
    ret nc
    call mg_forward
    ld c,a
    ld a,b
    sub c
    ret
mg_forward:
    ld a,(mg_side)
    or a
    ld a,16
    ret z
    ld a,240
    ret
mg_king_ptr:
    ld hl,mg_wking
    or a
    ret z
    inc hl
    ret

; Clear corner-associated rights based on a moved-from or captured-on square.
mg_clear_corner:
    ld c,a
    and 0x70
    ld b,1
    jr z,mg_corner_file
    cp 0x70
    ret nz
    ld b,4
mg_corner_file:
    ld a,c
    and 7
    jr z,mg_corner_left
    cp 7
    ret nz
    jr mg_corner_clear
mg_corner_left:
    sla b
mg_corner_clear:
    ld a,b
    cpl
    ld b,a
    ld a,(mg_castling)
    and b
    ld (mg_castling),a
    ret

; Move the rook on a two-step king move; D controls direction (0 apply,1 undo).
mg_rook_castle:
    ld a,(mg_from)
    ld c,a
    ld a,(mg_to)
    sub c
    cp 2
    jr z,mg_rook_right
    cp 254
    ret nz
    ld a,c
    sub 4
    ld b,a
    ld a,c
    dec a
    jr mg_rook_exchange
mg_rook_right:
    ld a,c
    add a,3
    ld b,a
    ld a,c
    inc a
mg_rook_exchange:
    ld c,a
    bit 0,d
    jr z,mg_rook_transfer
    ld a,b
    ld b,c
    ld c,a
mg_rook_transfer:
    ld a,b
    call mg_get
    ld b,a
    ld (hl),255
    ld a,c
    call mg_get
    ld (hl),b
    ret

; mg_attacked: A = valid 0x88 target, C = attacker color (0/1).
; A=1/NZ attacked; A=0/Z safe. Geometric attacks (including pinned attackers).
; The parent attack.asm XOR maps are a distinct slot-indexed representation;
; scan the same geometry in reverse directly on the hypothetical typed board.
mg_attacked:
    ld (mg_at_square),a
    ld a,c
    ld (mg_at_side),a
    ld de,mg_directions+3
    or a
    jr z,mg_at_pawn
    ld de,mg_directions
mg_at_pawn:
    ld b,c
    call mg_at_jump
    ret nz
    ld a,(mg_at_side)
    or 2
    ld b,a
    ld de,mg_directions+6
    call mg_at_jump
    ret nz
    ld a,(mg_at_side)
    or 8
    ld (mg_at_slider),a
    ld de,mg_directions+20
    call mg_at_rays
    ret nz
    ld a,(mg_at_side)
    or 10
    ld (mg_at_slider),a
    ld de,mg_directions+15
mg_at_rays:
    ld a,(de)
    or a
    ret z
    inc de
    ld c,a
    ld a,(mg_at_square)
mg_at_ray:
    add a,c
    ld b,a
    and 0x88
    jr nz,mg_at_rays
    ld a,b
    and 7
    add a,b
    rrca
    add a,mg_board & 255
    ld l,a
    ld h,mg_board >> 8
    ld a,(hl)
    cp 255
    jr nz,mg_at_first_piece
    ld a,b
    jr mg_at_ray
mg_at_first_piece:
    ld h,a
    ld a,(mg_at_slider)
    cp h
    jr z,mg_at_yes
    ld a,(mg_at_side)
    xor h
    cp 6
    jr z,mg_at_yes
    cp 4
    jr nz,mg_at_rays
    ; An enemy king attacks only from the first square on this ray.
    ld a,(mg_at_square)
    add a,c
    cp b
    jr nz,mg_at_rays
mg_at_yes:
    jp cover_tail_5



mg_at_jump:
    ld a,(de)
    or a
    ret z
    inc de
    ld c,a
    ld a,(mg_at_square)
    add a,c
    ld c,a
    and 0x88
    jr nz,mg_at_jump
    ld a,c
    call mg_get
    cp b
    jr nz,mg_at_jump
    jr mg_at_yes

mg_dir_ptrs:
    defw mg_directions+6,mg_directions+25,mg_directions+25,mg_directions+20,mg_directions+15
mg_directions: equ t6100+230
mg_promotions:
    ; Original codes $84..$87 decode as Q/N/R/B at $99AC..$99AF.
    defb 6,2,8,10,0

mg_work:
mg_from:
    defb 0
mg_to:
    defb 0
mg_promo:
    defb 0
mg_moved:
    defb 0
mg_taken:
    defb 0
mg_old_castling:
    defb 0
mg_old_ep:
    defb 0
mg_old_clock:
    defw 0
mg_out:
    defw 0
mg_count:
    defb 0
mg_room:
    defb 0
mg_overflow:
    defb 0
mg_tactical:
    defb 0
mg_kind:
    defb 0
mg_delta:
    defb 0
mg_push_delta:
    defb 0
mg_at_square:
    defb 0
mg_at_side:
    defb 0
mg_at_slider:
    defb 0
mg_seek_sp: defw 0
mg_seek_key:
mg_seek_begin: defb 0
mg_seek_to: defb 255
mg_seek_promo: defb 0
mg_seek_record: defb 0,0,0
mg_work_end:

; The caller initializes all state, including the king square caches.
mg_board:
    defs 64
mg_side:
    defs 1
mg_castling:
    defs 1
mg_ep:
    defs 1
mg_clock:
    defs 2
mg_wking:
    defs 1
mg_bking:
    defs 1
mg_end:

; Native rules -> permanent evaluator slots. Flat development composition.
; CALL ec_root with the 32 slot squares/types/moved, promotion masks and
; mg position already seeded. Caller owns initial evaluator scratch/context.
EC_SQ: equ ev_zp_base+96
EC_OCC: equ ev_zp_base+128
EC_SIDE: equ ev_zp_base+139
EC_PLY: equ ev_zp_base+140
EC_MOVED: equ ev_bulk_base+256
EC_TYPE: equ ev_bulk_base+288
EC_MAT: equ ev_material_base+0
EC_ACC: equ ev_zp_base+202
EC_PROM: equ ev_zp_base+157
EC_MAP: equ ev_bulk_base+0
EC_MODE: equ ev_material_high+31
EC_LO: equ ev_bulk_base+416
EC_HI: equ ev_bulk_base+448
EC_SCORE: equ ev_zp_base+200
EC_LIMIT: equ ev_zp_base+4
EC_ROUTE: equ ev_route_base+0

ec_root:
    ld (root_stack),sp
    ld sp,turn_arena_end
root_stack_on:
    call ec_root_inner
    ld sp,(root_stack)
root_stack_off:
    ret
root_stack: defw 0
ec_root_inner:
    ld a,18
    ld (ev_zp_base+185),a                ; evaluator's ORIGINAL attack pointer high
    ld hl,32
    ld (EC_LIMIT),hl            ; original $A199..$A19D search start
    ld hl,EC_OCC
 ec_clear:
    ld (hl),128
    inc l
    bit 3,l
    jr z,ec_clear
    ld a,l
    add a,8
    ld l,a
    jr nz,ec_clear
    ld b,0
 ec_seed:
    call ec_sq_ptr
    ld c,(hl)
    bit 7,c
    jr nz,ec_seed_next
    call ec_occ_ptr
    ld (hl),b
 ec_seed_next:
    inc b
    ld a,b
    cp 32
    jr nz,ec_seed
    call ec_sync
    jp ev_root

; Optional CPU-only selected commit. Like sc_make_selected, requires the
; unchanged searched root and DE=9 caller-owned undo bytes; consumes status.
; The committed-move journal is separate from the per-node search arena.
; No UI/history/draw side effects. These wrappers support one commit undo.
ec_make_selected:
    push de
    call sc_make_selected
    pop hl
    or a
    ret z
    call ec_transition_selected
cover_tail_5:
    xor a
    inc a
    ret

ec_unmake_selected:
    push hl
    call mg_unmake
    pop hl
    xor a
    jr ec_transition_selected

; Called AFTER physical mg_make/mg_unmake. iy is the live parent frame;
; HL points to the 9-byte rules undo. iy/IY and alternate set preserved.
; Offsets 21..26 retain the original identities, EP and old moved bytes.
ec_transition:
    push iy
    push iy
    pop de
    ex de,hl
    ld bc,21
    add hl,bc
    ex de,hl
    jr ec_transition_record
ec_transition_selected:
    ; Real commit and rollback leave the full evaluator state ready.
    ; Take an inner return address before saving caller IY in the shared path.
    call ec_transition_commit
    jp ec_map_ready
ec_transition_commit:
    push iy
    ld de,ec_journal
ec_transition_record:
    push de
    ld de,live_undo
    ld bc,9
    ldir
    pop de
    push de
    pop iy
    or a
    jr nz,ec_make
    call ec_undo
    jp ec_finish
 ec_make:
    ld a,(live_undo+0)
    ld c,a
    call ec_occ_ptr
    ld b,(hl)
    ld (iy+0),b
    call ec_moved_ptr
    ld a,(hl)
    ld (iy+4),a
    ld a,(live_undo+1)
    ld c,a
    ld (iy+3),128               ; no rook
    ld (iy+1),128               ; no victim
    ld a,(live_undo+4)
    cp 255
    jr z,ec_rook_probe
    ld a,(live_undo+3)
    cp 2
    jr nc,ec_victim
    ; In a legal capture, a pawn landing on old EP captures off destination.
    ld a,(live_undo+6)
    cp c
    jr nz,ec_victim
    ld a,c
    xor 16
    ld c,a
 ec_victim:
    ld (iy+2),c
    call ec_occ_ptr
    ld b,(hl)
    ld (iy+1),b
    call ec_lift
    call ec_sq_ptr
    ld (hl),128
    call ec_read_mat
    call ec_neg_de
    call ec_add_acc
 ec_rook_probe:
    ld a,(live_undo+3)
    and 254
    cp 4
    jr nz,ec_main_make
    ld a,(live_undo+1)
    ld hl,live_undo+0
    sub (hl)
    cp 2
    jr z,ec_rook_make
    cp 254
    jr nz,ec_main_make
 ec_rook_make:
    call ec_castle_squares
    push af
    call ec_occ_ptr
    ld b,(hl)
    ld (iy+3),b
    call ec_moved_ptr
    ld a,(hl)
    ld (iy+5),a
    call ec_first
    call ec_lift
    pop af
    ld c,a
    call ec_drop
 ec_main_make:
    ld b,(iy+0)
    ld a,(live_undo+0)
    ld c,a
    call ec_lift
    ld a,(live_undo+2)
    or a
    jr z,ec_mover_first
    ld hl,live_undo+3
    or (hl)
    call ec_promote
    jr ec_main_drop
 ec_mover_first:
    call ec_moved_ptr
    call ec_first
 ec_main_drop:
    ld a,(live_undo+1)
    ld c,a
    call ec_drop
 ec_finish:
    call ec_dirty_side
    ; Both back-rank groups are always dirty: occupancy affects slider rays.
    ; A changed pawn-slot identity makes both pawn groups conservatively dirty.
    ; The castle rook can only be an original back-rank identity.
    ld hl,ec_map_dirty
    set 3,(hl)
    bit 3,(iy+0)
    jr z,ec_mark_all
    ld a,(iy+1)
    and 136                   ; bit 7 absent victim; bit 3 back rank
    jr nz,ec_finish_pop
 ec_mark_all:
    set 0,(hl)
 ec_finish_pop:
    pop iy
    ret

ec_undo:
    ld b,(iy+3)
    bit 7,b
    jr nz,ec_main_undo
    call ec_castle_squares
    push bc
    ld c,a
    call ec_lift
    call ec_moved_ptr
    ld a,(iy+5)
    ld (hl),a
    pop bc
    call ec_drop
 ec_main_undo:
    ld b,(iy+0)
    ld a,(live_undo+1)
    ld c,a
    call ec_lift
    ld a,(live_undo+2)
    or a
    jr z,ec_mover_restore
    call ec_promotion_delta
    call ec_neg_de
    ld a,(live_undo+3)
    call ec_set_promotion
 ec_mover_restore:
    call ec_moved_ptr
    ld a,(iy+4)
    ld (hl),a
    ld a,(live_undo+0)
    ld c,a
    call ec_drop
    ld b,(iy+1)
    bit 7,b
    ret nz
    call ec_read_mat
    call ec_add_acc
    ld c,(iy+2)
    jp ec_drop

; C = rook source, A = rook destination; B unchanged.
ec_castle_squares:
    ld a,(live_undo+1)
    and 7
    cp 6
    ld a,(live_undo+0)
    jr z,ec_castle_squares_short
    sub 4
    ld c,a
    add a,3
    ret
ec_castle_squares_short:
    add a,3
    ld c,a
    sub 2
    ret

ec_first:
    ld a,(hl)
    or a
    ret nz
    inc (hl)
    ret

; A=colored promoted type, B=permanent slot.
ec_promote:
    push af
    and 254
    call ec_promotion_delta
    pop af
 ec_set_promotion:
    push af
    push de
    call ec_type_ptr
    ld (hl),a
    and 1
    ld l,a
    ld h,0
    ld de,EC_PROM
    add hl,de
    push hl
    ld a,b
    call cover_fact_41





    pop hl
    xor (hl)                    ; valid pawn promote/undo toggles its slot bit
    ld (hl),a
    pop de
    call ec_add_acc
    push de
    call ec_read_mat
    ex de,hl
    pop de
    add hl,de
    ex de,hl
    call ec_mat_ptr
    ld (hl),e
    ld hl,ev_material_high
    call ec_slot_ptr
    ld (hl),d
    pop af
    ret

; A=promotion type WITHOUT color; signed delta from original $6128/$6138.
ec_promotion_delta:
    ld l,a
    ld h,0
    ld de,ec_promotion_words
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld hl,live_undo+3
    bit 0,(hl)
    ret z
 ec_neg_de:
    xor a
    sub e
    ld e,a
    sbc a,a
    sub d
    ld d,a
    ret
 ec_promotion_words:
    defw 0,537,0,2048,1024,549

ec_add_acc:
    ld hl,(EC_ACC)
    add hl,de
    ld (EC_ACC),hl
    ret
 ec_read_mat:
    call ec_mat_ptr
    ld e,(hl)
    ld hl,ev_material_high
    call ec_slot_ptr
    ld d,(hl)
    ret
 ec_mat_ptr:
    ld hl,EC_MAT
    jr ec_slot_ptr
 ec_type_ptr:
    ld hl,EC_TYPE
    jr ec_slot_ptr
 ec_sq_ptr:
    ld l,b
    set 5,l
    set 6,l
    ld h,EC_SQ/256
    ret
 ec_moved_ptr:
    ld l,b
    ld h,EC_MOVED/256
    ret
 ec_slot_ptr:
    push de
    ld e,b
    ld d,0
    add hl,de
    pop de
    ret
 ec_occ_ptr:
    ld l,c
    set 7,l
    ld h,EC_OCC/256
    ret

; B=slot, C=square, preserved across helpers. Edit only playable occupancy.
ec_lift:
    call ec_occ_ptr
    ld (hl),128
    push bc
    call ev_pst_remove
    pop bc
    ret
 ec_drop:
    call ec_sq_ptr
    ld (hl),c
    call ec_occ_ptr
    ld (hl),b
    push bc
    call ev_pst_add
    pop bc
    ret

; Dirty state: 0 clean, bit 3 back ranks, bit 0 also pawn groups.
; All four groups use the same authentic forward-ray producer. A promoted
; pawn-slot piece may be a slider, so any live promotion takes the full path.
; Changes accumulated across arbitrary unevaluated make/unmake edges are ORed.
ec_dirty_side:
    ld a,(mg_side)
    rlca
    rlca
    rlca
    rlca
    ld (EC_SIDE),a
    ret
ec_sync:
    call ec_dirty_side
    ld a,9                    ; cold context always clears all 256 map bytes
    jr ec_rebuild
ec_map_ready:
    ld a,(ec_map_dirty)
    or a
    ret z
ec_rebuild:
    ld c,a
    xor a
    ld (ec_map_dirty),a
    bit 0,c
    jr nz,ec_build_map
    ld hl,(EC_PROM)
    ld a,h
    or l
    jr nz,ec_build_map
 ec_partial_map:
    ; Clear offsets 08..0F in each map row in both colour halves.
    ; C=8 selects groups [8..15], [24..31]; the other bytes stay untouched.
    ld hl,EC_MAP+8
 ec_clear_partial:
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    ld (hl),a
    inc l
    jr z,ec_ray_init
    set 3,l
    jr ec_clear_partial
 ec_build_map:
    ld hl,EC_MAP
    ld (hl),0
    ld de,EC_MAP+1
    ld bc,255
    ldir                       ; C=0 selects all groups
 ec_ray_init:
    ld b,c
 ec_ray:
    call ec_sq_ptr
    ld a,(hl)
    bit 7,a
    jr nz,ec_next_ray
    ld (atk_square),a
    call ec_type_ptr
    ld a,(hl)
    push bc
    call atk_entry
    pop bc
 ec_next_ray:
    inc b
    ld a,b
    cp 32
    ret z
    and 7
    jr nz,ec_ray
    ld a,b
    or c
    ld b,a
    jr ec_ray
 ec_map_dirty: defb 0

; Leaf adapter reads frame exclusively, evaluator owns original windows in
; its split RAM, writes score and route; ec_leaf_project alone writes frame.
; This composition replaces sc_node's s3_leaf_route call, never runs both.
ec_leaf:
    ld a,b
    ld (EC_PLY),a
    ld e,b
    ld d,0
    ld hl,EC_MODE
    add hl,de
    ld (hl),c
    ld hl,EC_LO
    add hl,de
    ld a,(iy+2)
    ld (hl),a
    inc hl
    ld a,(iy+4)
    ld (hl),a
    inc hl
    ld a,(iy+6)
    ld (hl),a
    ld hl,EC_HI
    add hl,de
    ld a,(iy+3)
    ld (hl),a
    inc hl
    ld a,(iy+5)
    ld (hl),a
    inc hl
    ld a,(iy+7)
    ld (hl),a
    call ec_map_ready         ; all consumed bytes are fresh before evaluator entry
    call ev_leaf
    ld hl,(EC_SCORE)
    ret
 ec_leaf_project:
    ld (iy+8),l
    ld (iy+9),h
    ld e,(iy+1)
    ld d,0
    ld hl,EC_MODE
    add hl,de
    ld a,(hl)
    ld (iy+0),a
    ld hl,EC_LO+1
    add hl,de
    ld a,(hl)
    ld (iy+4),a
    inc hl
    ld a,(hl)
    ld (iy+6),a
    ld hl,EC_HI+1
    add hl,de
    ld a,(hl)
    ld (iy+5),a
    inc hl
    ld a,(hl)
    ld (iy+7),a
    ld a,(EC_ROUTE)
    ret

atk_occupancy: equ EC_OCC
atk_maps: equ EC_MAP
; Sargon III attack-map update, equivalent to Apple II $67CC-$6817.
; All squares use 0x88 with A1=0. Occupancy 0..31 means a piece;
; bit 7 set means empty. The attack maps are the original interleaved shape.
; In: atk_square, B=slot 0..31, A=type (P N K Q R B, doubled + black).
; Out: only this slot's contribution is XORed on/off into atk_maps.
; Scratch is non-reentrant. AF/BC/DE/HL clobbered; iy/IY untouched.
atk_entry:
    ld c,a
    ld a,b
    and 24
    bit 4,a
    jr z,atk_group_ready
    xor 144                   ; slot-colour bit 4 -> map bit 7
 atk_group_ready:
    ld (atk_base),a
    ld a,b
    call cover_fact_41





    ld (atk_bit),a
    ld a,c
    ld l,a
    ld h,0
    ld de,atk_index
    add hl,de
    ld e,(hl)
    ld d,0
    ld hl,atk_steps
    add hl,de
    cp 6
    sbc a,a
    cpl
    ld (atk_slider),a
next_direction:
    ld c,(hl)
    ld a,c
    or a
    ret z
    ld a,(atk_square)
next_square:
    add a,c
    ld b,a
    and 136
    jr nz,end_direction
    ex de,hl                 ; Keep direction pointer in DE, dead to the caller.
    ld a,(atk_base)           ; Low byte is the group offset within the map page.
    or b                     ; Valid 0x88 square bits do not overlap group bits.
    ld l,a
    ld h,122                 ; Attack map: $7A00.
    ld a,(atk_bit)
    xor (hl)
    ld (hl),a
    ld l,b
    set 7,l
    dec h                    ; Occupancy: $7980 plus the square.
    ld a,(atk_slider)
    and (hl)
    ex de,hl
    rlca
    ld a,b
    jr c,next_square
end_direction:
    inc hl
    jr next_direction

; $6738-$6750: combine both opponent slot groups at the king's square.
; Unlike the 6502 wrapper, the caller provides the current king square.
; In: atk_square, atk_side (0 white, 16 black). Out: raw OR mask, Z if safe.
atk_masks: equ t6100+208
atk_index: equ t6100+218
atk_steps: equ t6100+230
atk_square:
    defb 0
atk_base:
    defb 0
atk_bit:
    defb 0
atk_slider:
    defb 0
ec_journal:
    defs 7
    defb 0
live_piece_glyphs:
    defb 53,181,51,179,48,176,54,182,55,183,39,167
tm_key: defb 0
live_thinking: defb 0
rom_dfile: defw 0
turn_status: defb 0
    defs 3

; Between speculative edges (also after a full pass). Poll time once
; per observed frame; the manual latch is sampled even on the same frame.
tm_edge:
    ld a,(tm_key)
    or a
    jr z,tm_clock
    call lv_poll
    ld a,3
    jr tm_latch
tm_clock:
    ld a,(frames)
    ld hl,lv_last
    cp (hl)
    ret z
    xor a
    call lv_hard_stop
    ret nc
    ld a,2
tm_latch:
    ld (sc_abort),a             ; propagate existing make/unmake unwind
    ld (tm_reason),a
    scf
    ret
tm_reason: defb 0              ; 0 normal, 1 time-soft, 2 hard, 3 T, 4 arena
; Sargon III level/clock component; relocate via INCLUDE, no ORG.
; All routines preserve IX,IY, alternate registers and IFF. AF,BC,DE,HL volatile.
; Calls run only in foreground with ROM-compatible video/NMI ownership.

lv_select:                      ; A=1..9; invalid selection: no write
    dec a
    cp 9
    ret nc
    inc a
    ld (lv_level),a
    ld hl,0
    ld (lv_bank),hl
    xor a
    ld (lv_moves),a
    ; fall through: immediately establish new period and thresholds
lv_prepare:                     ; before each engine turn (including book)
    ld a,(lv_level)
    cp 9
    jr z,lv_infinite
    dec a
    ld e,a
    add a,a
    add a,e
    ld e,a
    ld d,0
    ld hl,lv_periods
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld c,(hl)
    ex de,hl                    ; HL=base period credit, C=period length
    ld a,(lv_moves)
    or a
    jr nz,lv_has_period
    push hl
    ld de,(lv_bank)
    add hl,de
    ld (lv_bank),hl
    pop hl
    ld a,c
    ld (lv_moves),a
lv_has_period:
    call lv_div                 ; HL=floor(base/period length), DE preserved
    ld a,(lv_moves)
    sub 10
    jr z,lv_bank_quot
    jr c,lv_plus
    ex de,hl
    ld hl,0
    sbc hl,de                   ; carry clear: negate base/moves
    jr lv_adjust
lv_plus:
    neg                         ; 10-moves
lv_adjust:
    ld b,a
    ld de,(lv_bank)
lv_adjust_loop:
    ex de,hl
    add hl,de
    ex de,hl
    djnz lv_adjust_loop
    ex de,hl
    jr lv_quot
lv_bank_quot:
    ld hl,(lv_bank)
lv_quot:
    ld c,10
    call lv_div
    ld d,h
    ld e,l
    srl h
    rr l
    ld (lv_soft),hl
    add hl,de
    add hl,de
    jr cover_tail_6

lv_infinite:
    ld hl,0
    ld (lv_soft),hl
cover_tail_6:
    ld (lv_hard),hl
    ret

lv_div:                         ; unsigned HL / C (10..60); floor result HL
    xor a
    ld b,16
lv_div_loop:
    add hl,hl
    rla
    cp c
    jr c,lv_div_skip
    sub c
    inc l
lv_div_skip:
    djnz lv_div_loop
    ret

lv_commit:                      ; HL=charged seconds (zero for instant book)
    ex de,hl
    ld hl,(lv_bank)
    or a
    sbc hl,de                   ; native 16-bit wrapping bank (not saturating)
    ld (lv_bank),hl
    ld hl,lv_moves
    dec (hl)
    ret

lv_clock_start:                 ; immediately before calling actual search
    ld hl,(0x4034)
    ld (lv_last),hl
    ld hl,0
    ld (lv_elapsed),hl
    ld (lv_fraction),hl
    ret

lv_poll:                        ; sc_poll callback: HL = elapsed whole seconds
    ld hl,(lv_last)
    ld de,(0x4034)
    ld (lv_last),de
    or a
    sbc hl,de
    res 7,h                     ; low 15 bits, residual PAUSE bit not a tick
    ld a,h
    or l
    jr z,lv_clock_read
    ld de,(lv_fraction)
    add hl,de
    ld a,(lv_hz)
    ld e,a
    ld d,0
    ld bc,(lv_elapsed)
    or a
lv_clock_loop:
    sbc hl,de
    jr c,lv_clock_fraction
    inc bc
    ld a,b
    or c                        ; carry remains clear, Z if seconds wrapped
    jr nz,lv_clock_loop
    dec bc                      ; saturate at 65535 seconds
    ld hl,0
    jr lv_clock_store
lv_clock_fraction:
    add hl,de
lv_clock_store:
    ld (lv_fraction),hl
    ld (lv_elapsed),bc
lv_clock_read:
    ld hl,(lv_elapsed)
    ret

lv_hard_stop:                   ; A nonzero = explicit stop; output Carry
    or a
    jr nz,lv_hard_yes
    call lv_poll
    ld a,(lv_level)
    cp 8
    jr nc,lv_hard_no             ; original level 8 has soft only; 9 untimed
    ld de,(lv_hard)
    or a
    sbc hl,de
    ccf                         ; stop at elapsed >= hard threshold
    ret
lv_hard_no:
    or a
    ret
lv_hard_yes:
    scf
    ret

lv_periods:                     ; little-endian bank, engine turns per period
    defw 5400
    defb 60
    defw 6300
    defb 60
    defw 7200
    defb 60
    defw 8400
    defb 60
    defw 4650
    defb 30
    defw 6600
    defb 40
    defw 10800
    defb 30
    defw 24000
    defb 40

lv_state:
lv_level:    defb 1
lv_bank:     defw 0
lv_moves:    defb 0
lv_soft:     defw 0
lv_hard:     defw 0
lv_last:     defw 0
lv_elapsed:  defw 0
lv_fraction: defw 0
lv_hz:       defb 50             ; integrate with actual PAL/NTSC selection

cover_fact_0:
    ld e,c
    ld hl,ev_zp_base+128
    add hl,de
    ld a,(hl)
    ret
cover_fact_10:
    ld e,c
    ld hl,t6100+0
    add hl,de
    ld a,(hl)
    ret
cover_fact_16:
    ld l,(iy+8)
    ld h,(iy+9)
    ret
cover_fact_20:
    ld (sc_out_score),hl
    ld hl,sc_pending_move
    ld de,sc_out_move
    ld bc,3
    ret
cover_fact_26:
    ld e,c
    ld hl,ev_bulk_base+480
    add hl,de
    ret
cover_fact_31:
    ld e,c
    ld hl,ev_bulk_base+488
    add hl,de
    ret
cover_fact_36:
    ld e,b
    ld hl,ev_bulk_base+288
    add hl,de
    ret
cover_fact_41:
    and 7
    ld l,a
    ld h,0
    ld de,atk_masks
    add hl,de
    ld a,(hl)
    ret
cover_fact_49:
    ld hl,ev_zp_base+25
    srl (hl)
    ret
cover_fact_53:
    ld hl,ev_bulk_base+8
    add hl,de
    ld a,(hl)
    ret
cover_fact_58:
    ld hl,ev_bulk_base+136
    add hl,de
    ld a,(hl)
    ret
cover_fact_63:
    ld e,b
    ld hl,t6100+230
    add hl,de
    ld a,(hl)
    ret
cover_fact_69:
    ld l,b
    set 7,l
    ld h,ev_material_base/256
    ret
cover_fact_74:
    ld (iy+6),l
    ld (iy+7),h
    ret
cover_fact_82:
    and 7
    ld e,a
    ld hl,t6100+208
    add hl,de
    ld a,(hl)
    ret
cover_fact_89:
    ld (iy+8),0
    ld (iy+9),0
    ret
ec_image_end:

    org turn_arena
ov_target:
v7cc4:
    ld a,51
v7cc6:
    ld (ev_zp_base+25),a
    call v7d08
    add a,(iy+120)
    ld c,a
    call ptrfc
    ld a,(hl)
    call outline_001
    jp p,v7cc6
    ret
v7cde:
    ld a,51
v7ce0:
    ld (ev_zp_base+25),a
    call v7d08
    ld c,(iy+120)
    ld e,a
    ld a,c
    cp (iy+121)
    ld a,e
    jr c,v7cf9
    ld c,(iy+121)
    ld a,(ev_zp_base+252)
    cp 165
    jr nz,v7cf9
    ld e,a
    ld a,c
    cp (iy+120)
    ld a,e
    jr nz,v7cf9
    ld c,0
v7cf9:
    call ptrfc
    ld a,(hl)
    call outline_001
    jp p,v7ce0
    ret
v7d08:
    call v82d7
    sub (iy+122)
    call v78df
    ld (ev_zp_base+248),a
    ld a,(ev_early+8)
    sub (iy+123)
    call v78df
    ld (ev_zp_base+249),a
    ret
v7d1f:
    ld a,51
v7d21:
    ld (ev_zp_base+25),a
    call v82d7
    ld c,a
    call ptrfc
    ld a,(hl)
    ld (ev_zp_base+248),a
    ld hl,ev_early+8
    ld c,(hl)
    call ptrfc
    ld a,(hl)
    add a,(iy+120)
    call outline_001
    jp p,v7d21
    ret
v7d40:
    ld c,(iy-106)
    call v83f1
    ld a,56
    ld (ev_zp_base+24),a
    ld a,64
    ld c,(iy-103)
    call ptrbe
    ld (hl),a
v7d4f:
    ld b,25
v7d51:
    ld e,b
    ld hl,t6100+230
    add hl,de
    ld a,(hl)
    or a
    ret z
    add a,(iy-103)
    ld c,a
    and 136
    jr nz,v7da5
    ld e,c
    ld hl,ev_zp_base+128
    add hl,de
    ld a,(hl)
    or a
    jp m,v7d6f
    ld hl,ev_zp_base+248
    ld (hl),b
    ld b,a
    call outline_005
    cp 2
    ld b,(iy+120)
    jr c,v7da5
v7d6f:
    call ptrb8
    ld a,(hl)
    or a
    jr nz,v7da5
    ld a,(ev_zp_base+24)
    xor 128
    ld (ev_zp_base+249),a
    call ptrbe
    ld a,(hl)
    or a
    jr z,v7d7f
    xor 128
v7d7f:
    cp (iy+121)
    jr nc,v7da5
    ld a,(ev_zp_base+24)
    call ptrbe
    ld (hl),a
    ld a,(ev_zp_base+25)
    push af
    ld hl,ev_zp_base+25
    ld (hl),c
    ld a,(ev_zp_base+24)
    push af
    sub 8
    cp 192
    jr z,v7d9f
    ld (ev_zp_base+24),a
    ld a,b
    push af
    call v7d4f
    pop hl
    ld a,h
    ld b,a
v7d9f:
    pop hl
    ld a,h
    ld (ev_zp_base+24),a
    pop hl
    ld a,h
    ld (ev_zp_base+25),a
v7da5:
    inc b
    jr nz,v7d51
v7da8:
    ret
v7da9:
    ld c,(iy-106)
    call v83f1
    ld hl,ev_early+1
    ld b,(hl)
    call outline_000
    call outline_025
    ld hl,30908
    call outline_020
    jp v7cc4
v7dc9:
    call outline_054
    ld (ev_zp_base+248),a
    ld b,7
v7dd3:
    ld e,b
    ld hl,t6100+255
    add hl,de
    ld a,(hl)
    add a,(iy+120)
    ld c,a
    inc c
    dec c
    jp m,v7de4
    and 8
    jr nz,v7de4
    ld a,240
    call ptrbe
    ld (hl),a
v7de4:
    dec b
    jp p,v7dd3
    ret
v7de8:
    call outline_047
    ret z
v7df3:
    ld a,15
    ld (ev_zp_base+22),a
    ld a,(ev_bulk_base+271)
    or a
    jr nz,v7e82
v7dff:
    ld a,(ev_bulk_base+269)
    or a
    jr nz,v7e41
    ld a,(ev_bulk_base+481)
    ld hl,ev_bulk_base+482
    or (hl)
    and 3
    cp 3
    jr nz,v7e30
    ld a,(ev_zp_base+31)
    and 3
    cp 3
    jr nz,v7e30
    ld a,(ev_early+7)
    add a,a
    add a,a
    ld h,a
    ld l,a
    ld (ev_bulk_base+774),hl
    ld b,0
    ld a,16
    call outline_019
    jr v7e41
v7e30:
    call outline_066
    ld (ev_bulk_base+773),hl
    ld (ev_bulk_base+775),a
v7e41:
    ld a,(ev_bulk_base+268)
    or a
    jr nz,v7e82
    ld a,(ev_bulk_base+481)
    ld hl,ev_bulk_base+482
    or (hl)
    and 224
    cp 224
    jr nz,v7e71
    ld a,(ev_zp_base+31)
    and 192
    cp 192
    jr nz,v7e71
    ld a,(ev_early+7)
    add a,a
    ld h,a
    ld l,a
    ld (ev_bulk_base+769),hl
    ld b,3
    ld a,16
    call outline_019
    jr v7e82
v7e71:
    call outline_066
    ld (ev_bulk_base+768),hl
    ld (ev_bulk_base+770),a
v7e82:
    ld a,(ev_zp_base+27)
    and 8
    call z,v7fc6
v7e8b:
    ld c,15
    call outline_016
    ld c,16
v7ea3:
    call v847e
    inc c
    ld a,c
    and 15
    jr nz,v7ea3
    call outline_034
    jp p,v7ea3
    ret
v7eb7:
    call outline_047
    ret z
v7ec2:
    ld a,31
    ld (ev_zp_base+22),a
    ld a,(ev_bulk_base+287)
    or a
    jr nz,v7f51
v7ece:
    ld a,(ev_bulk_base+285)
    or a
    jr nz,v7f10
    ld a,(ev_bulk_base+494)
    ld hl,ev_bulk_base+493
    or (hl)
    and 3
    cp 3
    jr nz,v7eff
    ld a,(ev_zp_base+30)
    and 3
    cp 3
    jr nz,v7eff
    ld a,(ev_early+7)
    add a,a
    add a,a
    ld h,a
    ld l,a
    ld (ev_bulk_base+1014),hl
    ld b,6
    ld a,240
    call outline_019
    jr v7f10
v7eff:
    call outline_066
    ld (ev_bulk_base+1013),hl
    ld (ev_bulk_base+1015),a
v7f10:
    ld a,(ev_bulk_base+284)
    or a
    jr nz,v7f51
    ld a,(ev_bulk_base+494)
    ld hl,ev_bulk_base+493
    or (hl)
    and 224
    cp 224
    jr nz,v7f40
    ld a,(ev_zp_base+30)
    and 192
    cp 192
    jr nz,v7f40
    ld a,(ev_early+7)
    add a,a
    ld h,a
    ld l,a
    ld (ev_bulk_base+1009),hl
    ld b,9
    ld a,240
    call outline_019
    jr v7f51
v7f40:
    call outline_066
    ld (ev_bulk_base+1008),hl
    ld (ev_bulk_base+1010),a
v7f51:
    ld a,(ev_zp_base+27)
    and 2
    call z,v7fc6
v7f5a:
    ld c,31
    call outline_016
    ld c,103
v7f72:
    call v847e
    dec c
    ld a,c
    and 15
    cp 7
    jr nz,v7f72
    call outline_034
    jp p,v7f72
    ret
v7f88:
    ld b,4
    call v83f4
    call outline_041
v7f92:
    ld hl,30869
    jp outline_046
v7f9e:
    call v83f4
    xor a
    ld (ev_early+5),a
    ld hl,30853
    jp outline_046
v7fb2:
    xor a
    ld (ev_early+5),a
    call v83f4
    ld hl,30861
    jp outline_046
v7fc6:
    ld a,(ev_zp_base+22)
    ld b,a
    xor 16
    ld (ev_early+1),a
    xor a
    ld (ev_early+5),a
    ld a,(ev_early+7)
    ld (ev_zp_base+24),a
    call outline_000
    ld c,(hl)
    ld hl,ev_early+3
    ld (hl),c
    ld b,7
v7fdf:
    ld hl,ev_early+0
    ld (hl),b
    ld e,b
    ld hl,t6100+255
    add hl,de
    ld a,(hl)
    scf
    ld hl,ev_early+3
    ccf
    adc a,(hl)
    ld c,a
    inc c
    dec c
    jp m,v7ff3
    and 8
    call z,v836d
v7ff3:
    ld hl,ev_early+0
    ld b,(hl)
    dec b
    jp p,v7fdf
    ld a,(ev_early+2)
    cp 59
    ret c
    ld b,(iy-106)
    call outline_000
    ld a,(hl)
    and 15
    cp 3
    jp ov_resume
ov_end:
