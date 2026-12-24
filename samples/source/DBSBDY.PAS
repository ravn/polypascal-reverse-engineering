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
  iosts: integer;
  ok: boolean;
  p_rbuf: p_recbuf;
  p_nbuf: p_nodbuf;
  p_nmap: p_nodmap;
PROCEDURE iocheck(VAR datf: datafile; r: integer);
VAR
  p: integer;
BEGIN
  WRITELN('ZM01 iocheck');
  IF iosts<>0 THEN WITH datf DO
  BEGIN
    writeln;
    writeln('PolyFile I/O Error ',iosts);
    writeln('File ',chr(cdrv+64),':',cnam,'.',ctyp,' Record ',r);
    writeln('Program terminated');
    halt;
  END;
END;
PROCEDURE getrec(VAR datf: datafile; r: integer; VAR buffer);
VAR
  b: byte AT buffer;
BEGIN
  WRITELN('ZM02 getrec');
  seek(datf.f,r); read(datf.f,b);
  iosts:=iores; iocheck(datf,r);
END;
PROCEDURE putrec(VAR datf: datafile; r: integer; VAR buffer);
VAR
  b: byte AT buffer;
BEGIN
  WRITELN('ZM03 putrec');
  seek(datf.f,r); write(datf.f,b);
  iosts:=iores; iocheck(datf,r);
END;
PROCEDURE makefile(VAR datf: datafile; fnam: p_str14; reclen: integer);
BEGIN
  WRITELN('ZM04 makefile');
  assign(datf.f,fnam); rewrite(datf.f); iosts:=iores;
  IF iosts=3 THEN ok:=false ELSE
  BEGIN
    iocheck(datf,0); datf.recl:=reclen; datf.ffre:=-1;
    datf.nfre:=0; datf.int1:=0; datf.int2:=0;
    move(datf.ffre,p_rbuf,8); putrec(datf,0,p_rbuf);
    ok:=true;
  END;
END;
PROCEDURE openfile(VAR datf: datafile; fnam: p_str14; reclen: integer);
BEGIN
  WRITELN('ZM05 openfile');
  assign(datf.f,fnam); reset(datf.f); iosts:=iores;
  IF iosts=2 THEN ok:=false ELSE
  BEGIN
    IF iosts=1 THEN iosts:=0;
    iocheck(datf,0); datf.recl:=reclen;
    getrec(datf,0,p_rbuf); move(p_rbuf,datf.ffre,8);
    ok:=true;
  END;
END;
PROCEDURE closefile(VAR datf: datafile);
BEGIN
  WRITELN('ZM06 closefile');
  move(datf.ffre,p_rbuf,8); putrec(datf,0,p_rbuf);
  close(datf.f); iosts:=iores; iocheck(datf,0);
END;
PROCEDURE addrec(VAR datf: datafile; VAR r: integer; VAR buffer);
BEGIN
  WRITELN('ZM07 addrec');
  IF datf.ffre=-1 THEN r:=datf.nrec ELSE
  BEGIN
    r:=datf.ffre; getrec(datf,r,p_rbuf);
    move(p_rbuf,datf.ffre,2); datf.nfre:=datf.nfre-1;
  END;
  putrec(datf,r,buffer);
END;
PROCEDURE deleterec(VAR datf: datafile; r: integer);
BEGIN
  WRITELN('ZM08 deleterec');
  move(datf.ffre,p_rbuf,2); putrec(datf,r,p_rbuf);
  datf.ffre:=r; datf.nfre:=datf.nfre+1;
END;
FUNCTION filelen(VAR datf: datafile): integer;
BEGIN
  WRITELN('ZM09 filelen');
  filelen:=datf.nrec;
END;
FUNCTION usedrecs(VAR datf: datafile): integer;
BEGIN
  WRITELN('ZM10 usedrecs');
  usedrecs:=datf.nrec-datf.nfre-1;
END;
PROCEDURE initindex;
VAR
  i: integer;
BEGIN
  WRITELN('ZM11 initindex');
  FOR i:=1 TO nbufsize DO
  BEGIN
    p_nbuf[i].ifp:=NIL; p_nbuf[i].upd:=false; p_nmap[i]:=i;
  END;
END;
PROCEDURE p_pack(VAR n: p_nodrec; klen: integer);
VAR
  i: integer;
  p: ARRAY[0..maxint] OF byte AT n;
