PROGRAM seq4; {$R-}

LABEL stop;

CONST

  zed = 1;

{$I LA}
{$I LB}
{$I LC}
{$I LD}

BEGIN
  writeln(aa + bb + cc + dd + zed);
END.
