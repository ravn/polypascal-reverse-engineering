PROGRAM hexdump; {$A+,R-,S+}

TYPE
  str_4 = STRING[4];
  str_14 = STRING[14];

VAR
  v_FCF6: integer;
  v_FCF4: integer;
  v_FCF2: integer;
  v_FCEE: ARRAY[1..2] OF integer;
  v_FCEC: integer;
  v_FCEB: char;
  v_FCDC: str_14;
  v_FCCD: str_14;
  a_FC4D: ARRAY[0..7, 0..15] OF byte;
  v_FC1D: FILE;
  v_FB6D: text;

FUNCTION proc_82CC(v_FB66: integer; v_FB64: integer): str_4;
CONST
  c_82BC: ARRAY[0..15] OF char = '0123456789ABCDEF';
VAR
  v_FB5A: integer;
  v_FB55: str_4;
BEGIN
  v_FB55[0] := chr(v_FB64);
  FOR v_FB5A := v_FB64 DOWNTO 1 DO
  BEGIN
    v_FB55[v_FB5A] := c_82BC[v_FB66 AND 15];
    v_FB66 := v_FB66 SHR 4;
  END;
  proc_82CC := v_FB55;
END;

BEGIN
  write('Input file name? ');
  readln(v_FCDC);
  IF v_FCDC = '' THEN halt;
  write('Output file name? ');
  readln(v_FCCD);
  IF v_FCCD = '' THEN halt;
  assign(v_FC1D, v_FCDC);
  {$I-} reset(v_FC1D); {$I+}
  IF iores > 0 THEN
  BEGIN
    writeln(v_FCDC, ' does not exist');
    halt;
  END;
  assign(v_FB6D, v_FCCD);
  rewrite(v_FB6D);
  v_FCF6 := 0;
  REPEAT
    blockread(v_FC1D, a_FC4D, 1, v_FCEC);
    IF v_FCEC <> 0 THEN
    BEGIN
      FOR v_FCF4 := 0 TO 7 DO
      BEGIN
        write(v_FB6D, proc_82CC(v_FCF6, 4), ' ');
        FOR v_FCF2 := 0 TO 15 DO
        BEGIN
          IF v_FCF2 = 8 THEN
          BEGIN
            write(v_FB6D, ' ');
          END;
          write(v_FB6D, proc_82CC(a_FC4D[v_FCF4, v_FCF2], 2):3);
        END;
        write(v_FB6D, '  ');
        FOR v_FCF2 := 0 TO 15 DO
        BEGIN
          v_FCEB := chr(a_FC4D[v_FCF4, v_FCF2]);
          IF (v_FCEB >= ' ') AND (v_FCEB <= '~') THEN
          BEGIN
            write(v_FB6D, v_FCEB);
          END ELSE
          BEGIN
            write(v_FB6D, '.');
          END;
        END;
        writeln(v_FB6D);
        v_FCF6 := v_FCF6 + 16;
      END;
    END;
  UNTIL v_FCEC = 0;
  close(v_FC1D);
  close(v_FB6D);
END.