BEGIN
  WRITELN('ZM12 p_pack');
  IF klen<>maxksize THEN
  FOR i:=1 TO nodesize DO move(n.e[i],p[(i-1)*(klen+5)+3],klen+5);
END;
PROCEDURE p_unpack(VAR n: p_nodrec; klen: integer);
VAR
  i: integer;
  p: ARRAY[0..maxint] OF byte AT n;
BEGIN
  WRITELN('ZM13 p_unpack');
  IF klen<>maxksize THEN
  FOR i:=nodesize DOWNTO 1 DO move(p[(i-1)*(klen+5)+3],n.e[i],klen+5);
END;
PROCEDURE makeindex(VAR idxf: indexfile; fnam: p_str14; keylen,s: integer);
VAR
  k: integer;
BEGIN
  WRITELN('ZM14 makeindex');
  k:=(keylen+5)*nodesize+3;
  makefile(idxf.d,fnam,k);
  idxf.dupkey:=s<>0; idxf.klen:=keylen;
  idxf.rr:=0; idxf.pp:=0;
END;
PROCEDURE openindex(VAR idxf: indexfile; fnam: p_str14; keylen,s: integer);
VAR
  k: integer;
BEGIN
  WRITELN('ZM15 openindex');
  k:=(keylen+5)*nodesize+3;
  openfile(idxf.d,fnam,k);
  idxf.dupkey:=s<>0; idxf.klen:=keylen;
  idxf.rr:=idxf.d.int1; idxf.pp:=0;
END;
PROCEDURE closeindex(VAR idxf: indexfile);
VAR
  i: integer;
BEGIN
  WRITELN('ZM16 closeindex');
  FOR i:=1 TO nbufsize DO WITH p_nbuf[i] DO
  IF ifp=ptr(addr(idxf)) THEN
  BEGIN
    ifp:=NIL;
    IF upd THEN
    BEGIN
      p_pack(n,idxf.klen); putrec(idxf.d,nr,n); upd:=false;
    END;
  END;
  idxf.d.int1:=idxf.rr; closefile(idxf.d);
END;
PROCEDURE p_last(i: integer);
VAR
  j,k: integer;
BEGIN
  WRITELN('ZM17 p_last');
  j:=1; WHILE (p_nmap[j]<>i) AND (j<nbufsize) DO j:=j+1;
  FOR k:=j TO nbufsize-1 DO p_nmap[k]:=p_nmap[k+1];
  p_nmap[nbufsize]:=i;
END;
PROCEDURE p_getn(VAR idxf: indexfile; r: integer; VAR np: p_nodrcp);
VAR
  i,j,k: integer;
  found: boolean;
BEGIN
  WRITELN('ZM18 p_getn');
  found:=false;
  FOR j:=1 TO nbufsize DO IF NOT found THEN WITH p_nbuf[j] DO
  IF (ifp=ptr(addr(idxf))) AND (nr=r) THEN
  BEGIN
    i:=j; found:=true;
  END;
  IF NOT found THEN
  BEGIN
    i:=p_nmap[1];
    WITH p_nbuf[i] DO
    BEGIN
      IF upd THEN
      BEGIN
        p_pack(n,ifp^.klen); putrec(ifp^.d,nr,n);
      END;
      getrec(idxf.d,r,n); p_unpack(n,idxf.klen);
      ifp:=ptr(addr(idxf)); nr:=r; upd:=false;
    END;
  END;
  p_last(i); np:=ptr(addr(p_nbuf[i]));
END;
PROCEDURE p_newn(VAR idxf: indexfile; VAR r: integer; VAR np: p_nodrcp);
VAR
  i: integer;
BEGIN
  WRITELN('ZM19 p_newn');
  i:=p_nmap[1];
  WITH p_nbuf[i] DO
  BEGIN
    IF upd THEN
    BEGIN
      p_pack(n,ifp^.klen); putrec(ifp^.d,nr,n);
    END;
    addrec(idxf.d,r,n);
    ifp:=ptr(addr(idxf)); nr:=r; upd:=false;
  END;
  p_last(i); np:=ptr(addr(p_nbuf[i]));
END;
PROCEDURE p_updn(np: p_nodrcp);
VAR
  p: p_nbfrcp AT np;
