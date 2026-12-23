# CASE and WITH (VERIFIED-BINARY)

Specimens: `samples/source/CASE.PAS` (`case` with
`otherwise`, labels 1..3) and `samples/source/WITH.PAS`
(`with r do` on a two-field record). Runtime-verified
output: `20`, and `1` / `2`.

PolyPascal's CASE default is the reserved word
`otherwise`, not `else` (Error 49 otherwise).

## CASE: subtractive chain

The selector is loaded once and tested by repeated
subtraction — each step restores the value with
`ADD HL,DE` before the next comparison:

```asm
LD HL,(x)                       ; selector
LD DE,00001h ; OR A ; SBC HL,DE ; JP NZ,next-label
LD HL,0000Ah ; LD (i),HL        ; body for 1
JP end
next-label:
ADD HL,DE                       ; restore selector
LD DE,00002h ; OR A ; SBC HL,DE ; JP NZ,next-label
...
; otherwise body falls through, no final JP
```

A linear O(n) chain, no jump table.

## WITH: hidden base-pointer slot

`with r do` stores the record's address in a hidden
slot (here `FCF8h` in the work area); field access
adds the field offset to the slot value:

```asm
LD HL,0FCF4h ; LD (0FCF8h),HL   ; with r do
; a := 1 (offset 0): LD HL,1 ; EX DE,HL
;                    LD HL,(0FCF8h) ; LD (HL),E ...
; b := 2 (offset 2): LD HL,(0FCF8h) ; LD DE,00002h
;                    ADD HL,DE ; PUSH HL ...
```
