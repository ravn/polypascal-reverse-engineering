PROGRAM delhost; {$A+,C-,R-,V-,I-}

TYPE
  str_3 = STRING[3];
  str_8 = STRING[8];
  str_14 = STRING[14];
  str_255 = STRING[255];
  r_2ptr = ^r_2;
  r_6ptr = ^r_6;
  r_30ptr = ^r_30;
  r_180ptr = ^r_180;
  r_191ptr = ^r_191;
  r_489ptr = ^r_489;
  r_670ptr = ^r_670;
  r_2 = RECORD
    f0: char;
  END;
  r_6 = RECORD
    pad_4: ARRAY[1..4] OF byte;
    f4: integer;
  END;
  r_30 = RECORD
    f0: integer;
    f2: integer;
    f4: ARRAY[1..26] OF byte;
  END;
  r_180 = RECORD
    pad_4: ARRAY[1..4] OF byte;
    f4: integer;
    pad_178: ARRAY[1..172] OF byte;
    f178: integer;
  END;
  r_191 = RECORD
    CASE integer OF
      0: (f0: FILE OF byte;
        f176: integer;
        f178: integer;
        f180: integer;
        f182: integer;
        f184: boolean;
        f185: integer;
        f187: integer;
        f189: integer);
      1: (pad_4: ARRAY[1..4] OF byte;
        f4: integer;
        f6: integer;
        pad_12: ARRAY[1..4] OF byte;
        f12: byte;
        f13: ARRAY[1..8] OF char;
        f21: ARRAY[1..3] OF char);
    END;
  r_489 = RECORD
    f0: byte;
    f1: integer;
    f3: ARRAY[1..16] OF r_30;
    f483: r_191ptr;
    f485: integer;
    f487: boolean;
  END;
  r_670 = RECORD
    pad_3: ARRAY[1..3] OF byte;
    f3: ARRAY[1..16] OF r_30;
    f483: r_191ptr;
    f485: integer;
    f487: boolean;
    pad_668: ARRAY[1..180] OF byte;
    f668: integer;
  END;
  arr_F185ptr = ^arr_F185;
  arr_F185 = RECORD
    pad_483: ARRAY[1..483] OF byte;
    f483: integer;
    f485: integer;
    f487: boolean;
    pad_668: ARRAY[1..180] OF byte;
    f668: integer;
  END;

VAR
  v_FCF6: integer;
  v_FCF5: boolean;
  v_FB0F: ARRAY[1..243] OF integer;
  v_FB0D: integer;
  a_F185: ARRAY[1..16] OF arr_F185;
  a_F17B: ARRAY[1..16] OF integer;
  v_F0F7: ARRAY[1..66] OF integer;
  v_F0F5: integer;
  v_F0EB: ARRAY[1..5] OF integer;
  v_F0E9: integer;
  v_F01C: ARRAY[1..102] OF integer;
  v_F01A: integer;

PROCEDURE proc_8B1B(v_F179: r_191ptr; v_F177: integer);
VAR
  v_F16F: r_191ptr;
BEGIN
  IF v_FCF6 <> 0 THEN
  BEGIN
    v_F16F := v_F179;
    writeln;
    writeln('PolyFile I/O Error ', v_FCF6);
    writeln('File ', chr(v_F16F^.f12 + 64), ':', v_F16F^.f13, '.', v_F16F^.f21, ' Record ', v_F177);
    writeln('Program terminated');
    halt;
  END;
END;

PROCEDURE proc_8BF2(v_F16B: r_191ptr; v_F169: integer; VAR v_F167);
VAR
  b_F167: byte AT v_F167;
BEGIN
  seek(v_F16B^.f0, v_F169);
  read(v_F16B^.f0, b_F167);
  v_FCF6 := iores;
  proc_8B1B(v_F16B, v_F169);
END;

PROCEDURE proc_8C2A(v_F15D: r_191ptr; v_F15B: integer; VAR v_F159);
VAR
  b_F159: byte AT v_F159;
BEGIN
  seek(v_F15D^.f0, v_F15B);
  write(v_F15D^.f0, b_F159);
  v_FCF6 := iores;
  proc_8B1B(v_F15D, v_F15B);
END;

