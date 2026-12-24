PROGRAM qsort; {$R-}

TYPE
  t_831C = ARRAY[1..1000] OF integer;

VAR
  a_F528: t_831C;
  v_F526: integer;

PROCEDURE proc_831C(VAR v_F524: t_831C; v_F522: integer; v_F520: integer);

  PROCEDURE proc_81C2(v_F516: integer; v_F514: integer);
  VAR
    v_F50A: integer;
    v_F508: integer;
    v_F506: integer;
    v_F504: integer;
    BEGIN
      v_F50A := v_F516;
      v_F508 := v_F514;
      v_F506 := v_F524[(v_F516 + v_F514) DIV 2];
      REPEAT
        WHILE v_F524[v_F50A] < v_F506 DO
        BEGIN
          v_F50A := v_F50A + 1;
        END;
        WHILE v_F506 < v_F524[v_F508] DO
        BEGIN
          v_F508 := v_F508 - 1;
        END;
        IF v_F50A <= v_F508 THEN
        BEGIN
          v_F504 := v_F524[v_F50A];
          v_F524[v_F50A] := v_F524[v_F508];
          v_F524[v_F508] := v_F504;
          v_F50A := v_F50A + 1;
          v_F508 := v_F508 - 1;
        END;
      UNTIL v_F50A > v_F508;
      IF v_F516 < v_F508 THEN
      BEGIN
        proc_81C2(v_F516, v_F508);
      END;
      IF v_F50A < v_F514 THEN
      BEGIN
        proc_81C2(v_F50A, v_F514);
      END;
    END;
BEGIN
  proc_81C2(v_F522, v_F520);
END;

BEGIN
  write('Now generating 1000 random numbers...');
  FOR v_F526 := 1 TO 1000 DO
  BEGIN
    a_F528[v_F526] := random(30000);
  END;
  writeln;
  write('Now sorting random numbers...');
  proc_831C(v_F528, 1, 1000);
  writeln;
  FOR v_F526 := 1 TO 1000 DO
  BEGIN
    write(a_F528[v_F526]:8);
  END;
END.
