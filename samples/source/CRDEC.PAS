PROGRAM crossref; {$R-}

TYPE
  str_1 = STRING[1];
  str_32 = STRING[32];
  str_64 = STRING[64];
  str_127 = STRING[127];
  s_32ptr = ^str_32;
  r_4ptr = ^r_4;
  r_11ptr = ^r_11;
  r_4 = RECORD
    f0: integer;
    f2: r_4ptr;
  END;
  r_11 = RECORD
    f0: s_32ptr;
    f2: boolean;
    f3: r_4ptr;
    f5: r_4ptr;
    f7: r_11ptr;
    f9: r_11ptr;
  END;

VAR
  v_FCF6: integer;
  v_FCF4: integer;
  v_FCF2: integer;
  v_FCF0: integer;
  v_FCEF: char;
  v_FCEE: boolean;
  v_FCED: boolean;
  v_FCEC: boolean;
  v_FCEB: boolean;
  v_FC6B: str_127;
  v_FC69: r_11ptr;
  v_FBB9: text;
  v_FB09: text;

FUNCTION proc_A67D: real;
BEGIN
  IF memavail > 0 THEN
  BEGIN
    proc_A67D := memavail;
  END ELSE
  BEGIN
    proc_A67D := 65536.0 - memavail;
  END;
END;

PROCEDURE proc_A6D6;
VAR
  v_FAF1: integer;
  v_FAEF: integer;
BEGIN
  IF v_FCF2 <= v_FCF0 THEN
  BEGIN
    v_FCEF := v_FC6B[v_FCF2];
    v_FCF2 := v_FCF2 + 1;
    IF (v_FCEF >= 'a') AND (v_FCEF <= 'z') THEN
    BEGIN
      v_FCEF := chr(ord(v_FCEF) - 32);
    END;
  END ELSE
  BEGIN
    IF NOT eof(v_FBB9) THEN
    BEGIN
      readln(v_FBB9, v_FC6B);
      v_FCF6 := v_FCF6 + 1;
      IF v_FCEC THEN
      BEGIN
        write(v_FB09, '<', v_FCF6:5, '> ');
        v_FAEF := 8;
        FOR v_FAF1 := 1 TO len(v_FC6B) DO
        BEGIN
          IF v_FC6B[v_FAF1] <> chr(9) THEN
          BEGIN
            write(v_FB09, v_FC6B[v_FAF1]);
            v_FAEF := v_FAEF - 1;
            IF v_FAEF = 0 THEN
            BEGIN
              v_FAEF := 8;
            END;
          END ELSE
          BEGIN
            write(v_FB09, '':v_FAEF);
            v_FAEF := 8;
          END;
        END;
        writeln(v_FB09);
      END ELSE
      BEGIN
        write('.');
        IF v_FCF6 MOD 50 = 0 THEN
        BEGIN
          writeln;
        END;
      END;
      v_FCF0 := len(v_FC6B);
      v_FCF2 := 1;
      v_FCEF := ' ';
    END ELSE
    BEGIN
      v_FCEF := chr(26);
    END;
  END;
END;

PROCEDURE proc_AA91(v_FACE: str_32; v_FACD: boolean);
VAR
  v_FAC3: r_4ptr;

  PROCEDURE proc_A8A2(VAR v_FAC1: r_11ptr);
  VAR
    v_FAB9: r_11ptr;
    BEGIN
      IF v_FAC1 = NIL THEN
      BEGIN
        new(v_FAC1);
        v_FAB9 := v_FAC1;
        allocate(v_FAB9^.f0, len(v_FACE) + 1);
        v_FAB9^.f0^ := v_FACE;
        v_FAB9^.f2 := v_FACD;
        IF NOT(v_FAB9^.f2) THEN
        BEGIN
          new(v_FAB9^.f3);
          v_FAB9^.f3^.f0 := v_FCF6;
          v_FAB9^.f3^.f2 := NIL;
          v_FAB9^.f5 := v_FAB9^.f3;
          v_FCF4 := v_FCF4 + 1;
        END;
        v_FAB9^.f7 := NIL;
        v_FAB9^.f9 := NIL;
      END ELSE
      BEGIN
        IF v_FACE < v_FAC1^.f0^ THEN
        BEGIN
          proc_A8A2(v_FAC1^.f7);
        END ELSE
        BEGIN
          IF v_FACE > v_FAC1^.f0^ THEN
          BEGIN
            proc_A8A2(v_FAC1^.f9);
          END ELSE
          BEGIN
            v_FAB9 := v_FAC1;
            IF NOT(v_FAB9^.f2) THEN
            BEGIN
              IF v_FCF6 <> v_FAB9^.f5^.f0 THEN
              BEGIN
                new(v_FAC3);
                v_FAC3^.f0 := v_FCF6;
                v_FAC3^.f2 := NIL;
                v_FAB9^.f5^.f2 := v_FAC3;
                v_FAB9^.f5 := v_FAC3;
              END;
            END;
          END;
        END;
      END;
    END;
