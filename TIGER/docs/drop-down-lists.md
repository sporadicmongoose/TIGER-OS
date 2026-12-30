# Drop-down lists (UI Library)

A closed box showing the chosen entry; pressed, it opens a list. It opens
downward, or upward if there is no room below, and has a scroll bar only when
it needs one. The calls and the record are in `include/uilib.inc`.

| Call | Takes | Gives |
|---|---|---|
| `UI_DROP` | U = the record | the closed box is drawn (13 rows) |
| `UI_DHIT` | U = the record, on a press or a release | A = 0 not the list's; 1 chosen (B = the entry); 2 the list's own (opened, scrolled, or closed with nothing chosen) |
| `UI_DKEY` | U = the record, A = a key | as `UI_DHIT`. Up and down choose, ENTER opens and takes, BREAK closes with what was chosen before |

## The record

`UD_SIZE` (15) bytes that the program keeps: a list box's record and one more.

    d_size          fdb     104             ; UL_X: left
                    fcb     51,100,6,12     ; UL_Y, UL_W, UL_ROWS (most shown
                                            ;   when open), UL_RH
                    fdb     0               ; UL_TAB: the entries' address
                    fcb     10,3            ; UL_ESZ (an entry's size), UL_CNT
                    fcb     0,0             ; UL_TOP, UL_SEL (the chosen one)
                    fcb     0,0,0           ; UL_FLG, then the library's own
    entries         fcc     "Plain"
                    fcb     0,0,0,0,0       ; each entry UL_ESZ bytes, zero-filled
                    fcc     "Bold"
                    fcb     0,0,0,0,0,0
                    fcc     "Outline"
                    fcb     0,0,0

`UL_TAB` is an address: a program is position independent, so store it when
the program starts (`leax entries,pcr` / `stx d_size+UL_TAB,pcr`).

    UID     d_size,UI_DROP          ; draw it

## Rules

- While a list is open (`UL_FLG` bit 6, `UD_OPEN`), give it every press,
  release and key before anything else.
- What the open list covers is saved and put back. If there is no memory for
  that, the program's `recoverVector` is called, so set it to redraw.
- A list does not know about windows in front of it. Use in a window of the
  Window Manager has not been tried.
