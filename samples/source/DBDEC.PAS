{ DBS.PAS - single-file DATABASE (owner request 2026-12-24)          }
{ Builds DATABASE.COM from ONE editor-loadable file: DATABASE text    }
{ (via DBL10) with DATMAN inlined (Ctrl-Z padding stripped) and all   }
{ whole-line comments/blank lines removed so the source fits the      }
{ ~30 K editor limit. directives kept. Compiles with P to}
{ DBS.COM byte-identical to the DBL10 + DATMAN include reference build  }
{ (24,576 B). org/ files untouched.                                   }
PROGRAM dbsw; {$A+,C-,R-,V-}
LABEL stop;
CONST
  crsize = 342;         { Customer record size }
  maxrsize = crsize;    { Max record size }
  maxksize = 25;        { Max key size }
  nodesize = 16;        { Node size }
  nodehalf = 8;         { Half node size }
  nbufsize = 5;         { Node buffer size }
  maxdepth = 5;         { Max index depth }
{$A+,I-,R-}
TYPE
  p_str14 = STRING[14];
  datafile = RECORD
               CASE integer OF
                 0: (f: FILE OF byte;
                     ffre,nfre,int1,int2: integer);
                 1: (fil1,fil2,nrec,recl,crec,fil3: integer;
                     cdrv: byte;
                     cnam: array[1..8] of char;
                     ctyp: array[1..3] of char);
             END;
  p_keystr = STRING[maxksize];
  p_idxrec = RECORD
               dr,nr: integer;
               key: p_keystr;
             END;
  p_nodrec = RECORD
               ne: 0..nodesize;
               nr0: integer;
               e: ARRAY[1..nodesize] OF p_idxrec;
             END;
  p_nodrcp = ^p_nodrec;
  p_pthrec = RECORD
                nr,ep: integer;
              END;
  p_pthlst = ARRAY[1..maxdepth] OF p_pthrec;
  indexfile = RECORD
                d: datafile;
                dupkey: boolean;
                klen,rr,pp: integer;
                path: p_pthlst;
              END;
  p_indxfp = ^indexfile;
  p_nbfrec = RECORD
                n: p_nodrec;
                ifp: p_indxfp;
                nr: integer;
                upd: boolean;
              END;
  p_nbfrcp = ^p_nbfrec;
  p_nodbuf = ARRAY[1..nbufsize] OF p_nbfrec;
  p_nodmap = ARRAY[1..nbufsize] OF integer;
  p_recbuf = RECORD
                  CASE integer OF
                    0: (n: p_nbfrec);
                    1: (r: ARRAY[1..maxrsize] OF byte);
                END;
VAR
  v_FCF6: integer;
  v_FCF5: boolean;
  v_FB0D: p_recbuf;
  a_F185: p_nodbuf;
  a_F17B: p_nodmap;
PROCEDURE proc_7BCF(VAR datf: datafile; r: integer);
VAR
  p: integer;
BEGIN
  IF v_FCF6<>0 THEN WITH datf DO
  BEGIN
    writeln;
    writeln('PolyFile I/O Error ',v_FCF6);
    writeln('File ',chr(cdrv+64),':',cnam,'.',ctyp,' Record ',r);
    writeln('Program terminated');
    halt;
  END;
END;
PROCEDURE proc_7CA6(VAR datf: datafile; r: integer; VAR buffer);
VAR
  b: byte AT buffer;
BEGIN
  seek(datf.f,r); read(datf.f,b);
  v_FCF6:=iores; proc_7BCF(datf,r);
END;
PROCEDURE proc_7CDE(VAR datf: datafile; r: integer; VAR buffer);
VAR
  b: byte AT buffer;
BEGIN
  seek(datf.f,r); write(datf.f,b);
  v_FCF6:=iores; proc_7BCF(datf,r);
END;
PROCEDURE proc_7C6D(VAR datf: datafile; fnam: p_str14; reclen: integer);
BEGIN
  assign(datf.f,fnam); rewrite(datf.f); v_FCF6:=iores;
  IF v_FCF6=3 THEN v_FCF5:=false ELSE
  BEGIN
    proc_7BCF(datf,0); datf.recl:=reclen; datf.ffre:=-1;
    datf.nfre:=0; datf.int1:=0; datf.int2:=0;
    move(datf.ffre,v_FB0D,8); proc_7CDE(datf,0,v_FB0D);
    v_FCF5:=true;
  END;
END;
PROCEDURE proc_7DE4(VAR datf: datafile; fnam: p_str14; reclen: integer);
BEGIN
  assign(datf.f,fnam); reset(datf.f); v_FCF6:=iores;
  IF v_FCF6=2 THEN v_FCF5:=false ELSE
  BEGIN
    IF v_FCF6=1 THEN v_FCF6:=0;
    proc_7BCF(datf,0); datf.recl:=reclen;
    proc_7CA6(datf,0,v_FB0D); move(v_FB0D,datf.ffre,8);
    v_FCF5:=true;
  END;