BEGIN
  WRITELN('ZM20 p_updn');
  p^.upd:=true;
END;
PROCEDURE p_retn(VAR np: p_nodrcp);
VAR
  p: p_nbfrcp AT np;
BEGIN
  WRITELN('ZM21 p_retn');
  WITH p^ DO
  BEGIN
    deleterec(ifp^.d,nr); ifp:=NIL; upd:=false;
  END;
END;
PROCEDURE p_xkey(VAR k; klen: integer);
VAR
  key: p_keystr AT k;
BEGIN
  WRITELN('ZM22 p_xkey');
  IF ord(key[0])>klen THEN key[0]:=chr(klen);
END;
FUNCTION p_ckey(VAR k1,k2; dr1,dr2: integer; dup: boolean): integer;
VAR
  key1: p_keystr AT k1;
  key2: p_keystr AT k2;
BEGIN
  WRITELN('ZM23 p_ckey');
  IF key1=key2 THEN
  IF dup THEN p_ckey:=dr1-dr2 ELSE p_ckey:=0 ELSE
  IF key1>key2 THEN p_ckey:=1 ELSE p_ckey:=-1;
END;
PROCEDURE clearkey(VAR idxf: indexfile);
BEGIN
  WRITELN('ZM24 clearkey');
  idxf.pp:=0;
END;
{$A+,I-,R-}
PROCEDURE nextkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  r: integer;
  n: p_nodrcp;
BEGIN
  WRITELN('ZM25 nextkey');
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
  WRITELN('ZM26 prevkey');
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
PROCEDURE p_finkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  npr,c,k,l,r: integer;
  rkey: p_keystr;
  n: p_nodrcp;
BEGIN
  WRITELN('ZM27 p_finkey');
  WITH idxf DO
  BEGIN
    p_xkey(pkey,klen); ok:=false; pp:=0; npr:=rr;
    WHILE (npr<>0) AND NOT ok DO
    BEGIN
      pp:=pp+1; path[pp].nr:=npr; p_getn(idxf,npr,n);
      WITH n^ DO
      BEGIN
        l:=1; r:=ne;
        REPEAT
          k:=(l+r) DIV 2;
          c:=p_ckey(pkey,e[k].key,0,e[k].dr,dupkey);
          IF c<=0 THEN r:=k-1; IF c>=0 THEN l:=k+1;
        UNTIL r<l;
        IF l-r>1 THEN
        BEGIN
          pdr:=e[k].dr; r:=k; ok:=true;
        END;
        IF r=0 THEN npr:=nr0 ELSE npr:=e[r].nr;
      END;
      path[pp].ep:=r;
    END;
    IF NOT ok AND (pp>0) THEN
    BEGIN
      WHILE (pp>1) AND (path[pp].ep=0) DO pp:=pp-1;
      IF path[pp].ep=0 THEN pp:=0;
    END;
  END;
END;
PROCEDURE findkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
  tkey: p_keystr;
BEGIN
  WRITELN('ZM28 findkey');
  p_finkey(idxf,pdr,pkey);
  IF NOT ok AND idxf.dupkey THEN
  BEGIN
    tkey:=pkey; nextkey(idxf,pdr,pkey);
    ok:=ok AND (pkey=tkey);
  END;
END;
PROCEDURE searchkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
VAR
  pkey: p_keystr AT pk;
BEGIN
  WRITELN('ZM29 searchkey');
  p_finkey(idxf,pdr,pkey);
  IF NOT ok THEN nextkey(idxf,pdr,pkey);
END;
{$A+,I-,R-}
PROCEDURE addkey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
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
  WRITELN('ZM32 insert');
  p_getn(idxf,npr,n);
  WITH n^ DO
  BEGIN
  WRITELN('ZM31 search');
    IF ne<nodesize THEN
    BEGIN
  WRITELN('ZM30 addkey');
      ne:=ne+1; FOR i:=ne DOWNTO r+2 DO e[i]:=e[i-1];
      e[r+1]:=pe; passup:=false;
    END ELSE
    BEGIN
      p_newn(idxf,mpr,m);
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
      pe:=te; p_updn(m);
    END;
  END;
  p_updn(n);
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
    p_getn(idxf,npr,n);
    WITH n^ DO
    BEGIN
      l:=1; r:=ne;
      REPEAT
        k:=(l+r) DIV 2;
        c:=p_ckey(pkey,e[k].key,pdr,e[k].dr,idxf.dupkey);
        IF c<=0 THEN r:=k-1; IF c>=0 THEN l:=k+1;
      UNTIL r<l;
      IF l-r>1 THEN
      BEGIN
        ok:=false; passup:=false;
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
    p_xkey(pkey,klen); ok:=true; search(rr);
    IF passup THEN
    BEGIN
      npr:=rr; p_newn(idxf,rr,n);
      WITH n^ DO
      BEGIN
        ne:=1; nr0:=npr; e[1]:=pe;
      END;
      p_updn(n);
    END;
    pp:=0;
  END;
