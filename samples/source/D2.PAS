PROGRAM D2; {$R-}

PROCEDURE p;
  VAR y: integer;
  PROCEDURE q;
    VAR z: integer;
    PROCEDURE r;
      BEGIN
        z := y + 1;
      END;
    BEGIN
      z := 10;
      r;
    END;
  BEGIN
    y := 5;
    q;
  END;

BEGIN
  p;
END.