BEGIN
  proc_A8A2(v_FC69);
END;

PROCEDURE proc_AABB;
TYPE
  t_A4C5 = ARRAY[1..44] OF STRING[9];
CONST
  c_A4C5: t_A4C5 = ('LABEL','ELSE','CASE','AT','AND','ARRAY','BEGIN','DIV',
    'CODE','CONST','DO','DOWNTO','FOR','EXTERNAL','END','EXOR','FILE',
    'GOTO','FORWARD','FUNCTION','IF','IN','REPEAT','OTHERWISE','NOT','MOD',
    'NIL','OF','OR','PROGRAM','PACKED','PROCEDURE','RECORD','TO','SHR',
    'SET','SHL','STRING','THEN','VAR','TYPE','UNTIL','WHILE','WITH');
VAR
  v_FAAF: integer;
  v_FA6E: str_64;
  v_FA2D: str_64;
  v_FA2B: str_1;
BEGIN
  v_FCEB := FALSE;
  writeln;
  writeln('      PolyPascal Cross Reference Generator');
  writeln;
  writeln('                  Version 1.1');
  writeln;
  writeln('               Copyright (C) 1985');
  writeln('            PolyData MicroCenter A/S');
  writeln;
  writeln;
  write('Input file name (default .PAS)? ');
  readln(v_FA6E);
  write('Output file name (default printer)? ');
  readln(v_FA2D);
  write('Print source listing (Y/N)? ');
  readln(v_FA2B);
  writeln;
  v_FCEE := FALSE;
  v_FCED := FALSE;
  IF pos('.', v_FA6E) = 0 THEN
  BEGIN
    v_FA6E := v_FA6E + '.PAS';
  END;
  assign(v_FBB9, v_FA6E);
  {$I-} reset(v_FBB9); {$I+}
  IF iores > 0 THEN
  BEGIN
    writeln('Input File Error');
    v_FCEB := TRUE;
  END ELSE
  BEGIN
    v_FCEE := TRUE;
    IF v_FA2D = '' THEN
    BEGIN
      v_FA2D := 'LST:';
    END;
    assign(v_FB09, v_FA2D);
    {$I-} rewrite(v_FB09); {$I+}
    IF iores > 0 THEN
    BEGIN
      writeln('Output File Error');
      v_FCEB := TRUE;
    END ELSE
    BEGIN
      v_FCED := TRUE;
      v_FCEC := (v_FA2B = 'Y') OR (v_FA2B = 'y');
      v_FC69 := NIL;
      FOR v_FAAF := 1 TO 44 DO
      BEGIN
        proc_AA91(c_A4C5[v_FAAF], TRUE);
      END;
      v_FCF6 := 0;
      v_FCF4 := 0;
      v_FCF2 := 1;
      v_FCF0 := 0;
      proc_A6D6;
    END;
  END;
END;

