program nk2;
{$A+,C-,R-,V-}
CONST
  maxrsize = 342;
  maxksize = 25;
  nodesize = 16;
  nodehalf = 8;
  nbufsize = 5;
  maxdepth = 5;
{$I DATMAN}

PROCEDURE nextkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  r: integer;
  n: p_nodrcp;
BEGIN
  WITH idxf DO
  BEGIN
    IF pp=0 THEN r:=rr ELSE
    WITH path[pp] DO
    BEGIN
      p_getn(idxf,nr,n); r:=n^.e[ep].nr;
    END;
    WHILE r<>0 DO
    BEGIN
      pp:=pp+1;
      WITH path[pp] DO
      BEGIN
        nr:=r; ep:=0;
      END;
      p_getn(idxf,r,n); r:=n^.nr0;
    END;
    IF pp<>0 THEN
    BEGIN
      WHILE (pp>1) AND (path[pp].ep=n^.ne) DO
      BEGIN
        pp:=pp-1; p_getn(idxf,path[pp].nr,n);
      END;
      IF path[pp].ep<n^.ne THEN WITH path[pp] DO
      BEGIN
        ep:=ep+1;
        WITH n^.e[ep] DO
        BEGIN
          pkey:=key; pdr:=dr;
        END;
      END ELSE pp:=0;
    END;
    ok:=pp<>0;
  END;
END;

PROCEDURE prevkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  r: integer;
  n: p_nodrcp;
BEGIN
  WITH idxf DO
  BEGIN
    IF pp=0 THEN r:=rr ELSE
    WITH path[pp] DO
    BEGIN
      p_getn(idxf,nr,n); ep:=ep-1;
      IF ep=0 THEN r:=n^.nr0 ELSE r:=n^.e[ep].nr;
    END;
    WHILE r<>0 DO
    BEGIN
      p_getn(idxf,r,n); pp:=pp+1;
      WITH path[pp] DO
      BEGIN
        nr:=r; ep:=n^.ne;
      END;
      WITH n^ DO r:=e[ne].nr;
    END;
    IF pp<>0 THEN
    BEGIN
      WHILE (pp>1) AND (path[pp].ep=0) DO
      BEGIN
        pp:=pp-1; p_getn(idxf,path[pp].nr,n);
      END;
      IF path[pp].ep>0 THEN WITH n^.e[path[pp].ep] DO
      BEGIN
        pkey:=key; pdr:=dr;
      END ELSE pp:=0;
    END;
    ok:=pp<>0;
  END;
END;

begin
  writeln('ok');
end.
