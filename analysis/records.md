# Records (VERIFIED-BINARY)

Specimens: `samples/source/REC.PAS` (plain record) and
`RECV.PAS` (variant record). Both run-verified (`30 42`
and `7`).

For a global record, field access is plain absolute
addressing — no base pointer, no runtime call:

```asm
; p : record age, score : integer;   (p at FCF4h)
LD HL,001Eh ; LD (FCF4h),HL      ; p.age := 30
LD HL,002Ah ; LD (FCF6h),HL      ; p.score := 42
LD HL,(FCF4h) ...                ; writeln(p.age)
```

Variant parts share one address, as DOCUMENTED:

```asm
; shape: case kind : char of 'c': (radius); 'r': (width, height)
LD A,L ; LD (FCF3h),A            ; s.kind := 'c' (tag, 1 byte)
LD HL,00007h ; LD (FCF4h),HL     ; s.radius := 7 (offset +1)
```

No tag check is emitted on variant access (even with the
default `{$R+}`) — the compiler trusts the program. The
record occupies `FCF3h..` with the largest variant; the
remaining Data bytes in this specimen are the work area
at the top of the data segment.