END;
PROCEDURE proc_7EC9(VAR datf: datafile);
BEGIN
  move(datf.ffre,v_FB0D,8); proc_7CDE(datf,0,v_FB0D);
  close(datf.f); v_FCF6:=iores; proc_7BCF(datf,0);
END;
PROCEDURE proc_7F72(VAR datf: datafile; VAR r: integer; VAR buffer);
BEGIN
  IF datf.ffre=-1 THEN r:=datf.nrec ELSE
  BEGIN
    r:=datf.ffre; proc_7CA6(datf,r,v_FB0D);
    move(v_FB0D,datf.ffre,2); datf.nfre:=datf.nfre-1;
  END;
  proc_7CDE(datf,r,buffer);
END;
PROCEDURE proc_7FCE(VAR datf: datafile; r: integer);
BEGIN
  move(datf.ffre,v_FB0D,2); proc_7CDE(datf,r,v_FB0D);
  datf.ffre:=r; datf.nfre:=datf.nfre+1;
END;
FUNCTION proc_7FE8(VAR datf: datafile): integer;
BEGIN
  proc_7FE8:=datf.nrec;
END;
FUNCTION proc_801C(VAR datf: datafile): integer;
BEGIN
  proc_801C:=datf.nrec-datf.nfre-1;
END;
PROCEDURE proc_7F53;
VAR
  i: integer;
BEGIN
  FOR i:=1 TO nbufsize DO
  BEGIN
    a_F185[i].ifp:=NIL; a_F185[i].upd:=false; a_F17B[i]:=i;
  END;
END;
PROCEDURE proc_8086(VAR n: p_nodrec; klen: integer);
VAR
  i: integer;
  p: ARRAY[0..maxint] OF byte AT n;
BEGIN
  IF klen<>maxksize THEN
  FOR i:=1 TO nodesize DO move(n.e[i],p[(i-1)*(klen+5)+3],klen+5);
END;
PROCEDURE proc_8108(VAR n: p_nodrec; klen: integer);
VAR
  i: integer;
  p: ARRAY[0..maxint] OF byte AT n;
BEGIN
  IF klen<>maxksize THEN
  FOR i:=nodesize DOWNTO 1 DO move(p[(i-1)*(klen+5)+3],n.e[i],klen+5);
END;
PROCEDURE proc_818A(VAR idxf: indexfile; fnam: p_str14; keylen,s: integer);
VAR
  k: integer;
BEGIN
  k:=(keylen+5)*nodesize+3;
  proc_7C6D(idxf.d,fnam,k);
  idxf.dupkey:=s<>0; idxf.klen:=keylen;
  idxf.rr:=0; idxf.pp:=0;
END;
PROCEDURE proc_8214(VAR idxf: indexfile; fnam: p_str14; keylen,s: integer);
VAR
  k: integer;
BEGIN
  k:=(keylen+5)*nodesize+3;
  proc_7DE4(idxf.d,fnam,k);
  idxf.dupkey:=s<>0; idxf.klen:=keylen;
  idxf.rr:=idxf.d.int1; idxf.pp:=0;
END;
PROCEDURE proc_82A6(VAR idxf: indexfile);
VAR
  i: integer;
BEGIN
  FOR i:=1 TO nbufsize DO WITH a_F185[i] DO
  IF ifp=ptr(addr(idxf)) THEN
  BEGIN
    ifp:=NIL;
    IF upd THEN
    BEGIN
      proc_8086(n,idxf.klen); proc_7CDE(idxf.d,nr,n); upd:=false;
    END;
  END;
  idxf.d.int1:=idxf.rr; proc_7EC9(idxf.d);
END;
PROCEDURE proc_836D(i: integer);
VAR
  j,k: integer;
BEGIN
  j:=1; WHILE (a_F17B[j]<>i) AND (j<nbufsize) DO j:=j+1;
  FOR k:=j TO nbufsize-1 DO a_F17B[k]:=a_F17B[k+1];
  a_F17B[nbufsize]:=i;
END;
PROCEDURE proc_8417(VAR idxf: indexfile; r: integer; VAR np: p_nodrcp);
VAR
  i,j,k: integer;
  found: boolean;
BEGIN
  found:=false;
  FOR j:=1 TO nbufsize DO IF NOT found THEN WITH a_F185[j] DO
  IF (ifp=ptr(addr(idxf))) AND (nr=r) THEN
  BEGIN
    i:=j; found:=true;
  END;
  IF NOT found THEN
  BEGIN
    i:=a_F17B[1];
    WITH a_F185[i] DO
    BEGIN
      IF upd THEN
      BEGIN
        proc_8086(n,ifp^.klen); proc_7CDE(ifp^.d,nr,n);
      END;
      proc_7CA6(idxf.d,r,n); proc_8108(n,idxf.klen);
      ifp:=ptr(addr(idxf)); nr:=r; upd:=false;
    END;
  END;
  proc_836D(i); np:=ptr(addr(a_F185[i]));