END;
{$A+,I-,R-}
PROCEDURE deletekey(VAR idxf: indexfile; VAR pdr: integer; VAR pk);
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
  WRITELN('ZM35 uflow');
  p_getn(idxf,npr,n); p_getn(idxf,mpr,m);
  IF r<n^.ne THEN
  BEGIN
  WRITELN('ZM34 delb');
    r:=r+1; lpr:=n^.e[r].nr; p_getn(idxf,lpr,l);
    k:=(l^.ne-nodehalf+1) DIV 2;
    m^.e[nodehalf]:=n^.e[r]; m^.e[nodehalf].nr:=l^.nr0;
    IF k>0 THEN
    BEGIN
  WRITELN('ZM33 deletekey');
      FOR i:=1 TO k-1 DO m^.e[i+nodehalf]:=l^.e[i];
      n^.e[r]:=l^.e[k]; n^.e[r].nr:=lpr;
      l^.nr0:=l^.e[k].nr; l^.ne:=l^.ne-k;
      FOR i:=1 TO l^.ne DO l^.e[i]:=l^.e[i+k];
      m^.ne:=nodehalf-1+k; usize:=false; p_updn(l);
    END ELSE
    BEGIN
      FOR i:=1 TO nodehalf DO m^.e[i+nodehalf]:=l^.e[i];
      FOR i:=r TO n^.ne-1 DO n^.e[i]:=n^.e[i+1];
      m^.ne:=nodesize; n^.ne:=n^.ne-1; p_retn(l);
      usize:=n^.ne<nodehalf;
    END;
    p_updn(m);
  END ELSE
  BEGIN
    IF r=1 THEN lpr:=n^.nr0 ELSE lpr:=n^.e[r-1].nr; p_getn(idxf,lpr,l);
    le:=l^.ne+1; k:=(le-nodehalf) DIV 2;
    IF k>0 THEN
    BEGIN
      FOR i:=nodehalf-1 DOWNTO 1 DO m^.e[i+k]:=m^.e[i];
      m^.e[k]:=n^.e[r]; m^.e[k].nr:=m^.nr0; le:=le-k;
      FOR i:=k-1 DOWNTO 1 DO m^.e[i]:=l^.e[i+le];
      m^.nr0:=l^.e[le].nr; n^.e[r]:=l^.e[le]; n^.e[r].nr:=mpr;
      l^.ne:=le-1; m^.ne:=nodehalf-1+k; usize:=false; p_updn(m);
    END ELSE
    BEGIN
      l^.e[le]:=n^.e[r]; l^.e[le].nr:=m^.nr0;
      FOR i:=1 TO nodehalf-1 DO l^.e[i+le]:=m^.e[i];
      l^.ne:=nodesize; n^.ne:=n^.ne-1; p_retn(m);
      usize:=n^.ne<nodehalf;
    END;
    p_updn(l);
  END;
  p_updn(n);
END;
{$A-}
PROCEDURE dela(mpr: integer);
VAR
  c,xpr: integer;
  m: p_nodrcp;
BEGIN
  WRITELN('ZM36 dela');
  p_getn(idxf,mpr,m);
  WITH m^ DO
  BEGIN
    xpr:=e[ne].nr;
    IF xpr<>0 THEN
    BEGIN
      c:=ne; dela(xpr); IF usize THEN uflow(mpr,xpr,c);
    END ELSE
    BEGIN
      p_getn(idxf,npr,n);
      e[ne].nr:=n^.e[k].nr; n^.e[k]:=e[ne];
      ne:=ne-1; usize:=ne<nodehalf;
      p_updn(n); p_updn(m);
    END;
  END;