PROCEDURE proc_AFD2;
VAR
  v_FA1D: real;

  PROCEDURE proc_AE74;
  CONST
    s_AE0E: SET OF '0'..'F' = ['0'..'9', 'A'..'F'];

    PROCEDURE proc_AE11;
    CONST
      s_AE08: SET OF '0'..'_' = ['0'..'9', 'A'..'Z', '_'];
    VAR
      v_F9EC: str_32;
      BEGIN
        v_F9EC := '';
        REPEAT
          v_F9EC := v_F9EC + v_FCEF;
          proc_A6D6;
        UNTIL NOT(v_FCEF IN s_AE08);
        proc_AA91(v_F9EC, FALSE);
      END;
    BEGIN
      CASE v_FCEF OF
        'A'..'Z','_':
        proc_AE11;
        '''':
        BEGIN
        REPEAT
          REPEAT
            proc_A6D6;
          UNTIL (v_FCEF = '''') OR (v_FCEF = chr(26));
          proc_A6D6;
        UNTIL v_FCEF <> '''';
        END;
        '$':
        BEGIN
        REPEAT
          proc_A6D6;
        UNTIL NOT(v_FCEF IN s_AE0E);
        END;
        '{':
        BEGIN
        REPEAT
          proc_A6D6;
        UNTIL (v_FCEF = '}') OR (v_FCEF = chr(26));
        proc_A6D6;
        END;
        '(':
        BEGIN
        proc_A6D6;
        IF v_FCEF = '*' THEN
        BEGIN
          proc_A6D6;
          REPEAT
            WHILE (v_FCEF <> '*') AND (v_FCEF <> chr(26)) DO
            BEGIN
              proc_A6D6;
            END;
            proc_A6D6;
          UNTIL (v_FCEF = ')') OR (v_FCEF = chr(26));
          proc_A6D6;
        END;
        END;
        OTHERWISE
        proc_A6D6;
      END;
    END;
BEGIN
  v_FA1D := proc_A67D;
  WHILE (v_FCEF <> chr(26)) AND (proc_A67D > 100.0) DO
  BEGIN
    proc_AE74;
  END;
  IF NOT(v_FCEC) THEN
  BEGIN
    IF v_FCF6 MOD 50 <> 0 THEN
    BEGIN
      writeln;
    END;
    writeln;
  END;
  IF proc_A67D <= 100.0 THEN
  BEGIN
    writeln('Symbol Table Overflow');
    v_FCEB := TRUE;
  END ELSE
  BEGIN
    writeln(v_FCF6, ' lines read from input file.');
    writeln(v_FCF4, ' identifiers processed.');
    writeln(v_FA1D - proc_A67D:0:0, ' bytes used, ', proc_A67D:0:0, ' free.');
    IF v_FCEC THEN
    BEGIN
      write(v_FB09, chr(12));
    END;
  END;
END;

PROCEDURE proc_B270;
VAR
  v_F9E2: integer;
  v_F9E0: r_4ptr;

  PROCEDURE proc_B171(v_F9DE: r_11ptr);
  VAR
    v_F9D6: r_11ptr;
    BEGIN
      IF v_F9DE <> NIL THEN
      BEGIN
        proc_B171(v_F9DE^.f7);
        v_F9D6 := v_F9DE;
        IF NOT(v_F9D6^.f2) THEN
        BEGIN
          write(v_FB09, v_F9D6^.f0^);
          v_F9E0 := v_F9D6^.f3;
          v_F9E2 := 1;
          REPEAT
            IF v_F9E2 MOD 8 = 1 THEN
            BEGIN
              writeln(v_FB09);
            END;
            write(v_FB09, v_F9E0^.f0:8);
            v_F9E0 := v_F9E0^.f2;
            v_F9E2 := v_F9E2 + 1;
          UNTIL v_F9E0 = NIL;
          writeln(v_FB09);
        END;
        proc_B171(v_F9DE^.f9);
      END;
    END;
BEGIN
  proc_B171(v_FC69);
  write(v_FB09, chr(12));
END;

BEGIN
  proc_AABB;
  IF NOT(v_FCEB) THEN
  BEGIN
    proc_AFD2;
  END;
  IF NOT(v_FCEB) THEN
  BEGIN
    proc_B270;
  END;
  IF v_FCEE THEN
  BEGIN
    close(v_FBB9);
  END;
  IF v_FCED THEN
  BEGIN
    close(v_FB09);
  END;
END.