END;
PROCEDURE proc_8594(VAR idxf: indexfile; VAR r: integer; VAR np: p_nodrcp);
VAR
  i: integer;
BEGIN
  i:=a_F17B[1];
  WITH a_F185[i] DO
  BEGIN
    IF upd THEN
    BEGIN
      proc_8086(n,ifp^.klen); proc_7CDE(ifp^.d,nr,n);
    END;
    proc_7F72(idxf.d,r,n);
    ifp:=ptr(addr(idxf)); nr:=r; upd:=false;
  END;
  proc_836D(i); np:=ptr(addr(a_F185[i]));
END;
PROCEDURE proc_8672(np: p_nodrcp);
VAR
  p: p_nbfrcp AT np;
BEGIN
  p^.upd:=true;
END;
PROCEDURE proc_8689(VAR np: p_nodrcp);
VAR
  p: p_nbfrcp AT np;
BEGIN
  WITH p^ DO
  BEGIN
    proc_7FCE(ifp^.d,nr); ifp:=NIL; upd:=false;
  END;
END;
PROCEDURE proc_86D5(VAR k; klen: integer);
VAR
  key: p_keystr AT k;
BEGIN
  IF ord(key[0])>klen THEN key[0]:=chr(klen);
END;
FUNCTION proc_870B(VAR k1,k2; dr1,dr2: integer; dup: boolean): integer;
VAR
  key1: p_keystr AT k1;
  key2: p_keystr AT k2;
BEGIN
  IF key1=key2 THEN
  IF dup THEN proc_870B:=dr1-dr2 ELSE proc_870B:=0 ELSE
  IF key1>key2 THEN proc_870B:=1 ELSE proc_870B:=-1;
END;
PROCEDURE proc_8784(VAR idxf: indexfile);
BEGIN
  idxf.pp:=0;
