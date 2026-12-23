PROGRAM primes; {$R-}

VAR
  i: integer;
  j: integer;
  k: integer;
  test: ARRAY[2..15000] OF boolean;

BEGIN
  write(1:8, 2:8);
  FOR i := 2 TO 15000 DO
  BEGIN
    test[i] := TRUE;
  END;
  FOR i := 2 TO 15000 DO
  BEGIN
    IF test[i] THEN
    BEGIN
      j := (i + i) - 1;
      write(j:8);
      IF j < 10000 THEN
      BEGIN
        k := i + j;
        WHILE k <= 15000 DO
        BEGIN
          test[k] := FALSE;
          k := k + j;
        END;
      END;
    END;
  END;
  writeln;
END.