END;
BEGIN
  IF npr=0 THEN
  BEGIN
    ok:=false; usize:=false;
  END ELSE
  BEGIN
    p_getn(idxf,npr,n);
    WITH n^ DO
    BEGIN
      l:=1; r:=ne;
      REPEAT
        k:=(l+r) DIV 2;
        c:=p_ckey(pkey,e[k].key,pdr,e[k].dr,idxf.dupkey);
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
	  p_updn(n);
	END ELSE
	BEGIN
	  dela(xpr); IF usize THEN uflow(npr,xpr,r);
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
    p_xkey(pkey,klen); ok:=true; delb(rr);
    IF usize THEN
    BEGIN
      p_getn(idxf,rr,n);
      IF n^.ne=0 THEN
      BEGIN
        rr:=n^.nr0; p_retn(n);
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
  WRITELN('ZM37 cap');
  IF (ch>='a') AND (ch<='z') THEN
  cap:=chr(ord(ch)-32) ELSE cap:=ch;
END;
FUNCTION caps(s: str80): str80;
VAR
  p: integer;
BEGIN
  WRITELN('ZM38 caps');
  FOR p:=1 TO len(s) DO s[p]:=cap(s[p]);
  caps:=s;
END;
FUNCTION cstr(c: char; n: integer): str80;
VAR
  s: STRING[80];
BEGIN
  WRITELN('ZM39 cstr');
  IF n<0 THEN n:=0; s[0]:=chr(n); fill(s[1],n,c);
  cstr:=s;
END;
PROCEDURE beep;
BEGIN
  WRITELN('ZM40 beep');
  write(^G);
END;
PROCEDURE inpstr(VAR s: anystr; l,x,y: integer;
  term: charset; VAR tc: char);
CONST
  fc = '_';
VAR
  p: integer;
  ch: char;
BEGIN
  WRITELN('ZM41 inpstr');
  gotoxy(x,y); write(s,cstr(fc,l-len(s))); p:=0;
  REPEAT
    gotoxy(x+p,y); read(kbd,ch);
    CASE ch OF
      @32..@126:
      IF p<l THEN
      BEGIN
        IF len(s)=l THEN delete(s,l,1);
        p:=p+1; insert(ch,s,p);
        write(copy(s,p,l));
      END ELSE beep;
      ^S: IF p>0 THEN p:=p-1 ELSE beep;
      ^D: IF p<len(s) THEN p:=p+1 ELSE beep;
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
      END ELSE beep;
      ^Y:
      BEGIN
        write(cstr(fc,len(s)-p)); delete(s,p+1,l);
      END;
    OTHERWISE
      IF NOT(ch IN term) THEN beep;
    END;
  UNTIL ch IN term;
  p:=len(s); gotoxy(x+p,y); write('':l-p);
  tc:=ch;
END;
PROCEDURE select(pr: str80; term: charset; VAR tc: char);
VAR
  ch: char;
BEGIN
  WRITELN('ZM42 select');
  gotoxy(0,22); write(pr,'? ',clreol);
  REPEAT
    read(kbd,ch); tc:=cap(ch);
    IF NOT(tc IN term) THEN beep;
  UNTIL tc IN term;
  write(ch);
END;
PROCEDURE clrframe;
VAR
  i: integer;
BEGIN
  WRITELN('ZM43 clrframe');
  FOR i:=3 TO 20 DO
  BEGIN
    gotoxy(0,i); write(clreol);
  END;
END;
PROCEDURE outform;
BEGIN
  WRITELN('ZM44 outform');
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
PROCEDURE clrform;
BEGIN
  WRITELN('ZM45 clrform');
  gotoxy(12,4); write('':15); gotoxy(34,4); write(clreol);
  gotoxy(12,6); write('':15); gotoxy(39,6); write(clreol);
  gotoxy(12,8); write(clreol); gotoxy(12,9); write(clreol);
  gotoxy(12,10); write(clreol); gotoxy(12,12); write('':15);
  gotoxy(39,12); write(clreol); gotoxy(12,14); write(clreol);
  gotoxy(12,15); write(clreol); gotoxy(12,16); write(clreol);
END;
PROCEDURE inpcust(VAR cust: custrec);
CONST
  term: charset = [^E,^I,^M,^X,^Z];
VAR
  l: integer;
  tc: char;