END;
{$A+,I-,R-}
PROCEDURE proc_879D(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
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
      proc_8417(idxf,nr,n); r:=n^.e[ep].nr;
    END;
    WHILE r<>0 DO
    BEGIN
      pp:=pp+1;
      WITH path[pp] DO
      BEGIN
        nr:=r; ep:=0;
      END;
      proc_8417(idxf,r,n); r:=n^.nr0;
    END;
    IF pp<>0 THEN
    BEGIN
      WHILE (pp>1) AND (path[pp].ep=n^.ne) DO
      BEGIN
        pp:=pp-1; proc_8417(idxf,path[pp].nr,n);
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
    v_FCF5:=pp<>0;
  END;
END;
PROCEDURE proc_8A4B(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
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
      proc_8417(idxf,nr,n); ep:=ep-1;
      IF ep=0 THEN r:=n^.nr0 ELSE r:=n^.e[ep].nr;
    END;
    WHILE r<>0 DO
    BEGIN
      proc_8417(idxf,r,n); pp:=pp+1;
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
        pp:=pp-1; proc_8417(idxf,path[pp].nr,n);
      END;
      IF path[pp].ep>0 THEN WITH n^.e[path[pp].ep] DO
      BEGIN
        pkey:=key; pdr:=dr;
      END ELSE pp:=0;
    END;
    v_FCF5:=pp<>0;
  END;
END;
PROCEDURE proc_8D36(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  npr,c,k,l,r: integer;
  rkey: p_keystr;
  n: p_nodrcp;
BEGIN
  WITH idxf DO
  BEGIN
    proc_86D5(pkey,klen); v_FCF5:=false; pp:=0; npr:=rr;
    WHILE (npr<>0) AND NOT v_FCF5 DO
    BEGIN
      pp:=pp+1; path[pp].nr:=npr; proc_8417(idxf,npr,n);
      WITH n^ DO
      BEGIN
        l:=1; r:=ne;
        REPEAT
          k:=(l+r) DIV 2;
          c:=proc_870B(pkey,e[k].key,0,e[k].dr,dupkey);
          IF c<=0 THEN r:=k-1; IF c>=0 THEN l:=k+1;
        UNTIL r<l;
        IF l-r>1 THEN
        BEGIN
          pdr:=e[k].dr; r:=k; v_FCF5:=true;
        END;
        IF r=0 THEN npr:=nr0 ELSE npr:=e[r].nr;
      END;
      path[pp].ep:=r;
    END;
    IF NOT v_FCF5 AND (pp>0) THEN
    BEGIN
      WHILE (pp>1) AND (path[pp].ep=0) DO pp:=pp-1;
      IF path[pp].ep=0 THEN pp:=0;
    END;
  END;
END;
PROCEDURE proc_9039(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  tkey: p_keystr;
BEGIN
  proc_8D36(idxf,pdr,pkey);
  IF NOT v_FCF5 AND idxf.dupkey THEN
  BEGIN
    tkey:=pkey; proc_879D(idxf,pdr,pkey);
    v_FCF5:=v_FCF5 AND (pkey=tkey);
  END;
END;
PROCEDURE proc_90B0(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
BEGIN
  proc_8D36(idxf,pdr,pkey);
  IF NOT v_FCF5 THEN proc_879D(idxf,pdr,pkey);
END;
{$A+,I-,R-}
PROCEDURE proc_90F3(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  npr,mpr,c,i,k,l: integer;
  passup: boolean;
  n,m: p_nodrcp;
  pe,te: p_idxrec;
{$A-}
PROCEDURE search(npr: integer);
VAR
  r: integer;
{$A+}
PROCEDURE insert;
BEGIN
  proc_8417(idxf,npr,n);
  WITH n^ DO
  BEGIN
    IF ne<nodesize THEN
    BEGIN
      ne:=ne+1; FOR i:=ne DOWNTO r+2 DO e[i]:=e[i-1];
      e[r+1]:=pe; passup:=false;
    END ELSE
    BEGIN
      proc_8594(idxf,mpr,m);
      IF r<=nodehalf THEN
      BEGIN
        IF r=nodehalf THEN te:=pe ELSE
        BEGIN
          te:=e[nodehalf];
          FOR i:=nodehalf DOWNTO r+2 DO e[i]:=e[i-1];
          e[r+1]:=pe;
        END;
        FOR i:=1 TO nodehalf DO m^.e[i]:=e[i+nodehalf];
      END ELSE
      BEGIN
        r:=r-nodehalf; te:=e[nodehalf+1];
        FOR i:=1 TO r-1 DO m^.e[i]:=e[i+nodehalf+1];
        m^.e[r]:=pe;
        FOR i:=r+1 TO nodehalf DO m^.e[i]:=e[i+nodehalf];
      END;
      ne:=nodehalf;
      m^.ne:=nodehalf; m^.nr0:=te.nr; te.nr:=mpr;
      pe:=te; proc_8672(m);
    END;
  END;
  proc_8672(n);
END;
BEGIN
  IF npr=0 THEN
  BEGIN
    passup:=true;
    WITH pe DO
    BEGIN
      key:=pkey; dr:=pdr; nr:=0;
    END;
  END ELSE
  BEGIN
    proc_8417(idxf,npr,n);
    WITH n^ DO
    BEGIN
      l:=1; r:=ne;
      REPEAT
        k:=(l+r) DIV 2;
        c:=proc_870B(pkey,e[k].key,pdr,e[k].dr,idxf.dupkey);
        IF c<=0 THEN r:=k-1; IF c>=0 THEN l:=k+1;
      UNTIL r<l;
      IF l-r>1 THEN
      BEGIN
        v_FCF5:=false; passup:=false;
      END ELSE
      BEGIN
	IF r=0 THEN search(nr0) ELSE search(e[r].nr);
	IF passup THEN insert;
      END;
    END;
  END;
END;
BEGIN
  WITH idxf DO
  BEGIN
    proc_86D5(pkey,klen); v_FCF5:=true; search(rr);
    IF passup THEN
    BEGIN
      npr:=rr; proc_8594(idxf,rr,n);
      WITH n^ DO
      BEGIN
        ne:=1; nr0:=npr; e[1]:=pe;
      END;
      proc_8672(n);
    END;
    pp:=0;
  END;
END;
{$A+,I-,R-}
PROCEDURE proc_96A7(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  usize: boolean;
  n: p_nodrcp;
{$A-}
PROCEDURE delb(npr: integer);
VAR
  c,i,k,l,r,xpr: integer;
  n: p_nodrcp;
{$A+}
PROCEDURE uflow(npr,mpr,r: integer);
VAR
  i,k,le,lpr: integer;
  n,m,l: p_nodrcp;
BEGIN
  proc_8417(idxf,npr,n); proc_8417(idxf,mpr,m);
  IF r<n^.ne THEN
  BEGIN
    r:=r+1; lpr:=n^.e[r].nr; proc_8417(idxf,lpr,l);
    k:=(l^.ne-nodehalf+1) DIV 2;
    m^.e[nodehalf]:=n^.e[r]; m^.e[nodehalf].nr:=l^.nr0;
    IF k>0 THEN
    BEGIN
      FOR i:=1 TO k-1 DO m^.e[i+nodehalf]:=l^.e[i];
      n^.e[r]:=l^.e[k]; n^.e[r].nr:=lpr;
      l^.nr0:=l^.e[k].nr; l^.ne:=l^.ne-k;
      FOR i:=1 TO l^.ne DO l^.e[i]:=l^.e[i+k];
      m^.ne:=nodehalf-1+k; usize:=false; proc_8672(l);
    END ELSE
    BEGIN
      FOR i:=1 TO nodehalf DO m^.e[i+nodehalf]:=l^.e[i];
      FOR i:=r TO n^.ne-1 DO n^.e[i]:=n^.e[i+1];
      m^.ne:=nodesize; n^.ne:=n^.ne-1; proc_8689(l);
      usize:=n^.ne<nodehalf;
    END;
    proc_8672(m);
  END ELSE
  BEGIN
    IF r=1 THEN lpr:=n^.nr0 ELSE lpr:=n^.e[r-1].nr; proc_8417(idxf,lpr,l);
    le:=l^.ne+1; k:=(le-nodehalf) DIV 2;
    IF k>0 THEN
    BEGIN
      FOR i:=nodehalf-1 DOWNTO 1 DO m^.e[i+k]:=m^.e[i];
      m^.e[k]:=n^.e[r]; m^.e[k].nr:=m^.nr0; le:=le-k;
      FOR i:=k-1 DOWNTO 1 DO m^.e[i]:=l^.e[i+le];
      m^.nr0:=l^.e[le].nr; n^.e[r]:=l^.e[le]; n^.e[r].nr:=mpr;
      l^.ne:=le-1; m^.ne:=nodehalf-1+k; usize:=false; proc_8672(m);
    END ELSE
    BEGIN
      l^.e[le]:=n^.e[r]; l^.e[le].nr:=m^.nr0;
      FOR i:=1 TO nodehalf-1 DO l^.e[i+le]:=m^.e[i];
      l^.ne:=nodesize; n^.ne:=n^.ne-1; proc_8689(m);
      usize:=n^.ne<nodehalf;
    END;
    proc_8672(l);
  END;
  proc_8672(n);
END;
{$A-}
PROCEDURE proc_9D52(mpr: integer);
VAR
  c,xpr: integer;
  m: p_nodrcp;
BEGIN
  proc_8417(idxf,mpr,m);
  WITH m^ DO
  BEGIN
    xpr:=e[ne].nr;
    IF xpr<>0 THEN
    BEGIN
      c:=ne; proc_9D52(xpr); IF usize THEN uflow(mpr,xpr,c);
    END ELSE
    BEGIN
      proc_8417(idxf,npr,n);
      e[ne].nr:=n^.e[k].nr; n^.e[k]:=e[ne];
      ne:=ne-1; usize:=ne<nodehalf;
      proc_8672(n); proc_8672(m);
    END;
  END;
END;
BEGIN
  IF npr=0 THEN
  BEGIN
    v_FCF5:=false; usize:=false;
  END ELSE
  BEGIN
    proc_8417(idxf,npr,n);
    WITH n^ DO
    BEGIN
      l:=1; r:=ne;
      REPEAT
        k:=(l+r) DIV 2;
        c:=proc_870B(pkey,e[k].key,pdr,e[k].dr,idxf.dupkey);
        IF c<=0 THEN r:=k-1; IF c>=0 THEN l:=k+1;
      UNTIL l>r;
      IF r=0 THEN xpr:=nr0 ELSE xpr:=e[r].nr;
      IF l-r>1 THEN
      BEGIN
	pdr:=e[k].dr;
	IF xpr=0 THEN
	BEGIN
	  ne:=ne-1; usize:=ne<nodehalf;
	  FOR i:=k TO ne DO e[i]:=e[i+1];
	  proc_8672(n);
	END ELSE
	BEGIN
	  proc_9D52(xpr); IF usize THEN uflow(npr,xpr,r);
	END;
      END ELSE
      BEGIN
        delb(xpr); IF usize THEN uflow(npr,xpr,r);
      END;
    END;
  END;
END;
BEGIN
  WITH idxf DO
  BEGIN
    proc_86D5(pkey,klen); v_FCF5:=true; delb(rr);
    IF usize THEN
    BEGIN
      proc_8417(idxf,rr,n);
      IF n^.ne=0 THEN
      BEGIN
        rr:=n^.nr0; proc_8689(n);
      END;
    END;
    pp:=0;
  END;
END;
TYPE
  str5 = STRING[5];
  str10 = STRING[10];
  str15 = STRING[15];
  str25 = STRING[25];
  str80 = STRING[80];
  anystr = STRING[255];
  charset = SET OF char;
  custrec = RECORD
              status: integer;       { Status }
              ccode: STRING[15];     { Customer code }
              cdate: STRING[8];      { Entry date }
              fname: STRING[15];     { First name }
              lname: STRING[30];     { Last name }
              cmpny: STRING[40];     { Company }
              addr1: STRING[40];     { Address 1 }
              addr2: STRING[40];     { Address 2 }
              phone: STRING[15];     { Phone number }
              pextn: STRING[5];      { Extension }
              rmrk1: STRING[40];     { Remarks 1 }
              rmrk2: STRING[40];     { Remarks 2 }
              rmrk3: STRING[40];     { Ramarks 3 }
            END;
VAR
  datf: datafile;
  idxc,idxn: indexfile;
  ch: char;
FUNCTION cap(ch: char): char;
BEGIN
  IF (ch>='a') AND (ch<='z') THEN
  cap:=chr(ord(ch)-32) ELSE cap:=ch;
END;
FUNCTION caps(s: str80): str80;
VAR
  p: integer;
BEGIN
  FOR p:=1 TO len(s) DO s[p]:=cap(s[p]);
  caps:=s;
END;
FUNCTION proc_A191(c: char; n: integer): str80;
VAR
  s: STRING[80];
BEGIN
  IF n<0 THEN n:=0; s[0]:=chr(n); fill(s[1],n,c);
  proc_A191:=s;
END;
PROCEDURE proc_A1F4;
BEGIN
  write(^G);
END;
PROCEDURE proc_A26A(VAR s: anystr; l,x,y: integer;
  term: charset; VAR tc: char);
CONST
  fc = '_';
VAR
  p: integer;
  ch: char;
BEGIN
  gotoxy(x,y); write(s,proc_A191(fc,l-len(s))); p:=0;
  REPEAT
    gotoxy(x+p,y); read(kbd,ch);
    CASE ch OF
      @32..@126:
      IF p<l THEN
      BEGIN
        IF len(s)=l THEN delete(s,l,1);
        p:=p+1; insert(ch,s,p);
        write(copy(s,p,l));
      END ELSE proc_A1F4;
      ^S: IF p>0 THEN p:=p-1 ELSE proc_A1F4;
      ^D: IF p<len(s) THEN p:=p+1 ELSE proc_A1F4;
      ^A: p:=0;
      ^F: p:=len(s);
      ^G:
      IF p<len(s) THEN
      BEGIN
        delete(s,p+1,1); write(copy(s,p+1,l),fc);
      END;
      ^H,@127:
      IF p>0 THEN
      BEGIN
        delete(s,p,1); write(^H,copy(s,p,l),fc); p:=p-1;
      END ELSE proc_A1F4;
      ^Y:
      BEGIN
        write(proc_A191(fc,len(s)-p)); delete(s,p+1,l);
      END;
    OTHERWISE
      IF NOT(ch IN term) THEN proc_A1F4;
    END;
  UNTIL ch IN term;
  p:=len(s); gotoxy(x+p,y); write('':l-p);
  tc:=ch;
END;
PROCEDURE select(pr: str80; term: charset; VAR tc: char);
VAR
  ch: char;
BEGIN
  gotoxy(0,22); write(pr,'? ',clreol);
  REPEAT
    read(kbd,ch); tc:=cap(ch);
    IF NOT(tc IN term) THEN proc_A1F4;
  UNTIL tc IN term;
  write(ch);
END;
PROCEDURE proc_A2DD;
VAR
  i: integer;
BEGIN
  FOR i:=3 TO 20 DO
  BEGIN
    gotoxy(0,i); write(clreol);
  END;
END;
PROCEDURE proc_A6D7;
BEGIN
  gotoxy(6,4); write('Code:');
  gotoxy(28,4); write('Date:');
  gotoxy(0,6); write('First Name:');
  gotoxy(28,6); write('Last Name:');
  gotoxy(3,8); write('Company:');
  gotoxy(1,9); write('Address 1:');
  gotoxy(1,10); write('Address 2:');
  gotoxy(5,12); write('Phone:');
  gotoxy(28,12); write('Extension:');
  gotoxy(1,14); write('Remarks 1:');
  gotoxy(1,15); write('Remarks 2:');
  gotoxy(1,16); write('Remarks 3:');
END;
PROCEDURE proc_A71F;
BEGIN
  gotoxy(12,4); write('':15); gotoxy(34,4); write(clreol);
  gotoxy(12,6); write('':15); gotoxy(39,6); write(clreol);
  gotoxy(12,8); write(clreol); gotoxy(12,9); write(clreol);
  gotoxy(12,10); write(clreol); gotoxy(12,12); write('':15);
  gotoxy(39,12); write(clreol); gotoxy(12,14); write(clreol);
  gotoxy(12,15); write(clreol); gotoxy(12,16); write(clreol);
END;
PROCEDURE proc_A866(VAR cust: custrec);
CONST
  term: charset = [^E,^I,^M,^X,^Z];
VAR
  l: integer;
  tc: char;
BEGIN
  l:=1;
  WITH cust DO
  REPEAT
    CASE l OF
      1: proc_A26A(ccode,15,12,4,term,tc);
      2: proc_A26A(cdate,8,34,4,term,tc);
      3: proc_A26A(fname,15,12,6,term,tc);
      4: proc_A26A(lname,30,39,6,term,tc);
      5: proc_A26A(cmpny,40,12,8,term,tc);
      6: proc_A26A(addr1,30,12,9,term,tc);
      7: proc_A26A(addr2,30,12,10,term,tc);
      8: proc_A26A(phone,15,12,12,term,tc);
      9: proc_A26A(pextn,5,39,12,term,tc);
      10: proc_A26A(rmrk1,40,12,14,term,tc);
      11: proc_A26A(rmrk2,40,12,15,term,tc);
      12: proc_A26A(rmrk3,40,12,16,term,tc);
    END;
    IF (tc=^I) OR (tc=^M) OR (tc=^X) THEN
    IF l=12 THEN l:=1 ELSE l:=l+1 ELSE
    IF tc=^E THEN
    IF l=1 THEN l:=12 ELSE l:=l-1;
  UNTIL (tc=^M) AND (l=1) OR (tc=^Z);
END;
PROCEDURE proc_A9C1(VAR cust: custrec);
BEGIN
  WITH cust DO
  BEGIN
    gotoxy(12,4); write(ccode,'':15-len(ccode));
    gotoxy(34,4); write(cdate,clreol);
    gotoxy(12,6); write(fname,'':15-len(fname));
    gotoxy(39,6); write(lname,clreol);
    gotoxy(12,8); write(cmpny,clreol);
    gotoxy(12,9); write(addr1,clreol);
    gotoxy(12,10); write(addr2,clreol);
    gotoxy(12,12); write(phone,'':15-len(phone));
    gotoxy(39,12); write(pextn,clreol);
    gotoxy(12,14); write(rmrk1,clreol);
    gotoxy(12,15); write(rmrk2,clreol);
    gotoxy(12,16); write(rmrk3,clreol);
  END;
END;
FUNCTION proc_ACFE(ln: str15; fn: str10): str25;
CONST
  blanks = '               ';
BEGIN
  proc_ACFE:=caps(ln)+copy(blanks,1,15-len(ln))+caps(fn);
END;
PROCEDURE update;
VAR
  ch: char;
PROCEDURE add;
VAR
  d: integer;
  cc: STRING[15];
  kn: STRING[25];
  cust: custrec;
BEGIN
  WITH cust DO
  BEGIN
    fill(cust,size(cust),0);
    REPEAT
      proc_A866(cust); cc:=ccode; proc_9039(idxc,d,cc);
      IF v_FCF5 THEN
      BEGIN
        gotoxy(5,18);
        write('ERROR: DUPLICATE CUSTOMER CODE'); proc_A1F4;
      END;
    UNTIL NOT v_FCF5;
    proc_7F72(datf,d,cust); proc_90F3(idxc,d,ccode);
    kn:=proc_ACFE(lname,fname); proc_90F3(idxn,d,kn);
    gotoxy(5,18); write(clreol);
  END;
END;
PROCEDURE proc_AF3D;
VAR
  d,l,i: integer;
  ch,tc: char;
  cc,pc,fn: STRING[15];
  kn,pn: STRING[25];
  ln: STRING[30];
  cust: custrec;
BEGIN
  IF proc_801C(datf)>0 THEN
  BEGIN
    cc:='';
    REPEAT
      proc_A26A(cc,15,12,4,[^M,^Z],tc);
      IF cc<>'' THEN
      BEGIN
        proc_9039(idxc,d,cc);
        IF v_FCF5 THEN
        BEGIN
          proc_7CA6(datf,d,cust); proc_A9C1(cust);
        END ELSE
        BEGIN
          gotoxy(5,18);
          write('ERROR: CUSTOMER CODE NOT FOUND'); proc_A1F4;
        END;
      END;
    UNTIL v_FCF5 OR (cc='');
    gotoxy(5,18); write(clreol);
    IF cc='' THEN
    BEGIN
      l:=1; fn:=''; ln:='';
      REPEAT
        CASE l OF
          1: proc_A26A(fn,15,12,6,[^I,^M,^Z],tc);
          2: proc_A26A(ln,30,39,6,[^I,^M,^Z],tc);
        END;
        IF (tc=^I) OR (tc=^M) THEN l:=3-l;
      UNTIL (tc=^M) AND (l=1) OR (tc=^Z);
      kn:=proc_ACFE(ln,fn); proc_90B0(idxn,d,kn);
      IF NOT v_FCF5 THEN proc_8A4B(idxn,d,kn);
      REPEAT
        proc_7CA6(datf,d,cust); proc_A9C1(cust);
        select('Find: N)ext, P)revious, Q)uit',['N','P','Q'],ch);
        CASE ch OF
          'N': REPEAT proc_879D(idxn,d,kn) UNTIL v_FCF5;
          'P': REPEAT proc_8A4B(idxn,d,kn) UNTIL v_FCF5;
        END;
      UNTIL ch='Q';
    END;
    select('Find: E)dit, D)elete, Q)uit',['E','D','Q'],ch);
    WITH cust DO
    CASE ch OF
      'E':
      BEGIN
        pc:=ccode; pn:=proc_ACFE(lname,fname);
        REPEAT
          proc_A866(cust);
          IF ccode=pc THEN v_FCF5:=false ELSE
          BEGIN
            cc:=ccode; proc_9039(idxc,i,cc); IF v_FCF5 THEN proc_A1F4;
          END;
        UNTIL NOT v_FCF5;
        proc_7CDE(datf,d,cust);
        IF ccode<>pc THEN
        BEGIN
          proc_96A7(idxc,d,pc); proc_90F3(idxc,d,ccode);
        END;
        kn:=proc_ACFE(lname,fname);
        IF kn<>pn THEN
        BEGIN
          proc_96A7(idxn,d,pn); proc_90F3(idxn,d,kn);
        END;
      END;
      'D':
      BEGIN
        proc_96A7(idxc,d,ccode);
        kn:=proc_ACFE(lname,fname); proc_96A7(idxn,d,kn);
        proc_7FCE(datf,d);
      END;
    END;
  END ELSE proc_A1F4;
END;
BEGIN {UPDATE}
  proc_A6D7;
  REPEAT
    select('Update: A)dd, F)ind, Q)uit',['A','F','Q'],ch);
    CASE ch OF
      'A': add;
      'F': proc_AF3D;
    END;
    IF ch<>'Q' THEN
    BEGIN
      gotoxy(59,1); write(proc_801C(datf):5); proc_A71F;
    END;
  UNTIL ch='Q';
END;
PROCEDURE proc_B0BD;
LABEL escape;
VAR
  d,l,ld: integer;
  ch,co,cs: char;
  cc: STRING[15];
  kn: STRING[25];
  name: STRING[35];
  cust: custrec;
BEGIN
  select('Output Device: P)rinter, S)creen',['P','S'],co);
  select('Sort By: C)ode, N)ame, U)nsorted',['C','N','U'],cs);
  gotoxy(0,22); write('Press <ESC> to abort',clreol);
  proc_8784(idxc);
  proc_8784(idxn);
  d:=0; ld:=proc_7FE8(datf)-1; l:=3;
  REPEAT
    IF keypress THEN
    BEGIN
      read(kbd,ch); IF ch=@27 THEN GOTO escape;
    END;
    CASE cs OF
      'C': proc_879D(idxc,d,cc);
      'N': proc_879D(idxn,d,kn);
      'U':
      BEGIN
        v_FCF5:=false;
        WHILE (d<ld) AND NOT v_FCF5 DO
        BEGIN
          d:=d+1; proc_7CA6(datf,d,cust);
          v_FCF5:=cust.status=0;
        END;
      END;
    END;
    IF v_FCF5 THEN WITH cust DO
    BEGIN
      IF cs<>'U' THEN proc_7CA6(datf,d,cust);
      name:=lname;
      IF fname<>'' THEN name:=name+', '+fname;
      IF co='P' THEN
      BEGIN
        write(lst,ccode,'':16-len(ccode));
        write(lst,name,'':36-len(name));
        writeln(lst,copy(cmpny,1,25));
      END ELSE
      BEGIN
        IF l=21 THEN
        BEGIN
          gotoxy(0,22);
          write('Press <RETURN> to continue or <ESC> to abort',clreol);
          REPEAT read(kbd,ch) UNTIL (ch=^M) OR (ch=@27);
          IF ch=@27 THEN GOTO escape;
          gotoxy(0,22); write('Press <ESC> to abort',clreol);
          proc_A2DD; l:=3;
        END;
        gotoxy(0,l); write(ccode);
        gotoxy(16,l); write(name);
        gotoxy(52,l); write(copy(cmpny,1,25));
        l:=l+1;
      END;
    END;
  UNTIL NOT v_FCF5;
  IF co='S' THEN
  BEGIN
    gotoxy(0,22); write('Press <RETURN>',clreol);
    REPEAT read(kbd,ch) UNTIL ch=^M;
  END;
  escape:
END;
BEGIN
  writeln(clrhom,proc_A191('-',79));
  writeln('PolyFile Customer Data Base');
  writeln(proc_A191('-',79));
  gotoxy(0,21); writeln(proc_A191('-',79));
  writeln; write(proc_A191('-',79)); gotoxy(0,3);
  proc_7F53;
  proc_7DE4(datf,'CUST.DAT',crsize);
  IF v_FCF5 THEN proc_8214(idxc,'CUST.IXC',15,0);
  IF v_FCF5 THEN proc_8214(idxn,'CUST.IXN',25,1);
  IF NOT v_FCF5 THEN
  BEGIN
    select('Data files missing. Create new files (Y/N)',['Y','N'],ch);
    IF ch='Y' THEN
    BEGIN
      proc_7C6D(datf,'CUST.DAT',crsize);
      proc_818A(idxc,'CUST.IXC',15,0);
      proc_818A(idxn,'CUST.IXN',25,1);
    END ELSE
    GOTO stop;
  END;
  gotoxy(59,1); write(proc_801C(datf):5,' Records In Use');
  REPEAT
    select('Select: U)pdate, L)ist, Q)uit',['U','L','Q'],ch);
    CASE ch OF
      'U': update;
      'L': proc_B0BD;
    END;
    IF ch<>'Q' THEN proc_A2DD;
  UNTIL ch='Q';
  proc_7EC9(datf);
  proc_82A6(idxc);
  proc_82A6(idxn);
  stop:
  write(clrhom);
END.