FUNCTION proc_8F1A(v_F0F3: r_6ptr): integer;
BEGIN
  v_F0F5 := v_F0F3^.f4;
END;

FUNCTION proc_8F34(v_F0E7: r_180ptr): integer;
BEGIN
  v_F0E9 := (v_F0E7^.f4 - v_F0E7^.f178) - 1;
END;

PROCEDURE proc_8FD2(VAR v_F0D3: r_670; v_F0D1: integer);
VAR
  v_F0C7: integer;
  at_v_F0D3: ARRAY[0..maxint] OF byte AT v_F0D3;
BEGIN
  IF v_F0D1 <> 25 THEN
  BEGIN
    FOR v_F0C7 := 1 TO 16 DO
    BEGIN
      move(v_F0D3.f3[v_F0C7], at_v_F0D3[(((v_F0C7 - 1) * (v_F0D1 + 5)) + 3)], v_F0D1 + 5);
    END;
  END;
END;

PROCEDURE proc_90D6(v_F0B7: r_191ptr; v_F0A8: str_14; v_F0A6: integer; v_F0A4: integer);
VAR
  v_F09A: integer;

  PROCEDURE proc_8C62(v_F14F: r_191ptr; v_F140: str_14; v_F13E: integer);
    BEGIN
      assign(v_F14F^.f0, v_F140);
      rewrite(v_F14F^.f0);
      v_FCF6 := iores;
      IF v_FCF6 = 3 THEN
      BEGIN
        v_FCF5 := FALSE;
      END ELSE
      BEGIN
        proc_8B1B(v_F14F, 0);
        v_F14F^.f6 := v_F13E;
        v_F14F^.f176 := -1;
        v_F14F^.f178 := 0;
        v_F14F^.f180 := 0;
        v_F14F^.f182 := 0;
        move(v_F14F^.f176, v_FB0D, 8);
        proc_8C2A(v_F14F, 0, v_FB0D);
        v_FCF5 := TRUE;
      END;
    END;
BEGIN
  v_F09A := ((v_F0A6 + 5) * 16) + 3;
  proc_8C62(v_F0B7, v_F0A8, v_F09A);
  v_F0B7^.f184 := v_F0A4 <> 0;
  v_F0B7^.f185 := v_F0A6;
  v_F0B7^.f187 := 0;
  v_F0B7^.f189 := 0;
END;

PROCEDURE proc_9160(v_F098: r_191ptr; v_F089: str_14; v_F087: integer; v_F085: integer);
VAR
  v_F07B: integer;

  PROCEDURE proc_8D30(v_F134: r_191ptr; v_F125: str_14; v_F123: integer);
    BEGIN
      assign(v_F134^.f0, v_F125);
      reset(v_F134^.f0);
      v_FCF6 := iores;
      IF v_FCF6 = 2 THEN
      BEGIN
        v_FCF5 := FALSE;
      END ELSE
      BEGIN
        IF v_FCF6 = 1 THEN
        BEGIN
          v_FCF6 := 0;
        END;
        proc_8B1B(v_F134, 0);
        v_F134^.f6 := v_F123;
        proc_8BF2(v_F134, 0, v_FB0D);
        move(v_FB0D, v_F134^.f176, 8);
        v_FCF5 := TRUE;
      END;
    END;
BEGIN
  v_F07B := ((v_F087 + 5) * 16) + 3;
  proc_8D30(v_F098, v_F089, v_F07B);
  v_F098^.f184 := v_F085 <> 0;
  v_F098^.f185 := v_F087;
  v_F098^.f187 := v_F098^.f180;
  v_F098^.f189 := 0;
END;

PROCEDURE proc_91F2(v_F079: r_191ptr);
VAR
  v_F071: r_670ptr;
  v_F06F: integer;

  PROCEDURE proc_8DD4(v_F119: r_191ptr);
    BEGIN
      move(v_F119^.f176, v_FB0D, 8);
      proc_8C2A(v_F119, 0, v_FB0D);
      close(v_F119^.f0);
      v_FCF6 := iores;
      proc_8B1B(v_F119, 0);
    END;
