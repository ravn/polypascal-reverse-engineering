PROGRAM primes; {$R-}

VAR
  a_C25B: ARRAY[2..15000] OF boolean;
  v_FCF2: integer;
  v_FCF4: integer;
  v_FCF6: integer;

BEGIN
  write(1:8, 2:8);
  FOR v_FCF6 := 2 TO 15000 DO
  BEGIN
    a_C25B[v_FCF6] := TRUE;
  END;
  FOR v_FCF6 := 2 TO 15000 DO
  BEGIN
    IF a_C25B[v_FCF6] THEN
    BEGIN
      v_FCF4 := ((v_FCF6 + v_FCF6) - 1);
      write(v_FCF4:8);
      IF v_FCF4 < 10000 THEN
      BEGIN
        v_FCF2 := (v_FCF6 + v_FCF4);
        WHILE v_FCF2 <= 15000 DO
        BEGIN
          a_C25B[v_FCF2] := FALSE;
          v_FCF2 := (v_FCF2 + v_FCF4);
        END;
      END;
    END;
  END;
  writeln;
END.