BEGIN
  WRITELN('ZM46 inpcust');
  l:=1;
  WITH cust DO
  REPEAT
    CASE l OF
      1: inpstr(ccode,15,12,4,term,tc);
      2: inpstr(cdate,8,34,4,term,tc);
      3: inpstr(fname,15,12,6,term,tc);
      4: inpstr(lname,30,39,6,term,tc);
      5: inpstr(cmpny,40,12,8,term,tc);
      6: inpstr(addr1,30,12,9,term,tc);
      7: inpstr(addr2,30,12,10,term,tc);
      8: inpstr(phone,15,12,12,term,tc);
      9: inpstr(pextn,5,39,12,term,tc);
      10: inpstr(rmrk1,40,12,14,term,tc);
      11: inpstr(rmrk2,40,12,15,term,tc);
      12: inpstr(rmrk3,40,12,16,term,tc);
    END;
    IF (tc=^I) OR (tc=^M) OR (tc=^X) THEN
    IF l=12 THEN l:=1 ELSE l:=l+1 ELSE
    IF tc=^E THEN
    IF l=1 THEN l:=12 ELSE l:=l-1;
  UNTIL (tc=^M) AND (l=1) OR (tc=^Z);
END;
PROCEDURE outcust(VAR cust: custrec);
BEGIN
  WRITELN('ZM47 outcust');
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
FUNCTION keyn(ln: str15; fn: str10): str25;
CONST
  blanks = '               ';
BEGIN
  WRITELN('ZM48 keyn');
  keyn:=caps(ln)+copy(blanks,1,15-len(ln))+caps(fn);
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
  WRITELN('ZM50 add');
  WITH cust DO
  BEGIN
  WRITELN('ZM49 update');
    fill(cust,size(cust),0);
    REPEAT
      inpcust(cust); cc:=ccode; findkey(idxc,d,cc);
      IF ok THEN
      BEGIN
        gotoxy(5,18);
        write('ERROR: DUPLICATE CUSTOMER CODE'); beep;
      END;
    UNTIL NOT ok;
    addrec(datf,d,cust); addkey(idxc,d,ccode);
    kn:=keyn(lname,fname); addkey(idxn,d,kn);
    gotoxy(5,18); write(clreol);
  END;
END;
PROCEDURE find;
VAR
  d,l,i: integer;
  ch,tc: char;
  cc,pc,fn: STRING[15];
  kn,pn: STRING[25];
  ln: STRING[30];
  cust: custrec;
BEGIN
  WRITELN('ZM51 find');
  IF usedrecs(datf)>0 THEN
  BEGIN
    cc:='';
    REPEAT
      inpstr(cc,15,12,4,[^M,^Z],tc);
      IF cc<>'' THEN
      BEGIN
        findkey(idxc,d,cc);
        IF ok THEN
        BEGIN
          getrec(datf,d,cust); outcust(cust);
        END ELSE
        BEGIN
          gotoxy(5,18);
          write('ERROR: CUSTOMER CODE NOT FOUND'); beep;
        END;
      END;
    UNTIL ok OR (cc='');
    gotoxy(5,18); write(clreol);
    IF cc='' THEN
    BEGIN
      l:=1; fn:=''; ln:='';
      REPEAT
        CASE l OF
          1: inpstr(fn,15,12,6,[^I,^M,^Z],tc);
          2: inpstr(ln,30,39,6,[^I,^M,^Z],tc);
        END;
        IF (tc=^I) OR (tc=^M) THEN l:=3-l;
      UNTIL (tc=^M) AND (l=1) OR (tc=^Z);
      kn:=keyn(ln,fn); searchkey(idxn,d,kn);
      IF NOT ok THEN prevkey(idxn,d,kn);
      REPEAT
        getrec(datf,d,cust); outcust(cust);
        select('Find: N)ext, P)revious, Q)uit',['N','P','Q'],ch);
        CASE ch OF
          'N': REPEAT nextkey(idxn,d,kn) UNTIL ok;
          'P': REPEAT prevkey(idxn,d,kn) UNTIL ok;
        END;
      UNTIL ch='Q';
    END;
    select('Find: E)dit, D)elete, Q)uit',['E','D','Q'],ch);
    WITH cust DO
    CASE ch OF
      'E':
      BEGIN
        pc:=ccode; pn:=keyn(lname,fname);
        REPEAT
          inpcust(cust);
          IF ccode=pc THEN ok:=false ELSE
          BEGIN
            cc:=ccode; findkey(idxc,i,cc); IF ok THEN beep;
          END;
        UNTIL NOT ok;
        putrec(datf,d,cust);
        IF ccode<>pc THEN
        BEGIN
          deletekey(idxc,d,pc); addkey(idxc,d,ccode);
        END;
        kn:=keyn(lname,fname);
        IF kn<>pn THEN
        BEGIN
          deletekey(idxn,d,pn); addkey(idxn,d,kn);
        END;
      END;
      'D':
      BEGIN
        deletekey(idxc,d,ccode);
        kn:=keyn(lname,fname); deletekey(idxn,d,kn);
        deleterec(datf,d);
      END;
    END;
  END ELSE beep;