BEGIN
  FOR v_F06F := 1 TO 5 DO
  BEGIN
    v_F071 := ptr(addr(a_F185[v_F06F]));
    IF v_F071^.f483 = v_F079 THEN
    BEGIN
      v_F071^.f483 := NIL;
      IF v_F071^.f487 THEN
      BEGIN
        proc_8FD2(v_F071^, v_F079^.f185);
        proc_8C2A(v_F079, v_F071^.f485, v_F071^);
        v_F071^.f487 := FALSE;
      END;
    END;
  END;
  v_F079^.f180 := v_F079^.f187;
  proc_8DD4(v_F079);
END;

PROCEDURE proc_92B9(v_F06D: integer);
VAR
  v_F063: integer;
  v_F061: integer;
BEGIN
  v_F063 := 1;
  WHILE (a_F17B[v_F063] <> v_F06D) AND (v_F063 < 5) DO
  BEGIN
    v_F063 := v_F063 + 1;
  END;
  FOR v_F061 := v_F063 TO (5 - 1) DO
  BEGIN
    a_F17B[v_F061] := a_F17B[v_F061 + 1];
  END;
  a_F17B[5] := v_F06D;
END;

PROCEDURE proc_9363(v_F05F: r_191ptr; v_F05D: integer; VAR v_F05B: r_489ptr);
VAR
  v_F053: r_670ptr;
  v_F051: integer;
  v_F04F: integer;
  v_F04C: boolean;

  PROCEDURE proc_9054(VAR v_F0C5: r_670; v_F0C3: integer);
  VAR
    v_F0B9: integer;
    at_v_F0C5: ARRAY[0..maxint] OF byte AT v_F0C5;
    BEGIN
      IF v_F0C3 <> 25 THEN
      BEGIN
        FOR v_F0B9 := 16 DOWNTO 1 DO
        BEGIN
          move(at_v_F0C5[(((v_F0B9 - 1) * (v_F0C3 + 5)) + 3)], v_F0C5.f3[v_F0B9], v_F0C3 + 5);
        END;
      END;
    END;
BEGIN
  v_F04C := FALSE;
  FOR v_F04F := 1 TO 5 DO
  BEGIN
    IF NOT(v_F04C) THEN
    BEGIN
      v_F053 := ptr(addr(a_F185[v_F04F]));
      IF (v_F053^.f483 = v_F05F) AND (v_F053^.f485 = v_F05D) THEN
      BEGIN
        v_F051 := v_F04F;
        v_F04C := TRUE;
      END;
    END;
  END;
  IF NOT(v_F04C) THEN
  BEGIN
    v_F051 := a_F17B[1];
    v_F053 := ptr(addr(a_F185[v_F051]));
    IF v_F053^.f487 THEN
    BEGIN
      proc_8FD2(v_F053^, v_F053^.f483^.f185);
      proc_8C2A(v_F053^.f483, v_F053^.f485, v_F053^);
    END;
    proc_8BF2(v_F05F, v_F05D, v_F053^);
    proc_9054(v_F053^, v_F05F^.f185);
    v_F053^.f483 := v_F05F;
    v_F053^.f485 := v_F05D;
    v_F053^.f487 := FALSE;
  END;
  proc_92B9(v_F051);
  v_F05B := ptr(addr(a_F185[v_F051]));
END;

PROCEDURE proc_94E0(v_F04A: r_191ptr; VAR v_F048: integer; VAR v_F046: r_2ptr);
VAR
  v_F03E: r_670ptr;
  v_F03C: integer;

  PROCEDURE proc_8E15(v_F10F: r_191ptr; VAR v_F10D: integer; VAR v_F10B);
  VAR
    b_F10B: byte AT v_F10B;
    BEGIN
      IF v_F10F^.f176 = -1 THEN
      BEGIN
        v_F10D := v_F10F^.f4;
      END ELSE
      BEGIN
        v_F10D := v_F10F^.f176;
        proc_8BF2(v_F10F, v_F10D, v_FB0D);
        move(v_FB0D, v_F10F^.f176, 2);
        v_F10F^.f178 := v_F10F^.f178 - 1;
      END;
      proc_8C2A(v_F10F, v_F10D, b_F10B);
    END;
