PROGRAM d2; {$R-}

PROCEDURE proc_7CCF;
VAR
  v_FCEE: integer;

  PROCEDURE proc_7CB4;
  VAR
    v_FCE4: integer;

    PROCEDURE proc_7C96;
      BEGIN
        v_FCE4 := v_FCEE + 1;
      END;
    BEGIN
      v_FCE4 := 10;
      proc_7C96;
    END;
BEGIN
  v_FCEE := 5;
  proc_7CB4;
END;

BEGIN
  proc_7CCF;
END.