END;
BEGIN {UPDATE}
  outform;
  REPEAT
    select('Update: A)dd, F)ind, Q)uit',['A','F','Q'],ch);
    CASE ch OF
      'A': add;
      'F': find;
    END;
    IF ch<>'Q' THEN
    BEGIN
      gotoxy(59,1); write(usedrecs(datf):5); clrform;
    END;
  UNTIL ch='Q';
END;
PROCEDURE list;
LABEL escape;
VAR
  d,l,ld: integer;
  ch,co,cs: char;
  cc: STRING[15];
  kn: STRING[25];
  name: STRING[35];
  cust: custrec;
BEGIN
  WRITELN('ZM52 list');
  select('Output Device: P)rinter, S)creen',['P','S'],co);
  select('Sort By: C)ode, N)ame, U)nsorted',['C','N','U'],cs);
  gotoxy(0,22); write('Press <ESC> to abort',clreol);
  clearkey(idxc);
  clearkey(idxn);
  d:=0; ld:=filelen(datf)-1; l:=3;
  REPEAT
    IF keypress THEN
    BEGIN
  WRITELN('ZM99 main');
      read(kbd,ch); IF ch=@27 THEN GOTO escape;
    END;
    CASE cs OF
      'C': nextkey(idxc,d,cc);
      'N': nextkey(idxn,d,kn);
      'U':
      BEGIN
        ok:=false;
        WHILE (d<ld) AND NOT ok DO
        BEGIN
          d:=d+1; getrec(datf,d,cust);
          ok:=cust.status=0;
        END;
      END;
    END;
    IF ok THEN WITH cust DO
    BEGIN
      IF cs<>'U' THEN getrec(datf,d,cust);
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
          clrframe; l:=3;
        END;
        gotoxy(0,l); write(ccode);
        gotoxy(16,l); write(name);
        gotoxy(52,l); write(copy(cmpny,1,25));
        l:=l+1;
      END;
    END;
  UNTIL NOT ok;
  IF co='S' THEN
  BEGIN
    gotoxy(0,22); write('Press <RETURN>',clreol);
    REPEAT read(kbd,ch) UNTIL ch=^M;
  END;
  escape:
END;
BEGIN
  writeln(clrhom,cstr('-',79));
  writeln('PolyFile Customer Data Base');
  writeln(cstr('-',79));
  gotoxy(0,21); writeln(cstr('-',79));
  writeln; write(cstr('-',79)); gotoxy(0,3);
  initindex;
  openfile(datf,'CUST.DAT',crsize);
  IF ok THEN openindex(idxc,'CUST.IXC',15,0);
  IF ok THEN openindex(idxn,'CUST.IXN',25,1);
  IF NOT ok THEN
  BEGIN
    select('Data files missing. Create new files (Y/N)',['Y','N'],ch);
    IF ch='Y' THEN
    BEGIN
      makefile(datf,'CUST.DAT',crsize);
      makeindex(idxc,'CUST.IXC',15,0);
      makeindex(idxn,'CUST.IXN',25,1);
    END ELSE
    GOTO stop;
  END;
  gotoxy(59,1); write(usedrecs(datf):5,' Records In Use');
  REPEAT
    select('Select: U)pdate, L)ist, Q)uit',['U','L','Q'],ch);
    CASE ch OF
      'U': update;
      'L': list;
    END;
    IF ch<>'Q' THEN clrframe;
  UNTIL ch='Q';
  closefile(datf);
  closeindex(idxc);
  closeindex(idxn);
  stop:
  write(clrhom);
END.