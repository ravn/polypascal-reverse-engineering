PROGRAM calc; {$R-}

TYPE
  str_48 = STRING[48];

VAR
  v_FCF6: integer;
  v_FCE4: ARRAY[1..9] OF integer;
  v_FCDE: real;
  v_FCAD: str_48;

PROCEDURE proc_8C79(VAR v_FCAB: str_48);
VAR
  v_FCA1: integer;
BEGIN
  FOR v_FCA1 := 1 TO len(v_FCAB) DO
  BEGIN
    IF (v_FCAB[v_FCA1] >= 'a') AND (v_FCAB[v_FCA1] <= 'z') THEN
    BEGIN
      v_FCAB[v_FCA1] := chr(ord(v_FCAB[v_FCA1]) - 32);
    END;
  END;
END;

PROCEDURE proc_94A5(VAR v_FC9F: str_48; VAR v_FC9D: real; v_FC97: real; VAR v_FC95: integer);
VAR
  v_FC8B: integer;
  v_FC8A: char;

  PROCEDURE proc_8D0D;
    BEGIN
      REPEAT
        v_FC8B := v_FC8B + 1;
        IF v_FC8B <= len(v_FC9F) THEN
        BEGIN
          v_FC8A := v_FC9F[v_FC8B];
        END ELSE
        BEGIN
          v_FC8A := chr(13);
        END;
      UNTIL v_FC8A <> ' ';
    END;

  FUNCTION proc_93FA: real;
  VAR
    v_FC6E: real;
    v_FC6D: char;

  FUNCTION proc_931A: real;
  VAR
    v_FC59: real;
    v_FC53: real;
    v_FC52: char;

  FUNCTION proc_9202: real;
  VAR
    v_FC3E: real;
    v_FC38: real;
    v_FC32: real;

  FUNCTION proc_91B9: real;

  FUNCTION proc_8DB4: real;
  TYPE
    { probably enum: 8 entries, indexed byte-wide by CASE/FOR var v_FC08 }
    enum_8D7C = (enum_8D7C_0, enum_8D7C_1, enum_8D7C_2, enum_8D7C_3, enum_8D7C_4, enum_8D7C_5, enum_8D7C_6, enum_8D7C_7);
    t_8D7C = ARRAY[enum_8D7C] OF STRING[6];
  CONST
    c_8D7C: t_8D7C = ('ABS','SQRT','SIN','COS','TAN','ARCTAN','LN','EXP');
  VAR
    v_FC14: integer;
    v_FC12: integer;
    v_FC10: integer;
    v_FC0F: boolean;
    v_FC09: real;
    v_FC08: enum_8D7C;
    BEGIN {proc_8DB4}
      IF v_FC8A IN ['0'..'9'] THEN
      BEGIN
        v_FC14 := v_FC8B;
        REPEAT
          proc_8D0D;
        UNTIL NOT(v_FC8A IN ['0'..'9', '.']);
        IF v_FC8A IN ['E', 'e'] THEN
        BEGIN
          proc_8D0D;
          IF v_FC8A IN ['+', '-'] THEN
          BEGIN
            proc_8D0D;
          END;
          WHILE v_FC8A IN ['0'..'9'] DO
          BEGIN
            proc_8D0D;
          END;
        END;
        val(copy(v_FC9F, v_FC14, (v_FC8B - v_FC14)), v_FC09, v_FC12);
        IF v_FC12 <> 0 THEN
        BEGIN
          v_FC8B := (v_FC14 + v_FC12) - 1;
          v_FC8A := '?';
        END;
      END ELSE
      BEGIN
        IF v_FC8A = 'P' THEN
        BEGIN
          proc_8D0D;
          IF v_FC8A = 'I' THEN
          BEGIN
            v_FC09 := pi;
          END ELSE
          BEGIN
            v_FC8A := '?';
          END;
          proc_8D0D;
        END ELSE
        BEGIN
          IF v_FC8A = '(' THEN
          BEGIN
            proc_8D0D;
            v_FC09 := proc_93FA;
            IF v_FC8A = ')' THEN
            BEGIN
              proc_8D0D;
            END ELSE
            BEGIN
              v_FC8A := '?';
            END;
          END ELSE
          BEGIN
            IF v_FC8A = 'X' THEN
            BEGIN
              proc_8D0D;
              v_FC09 := v_FC97;
            END ELSE
            BEGIN
              v_FC0F := FALSE;
              FOR v_FC08 := enum_8D7C_0 TO enum_8D7C_7 DO
              BEGIN
                IF NOT(v_FC0F) THEN
                BEGIN
                  v_FC10 := len(c_8D7C[v_FC08]);
                  IF copy(v_FC9F, v_FC8B, v_FC10) = c_8D7C[v_FC08] THEN
                  BEGIN
                    v_FC8B := (v_FC8B + v_FC10) - 1;
                    proc_8D0D;
                    v_FC09 := proc_8DB4;
                    CASE v_FC08 OF
                      enum_8D7C_0:
                      v_FC09 := abs(v_FC09);
                      enum_8D7C_1:
                      BEGIN
                      IF v_FC09 < 0 THEN
                      BEGIN
                        v_FC8A := '?';
                      END ELSE
                      BEGIN
                        v_FC09 := sqrt(v_FC09);
                      END;
                      END;
                      enum_8D7C_2:
                      v_FC09 := sin(v_FC09);
                      enum_8D7C_3:
                      v_FC09 := cos(v_FC09);
                      enum_8D7C_4:
                      BEGIN
                      IF v_FC09 = pi / 2 THEN
                      BEGIN
                        v_FC8A := '?';
                      END ELSE
                      BEGIN
                        v_FC09 := sin(v_FC09) / cos(v_FC09);
                      END;
                      END;
                      enum_8D7C_5:
                      v_FC09 := arctan(v_FC09);
                      enum_8D7C_6:
                      BEGIN
                      IF v_FC09 > 0 THEN
                      BEGIN
                        v_FC09 := ln(v_FC09);
                      END ELSE
                      BEGIN
                        v_FC8A := '?';
                      END;
                      END;
                      enum_8D7C_7:
                      v_FC09 := exp(v_FC09);
                    END;
                    v_FC0F := TRUE;
                  END;
                END;
              END;
              IF NOT(v_FC0F) THEN
              BEGIN
                v_FC8A := '?';
              END;
            END;
          END;
        END;
      END;
      proc_8DB4 := v_FC09;
    END;
    BEGIN {proc_91B9}
      IF v_FC8A = '-' THEN
      BEGIN
        proc_8D0D;
        proc_91B9 := -proc_8DB4;
      END ELSE
      BEGIN
        proc_91B9 := proc_8DB4;
      END;
    END;
    BEGIN {proc_9202}
      v_FC32 := proc_91B9;
      WHILE v_FC8A = '`' DO
      BEGIN
        proc_8D0D;
        v_FC3E := proc_91B9;
        IF v_FC32 < 0 THEN
        BEGIN
          IF v_FC3E / 2 = int(v_FC3E / 2) THEN
          BEGIN
            v_FC38 := 1;
          END ELSE
          BEGIN
            v_FC38 := -1;
          END;
        END;
        IF v_FC32 <> 0 THEN
        BEGIN
          v_FC32 := exp(ln(abs(v_FC32)) * v_FC3E) * v_FC38;
        END;
      END;
      proc_9202 := v_FC32;
    END;
    BEGIN {proc_931A}
      v_FC53 := proc_9202;
      WHILE v_FC8A IN ['*', '/'] DO
      BEGIN
        v_FC52 := v_FC8A;
        proc_8D0D;
        v_FC59 := proc_9202;
        CASE v_FC52 OF
          '*':
          v_FC53 := v_FC53 * v_FC59;
          '/':
          BEGIN
          IF v_FC59 = 0 THEN
          BEGIN
            v_FC8A := '?';
          END ELSE
          BEGIN
            v_FC53 := v_FC53 / v_FC59;
          END;
          END;
        END;
      END;
      proc_931A := v_FC53;
    END;
    BEGIN {proc_93FA}
      v_FC6E := proc_931A;
      WHILE v_FC8A IN ['+', '-'] DO
      BEGIN
        v_FC6D := v_FC8A;
        proc_8D0D;
        CASE v_FC6D OF
          '+':
          v_FC6E := v_FC6E + proc_931A;
          '-':
          v_FC6E := v_FC6E - proc_931A;
        END;
      END;
      proc_93FA := v_FC6E;
    END;
BEGIN
  v_FC8B := 0;
  proc_8D0D;
  v_FC9D := proc_93FA;
  IF v_FC8A = chr(13) THEN
  BEGIN
    v_FC95 := 0;
  END ELSE
  BEGIN
    v_FC95 := v_FC8B;
  END;
END;

BEGIN
  REPEAT
    write('* ');
    read(v_FCAD);
    proc_8C79(v_FCAD);
    IF (v_FCAD <> '') AND (v_FCAD <> 'QUIT') THEN
    BEGIN
      proc_94A5(v_FCAD, v_FCDE, 0, v_FCF6);
      IF v_FCF6 = 0 THEN
      BEGIN
        write(' =', v_FCDE);
      END ELSE
      BEGIN
        writeln;
        write('` ERROR':v_FCF6 + 8);
      END;
    END;
    writeln;
  UNTIL v_FCAD = 'QUIT';
END.