BEGIN
  v_F03C := a_F17B[1];
  v_F03E := ptr(addr(a_F185[v_F03C]));
  IF v_F03E^.f487 THEN
  BEGIN
    proc_8FD2(v_F03E^, v_F03E^.f483^.f185);
    proc_8C2A(v_F03E^.f483, v_F03E^.f485, v_F03E^);
  END;
  proc_8E15(v_F04A, v_F048, v_F03E^);
  v_F03E^.f483 := v_F04A;
  v_F03E^.f485 := v_F048;
  v_F03E^.f487 := FALSE;
  proc_92B9(v_F03C);
  v_F046 := ptr(addr(a_F185[v_F03C]));
END;

PROCEDURE proc_95BE(v_F03A: r_489ptr);
BEGIN
  v_F03A^.f487 := TRUE;
END;

PROCEDURE proc_95D5(VAR v_F030: r_489ptr);
VAR
  v_F028: r_489 AT v_F030;

  PROCEDURE proc_8EBE(v_F101: r_191ptr; v_F0FF: integer);
    BEGIN
      move(v_F101^.f176, v_FB0D, 2);
      proc_8C2A(v_F101, v_F0FF, v_FB0D);
      v_F101^.f176 := v_F0FF;
      v_F101^.f178 := v_F101^.f178 + 1;
    END;
BEGIN
  proc_8EBE(v_F028.f483, v_F028.f485);
  v_F028.f483 := NIL;
  v_F028.f487 := FALSE;
END;

FUNCTION proc_9657(VAR v_F018; VAR v_F016; v_F014: integer; v_F012: integer; v_F011: boolean): integer;
VAR
  k_F018: str_255 AT v_F018;
  k_F016: str_255 AT v_F016;
BEGIN
  IF k_F018 = k_F016 THEN
  BEGIN
    IF v_F011 THEN
    BEGIN
      v_F01A := v_F014 - v_F012;
    END ELSE
    BEGIN
      v_F01A := 0;
    END;
  END ELSE
  BEGIN
    IF k_F018 > k_F016 THEN
    BEGIN
      v_F01A := 1;
    END ELSE
    BEGIN
      v_F01A := -1;
    END;
  END;
END;

PROCEDURE proc_96D0(v_F007: r_191ptr);
BEGIN
  v_F007^.f189 := 0;
END;

