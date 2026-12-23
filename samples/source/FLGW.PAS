{ $W1 }
program flgw;
type
  rec = record
    a, b : integer
  end;
var
  r, s : rec;
begin
  with r do
    with s do
      begin
        a := 1
      end
end.
