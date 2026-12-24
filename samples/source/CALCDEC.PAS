PROGRAM calc; {$R-}

TYPE
  str_48 = STRING[48];

VAR
  e: integer;
  x1: real;
  x2: real;
  x3: real;
  r: real;
  s: str_48;

PROCEDURE upcase(VAR s: str_48);
VAR
  i: integer;
BEGIN
  FOR i := 1 TO len(s) DO
  BEGIN
    IF (s[i] >= 'a') AND (s[i] <= 'z') THEN
    BEGIN
      s[i] := chr(ord(s[i]) - 32);
    END;
  END;
END;

PROCEDURE evaluate(VAR expr: str_48; VAR value: real; x: real; VAR errpos: integer);
VAR
  pos: integer;
  ch: char;

  PROCEDURE nextchar;
    BEGIN
      REPEAT
        pos := pos + 1;
        IF pos <= len(expr) THEN
        BEGIN
          ch := expr[pos];
        END ELSE
        BEGIN
          ch := chr(13);
        END;
      UNTIL ch <> ' ';
    END;

  FUNCTION expression: real;
  VAR
    e: real;
    opr: char;

  FUNCTION simexpr: real;
  VAR
    q: real;
    s: real;
    opr: char;

  FUNCTION term: real;
  VAR
    p: real;
    f: real;
    t: real;

  FUNCTION signedfactor: real;

  FUNCTION factor: real;
  TYPE
    { probably enum: 8 entries, indexed byte-wide by CASE/FOR var sf }
    enum_8D7C = (enum_8D7C_0, enum_8D7C_1, enum_8D7C_2, enum_8D7C_3, enum_8D7C_4, enum_8D7C_5, enum_8D7C_6, enum_8D7C_7);
    t_8D7C = ARRAY[enum_8D7C] OF STRING[6];
  CONST
    c_8D7C: t_8D7C = ('ABS','SQRT','SIN','COS','TAN','ARCTAN','LN','EXP');
  VAR
    p: integer;
    e: integer;
    sl: integer;
    found: boolean;
    f: real;
    sf: enum_8D7C;
    BEGIN {factor}
      IF ch IN ['0'..'9'] THEN
      BEGIN
        p := pos;
        REPEAT
          nextchar;
        UNTIL NOT(ch IN ['0'..'9', '.']);
        IF ch IN ['E', 'e'] THEN
        BEGIN
          nextchar;
          IF ch IN ['+', '-'] THEN
          BEGIN
            nextchar;
          END;
          WHILE ch IN ['0'..'9'] DO
          BEGIN
            nextchar;
          END;
        END;
        val(copy(expr, p, (pos - p)), f, e);
        IF e <> 0 THEN
        BEGIN
          pos := (p + e) - 1;
          ch := '?';
        END;
      END ELSE
      BEGIN
        IF ch = 'P' THEN
        BEGIN
          nextchar;
          IF ch = 'I' THEN
          BEGIN
            f := pi;
          END ELSE
          BEGIN
            ch := '?';
          END;
          nextchar;
        END ELSE
        BEGIN
          IF ch = '(' THEN
          BEGIN
            nextchar;
            f := expression;
            IF ch = ')' THEN
            BEGIN
              nextchar;
            END ELSE
            BEGIN
              ch := '?';
            END;
          END ELSE
          BEGIN
            IF ch = 'X' THEN
            BEGIN
              nextchar;
              f := x;
            END ELSE
            BEGIN
              found := FALSE;
              FOR sf := enum_8D7C_0 TO enum_8D7C_7 DO
              BEGIN
                IF NOT(found) THEN
                BEGIN
                  sl := len(c_8D7C[sf]);
                  IF copy(expr, pos, sl) = c_8D7C[sf] THEN
                  BEGIN
                    pos := (pos + sl) - 1;
                    nextchar;
                    f := factor;
                    CASE sf OF
                      enum_8D7C_0:
                      f := abs(f);
                      enum_8D7C_1:
                      BEGIN
                      IF f < 0 THEN
                      BEGIN
                        ch := '?';
                      END ELSE
                      BEGIN
                        f := sqrt(f);
                      END;
                      END;
                      enum_8D7C_2:
                      f := sin(f);
                      enum_8D7C_3:
                      f := cos(f);
                      enum_8D7C_4:
                      BEGIN
                      IF f = pi / 2 THEN
                      BEGIN
                        ch := '?';
                      END ELSE
                      BEGIN
                        f := sin(f) / cos(f);
                      END;
                      END;
                      enum_8D7C_5:
                      f := arctan(f);
                      enum_8D7C_6:
                      BEGIN
                      IF f > 0 THEN
                      BEGIN
                        f := ln(f);
                      END ELSE
                      BEGIN
                        ch := '?';
                      END;
                      END;
                      enum_8D7C_7:
                      f := exp(f);
                    END;
                    found := TRUE;
                  END;
                END;
              END;
              IF NOT(found) THEN
              BEGIN
                ch := '?';
              END;
            END;
          END;
        END;
      END;
      factor := f;
    END;
    BEGIN {signedfactor}
      IF ch = '-' THEN
      BEGIN
        nextchar;
        signedfactor := -factor;
      END ELSE
      BEGIN
        signedfactor := factor;
      END;
    END;
    BEGIN {term}
      t := signedfactor;
      WHILE ch = '`' DO
      BEGIN
        nextchar;
        p := signedfactor;
        IF t < 0 THEN
        BEGIN
          IF p / 2 = int(p / 2) THEN
          BEGIN
            f := 1;
          END ELSE
          BEGIN
            f := -1;
          END;
        END;
        IF t <> 0 THEN
        BEGIN
          t := exp(ln(abs(t)) * p) * f;
        END;
      END;
      term := t;
    END;
    BEGIN {simexpr}
      s := term;
      WHILE ch IN ['*', '/'] DO
      BEGIN
        opr := ch;
        nextchar;
        q := term;
        CASE opr OF
          '*':
          s := s * q;
          '/':
          BEGIN
          IF q = 0 THEN
          BEGIN
            ch := '?';
          END ELSE
          BEGIN
            s := s / q;
          END;
          END;
        END;
      END;
      simexpr := s;
    END;
    BEGIN {expression}
      e := simexpr;
      WHILE ch IN ['+', '-'] DO
      BEGIN
        opr := ch;
        nextchar;
        CASE opr OF
          '+':
          e := e + simexpr;
          '-':
          e := e - simexpr;
        END;
      END;
      expression := e;
    END;
BEGIN
  pos := 0;
  nextchar;
  value := expression;
  IF ch = chr(13) THEN
  BEGIN
    errpos := 0;
  END ELSE
  BEGIN
    errpos := pos;
  END;
END;

BEGIN
  REPEAT
    write('* ');
    read(s);
    upcase(s);
    IF (s <> '') AND (s <> 'QUIT') THEN
    BEGIN
      evaluate(s, r, 0, e);
      IF e = 0 THEN
      BEGIN
        write(' =', r);
      END ELSE
      BEGIN
        writeln;
        write('` ERROR':e + 8);
      END;
    END;
    writeln;
  UNTIL s = 'QUIT';
END.