PROCEDURE proc_A136(v_EFFD: r_191ptr; VAR v_EFFB: integer; VAR v_EFF9: integer);
VAR
  v_EFF1: r_191ptr;
  v_EFF0: boolean;
  v_EFEE: r_489ptr;

  PROCEDURE proc_96EF(v_EFD4: integer; v_EFD2: integer; v_EFD0: integer);
  VAR
    v_EFF0: boolean;
    v_EFC6: integer;
    v_EFC4: integer;
    v_EFC2: integer;
    v_EFC0: integer;
    v_EFBE: r_489ptr;
    v_EFBC: r_489ptr;
    v_EFBA: r_489ptr;
    BEGIN
      proc_9363(v_EFFD, v_EFD4, v_EFBE);
      proc_9363(v_EFFD, v_EFD2, v_EFBC);
      IF v_EFD0 < v_EFBE^.f0 THEN
      BEGIN
        v_EFD0 := v_EFD0 + 1;
        v_EFC0 := v_EFBE^.f3[v_EFD0].f2;
        proc_9363(v_EFFD, v_EFC0, v_EFBA);
        v_EFC4 := ((v_EFBA^.f0 - 8) + 1) DIV 2;
        v_EFBC^.f3[8] := v_EFBE^.f3[v_EFD0];
        v_EFBC^.f3[8].f2 := v_EFBA^.f1;
        IF v_EFC4 > 0 THEN
        BEGIN
          FOR v_EFC6 := 1 TO (v_EFC4 - 1) DO
          BEGIN
            v_EFBC^.f3[v_EFC6 + 8] := v_EFBA^.f3[v_EFC6];
          END;
          v_EFBE^.f3[v_EFD0] := v_EFBA^.f3[v_EFC4];
          v_EFBE^.f3[v_EFD0].f2 := v_EFC0;
          v_EFBA^.f1 := v_EFBA^.f3[v_EFC4].f2;
          v_EFBA^.f0 := v_EFBA^.f0 - v_EFC4;
          FOR v_EFC6 := 1 TO v_EFBA^.f0 DO
          BEGIN
            v_EFBA^.f3[v_EFC6] := v_EFBA^.f3[v_EFC6 + v_EFC4];
          END;
          v_EFBC^.f0 := (8 - 1) + v_EFC4;
          v_EFF0 := FALSE;
          proc_95BE(v_EFBA);
        END ELSE
        BEGIN
          FOR v_EFC6 := 1 TO 8 DO
          BEGIN
            v_EFBC^.f3[v_EFC6 + 8] := v_EFBA^.f3[v_EFC6];
          END;
          FOR v_EFC6 := v_EFD0 TO (v_EFBE^.f0 - 1) DO
          BEGIN
            v_EFBE^.f3[v_EFC6] := v_EFBE^.f3[v_EFC6 + 1];
          END;
          v_EFBC^.f0 := 16;
          v_EFBE^.f0 := v_EFBE^.f0 - 1;
          proc_95D5(v_EFBA);
          v_EFF0 := v_EFBE^.f0 < 8;
        END;
        proc_95BE(v_EFBC);
      END ELSE
      BEGIN
        IF v_EFD0 = 1 THEN
        BEGIN
          v_EFC0 := v_EFBE^.f1;
        END ELSE
        BEGIN
          v_EFC0 := v_EFBE^.f3[v_EFD0 - 1].f2;
        END;
        proc_9363(v_EFFD, v_EFC0, v_EFBA);
        v_EFC2 := v_EFBA^.f0 + 1;
        v_EFC4 := (v_EFC2 - 8) DIV 2;
        IF v_EFC4 > 0 THEN
        BEGIN
          FOR v_EFC6 := (8 - 1) DOWNTO 1 DO
          BEGIN
            v_EFBC^.f3[v_EFC6 + v_EFC4] := v_EFBC^.f3[v_EFC6];
          END;
          v_EFBC^.f3[v_EFC4] := v_EFBE^.f3[v_EFD0];
          v_EFBC^.f3[v_EFC4].f2 := v_EFBC^.f1;
          v_EFC2 := v_EFC2 - v_EFC4;
          FOR v_EFC6 := (v_EFC4 - 1) DOWNTO 1 DO
          BEGIN
            v_EFBC^.f3[v_EFC6] := v_EFBA^.f3[v_EFC6 + v_EFC2];
          END;
          v_EFBC^.f1 := v_EFBA^.f3[v_EFC2].f2;
          v_EFBE^.f3[v_EFD0] := v_EFBA^.f3[v_EFC2];
          v_EFBE^.f3[v_EFD0].f2 := v_EFD2;
          v_EFBA^.f0 := v_EFC2 - 1;
          v_EFBC^.f0 := (8 - 1) + v_EFC4;
          v_EFF0 := FALSE;
          proc_95BE(v_EFBC);
        END ELSE
        BEGIN
          v_EFBA^.f3[v_EFC2] := v_EFBE^.f3[v_EFD0];
          v_EFBA^.f3[v_EFC2].f2 := v_EFBC^.f1;
          FOR v_EFC6 := 1 TO (8 - 1) DO
          BEGIN
            v_EFBA^.f3[v_EFC6 + v_EFC2] := v_EFBC^.f3[v_EFC6];
          END;
          v_EFBA^.f0 := 16;
          v_EFBE^.f0 := v_EFBE^.f0 - 1;
          proc_95D5(v_EFBC);
          v_EFF0 := v_EFBE^.f0 < 8;
        END;
        proc_95BE(v_EFBA);
      END;
      proc_95BE(v_EFBE);
    END;

  PROCEDURE proc_9621(VAR v_F026; v_F024: integer);
  VAR
    a_F026: ARRAY[0..maxint] OF byte AT v_F026;
    BEGIN
      IF a_F026[0] >  v_F024 THEN
      BEGIN
        a_F026[0] := v_F024;
      END;
    END;

  PROCEDURE proc_9D9A(v_EFB8: integer);
  VAR
    v_EFF0: boolean;
    v_EFEC: integer;
    v_EFDE: integer;
    v_EFD6: r_489ptr;
    v_EFB0: r_489ptr;
    v_EFAE: integer;
    v_EFAC: integer;
    v_EFAA: r_489ptr;
    BEGIN
      proc_9363(v_EFFD, v_EFB8, v_EFAA);
      v_EFB0 := v_EFAA;
      v_EFAC := v_EFB0^.f3[v_EFB0^.f0].f2;
      IF v_EFAC <> 0 THEN
      BEGIN
        v_EFAE := v_EFB0^.f0;
        proc_9D9A(v_EFAC);
        IF v_EFF0 THEN
        BEGIN
          proc_96EF(v_EFB8, v_EFAC, v_EFAE);
        END;
      END ELSE
      BEGIN
        proc_9363(v_EFFD, v_EFEC, v_EFD6);
        v_EFB0^.f3[v_EFB0^.f0].f2 := v_EFD6^.f3[v_EFDE].f2;
        v_EFD6^.f3[v_EFDE] := v_EFB0^.f3[v_EFB0^.f0];
        v_EFB0^.f0 := v_EFB0^.f0 - 1;
        v_EFF0 := v_EFB0^.f0 < 8;
        proc_95BE(v_EFD6);
        proc_95BE(v_EFAA);
      END;
    END;

  PROCEDURE proc_9ED9(v_EFEC: integer);
  VAR
    v_EFF0: boolean;
    v_EFE4: r_489ptr;
    v_EFE2: integer;
    v_EFE0: integer;
    v_EFDE: integer;
    v_EFDC: integer;
    v_EFDA: integer;
    v_EFD8: integer;
    v_EFD6: r_489ptr;
    BEGIN
      IF v_EFEC = 0 THEN
      BEGIN
        v_FCF5 := FALSE;
        v_EFF0 := FALSE;
      END ELSE
      BEGIN
        proc_9363(v_EFFD, v_EFEC, v_EFD6);
        v_EFE4 := v_EFD6;
        v_EFDC := 1;
        v_EFDA := v_EFE4^.f0;
        REPEAT
          v_EFDE := (v_EFDC + v_EFDA) DIV 2;
          v_EFE2 := proc_9657(v_EFF9, v_EFE4^.f3[v_EFDE].f4, v_EFFB, v_EFE4^.f3[v_EFDE].f0, v_EFFD^.f184);
          IF v_EFE2 <= 0 THEN
          BEGIN
            v_EFDA := v_EFDE - 1;
          END;
          IF v_EFE2 >= 0 THEN
          BEGIN
            v_EFDC := v_EFDE + 1;
          END;
        UNTIL v_EFDC > v_EFDA;
        IF v_EFDA = 0 THEN
        BEGIN
          v_EFD8 := v_EFE4^.f1;
        END ELSE
        BEGIN
          v_EFD8 := v_EFE4^.f3[v_EFDA].f2;
        END;
        IF v_EFDC - v_EFDA > 1 THEN
        BEGIN
          v_EFFB := v_EFE4^.f3[v_EFDE].f0;
          IF v_EFD8 = 0 THEN
          BEGIN
            v_EFE4^.f0 := v_EFE4^.f0 - 1;
            v_EFF0 := v_EFE4^.f0 < 8;
            FOR v_EFE0 := v_EFDE TO v_EFE4^.f0 DO
            BEGIN
              v_EFE4^.f3[v_EFE0] := v_EFE4^.f3[v_EFE0 + 1];
            END;
            proc_95BE(v_EFD6);
          END ELSE
          BEGIN
            proc_9D9A(v_EFD8);
            IF v_EFF0 THEN
            BEGIN
              proc_96EF(v_EFEC, v_EFD8, v_EFDA);
            END;
          END;
        END ELSE
        BEGIN
          proc_9ED9(v_EFD8);
          IF v_EFF0 THEN
          BEGIN
            proc_96EF(v_EFEC, v_EFD8, v_EFDA);
          END;
        END;
      END;
    END;
BEGIN
  v_EFF1 := v_EFFD;
  proc_9621(v_EFF9, v_EFF1^.f185);
  v_FCF5 := TRUE;
  proc_9ED9(v_EFF1^.f187);
  IF v_EFF0 THEN
  BEGIN
    proc_9363(v_EFFD, v_EFF1^.f187, v_EFEE);
    IF v_EFEE^.f0 = 0 THEN
    BEGIN
      v_EFF1^.f187 := v_EFEE^.f1;
      proc_95D5(v_EFEE);
    END;
  END;
  v_EFF1^.f189 := 0;
END;

BEGIN
END.
