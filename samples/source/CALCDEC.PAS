PROGRAM calc; {$R-}

TYPE
  str = STRING[48];

VAR
  e: integer;
  x1: real;
  x2: real;
  x3: real;
  r: real;
  s: str;

PROCEDURE upcase(VAR s: str);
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

PROCEDURE evaluate(VAR expr: str; VAR value: real; x: real; VAR errpos: integer);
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
    stdf = (fabs, fsqrt, fsin, fcos, ftan, farctan, fln, fexp);
    stdflist = ARRAY[stdf] OF STRING[6];
  CONST
    stdfun: stdflist = ('ABS', 'SQRT', 'SIN', 'COS', 'TAN', 'ARCTAN', 'LN', 'EXP');
  VAR
    p: integer;
    e: integer;
    sl: integer;
    found: boolean;
    f: real;
    sf: stdf;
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
        END ELSE
        BEGIN
        END;
      END;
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
            FOR sf := fabs TO fexp DO
            BEGIN
              IF NOT(found) THEN
              BEGIN
                sl := len(stdfun[sf]);
                IF copy(expr, pos, sl) = stdfun[sf] THEN
                BEGIN
                  pos := (pos + sl) - 1;
                  nextchar;
                  f := factor;
                  CASE sf OF
                    fabs:
                    f := abs(f);
                    fsqrt:
                    IF f < 0 THEN
                    BEGIN
                      ch := '?';
                    END ELSE
                    BEGIN
                      f := sqrt(f);
                    END;
                    fsin:
                    f := sin(f);
                    fcos:
                    f := cos(f);
                    ftan:
                    IF f = pi / 2 THEN
                    BEGIN
                      ch := '?';
                    END ELSE
                    BEGIN
                      f := sin(f) / cos(f);
                    END;
                    farctan:
                    f := arctan(f);
                    fln:
                    IF f > 0 THEN
                    BEGIN
                      f := ln(f);
                    END ELSE
                    BEGIN
                      ch := '?';
                    END;
                    fexp:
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
          IF q = 0 THEN
          BEGIN
            ch := '?';
          END ELSE
          BEGIN
            s := s / q;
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
