#!/usr/bin/env python3
"""Parse the PolyPascal-80 V3.10 installer data (VERIFIED against
org/INSTALL.PAS source, 2026-12-24).

Patch area (CONFIRMED-BY-SOURCE + VERIFIED-BINARY):
  PPAS.COM file bytes 0..363 hold the head of a `datarec` record:
    +0 f1: byte; +1 edofs: integer (file offset of the 2nd config
    block); +3 pstwd: integer, must be $9090 (two NOPs) else the
    2nd block is not trusted and INSTALL uses defaults (clear2).
  2nd block: 312 bytes AT FILE OFFSET edofs+3:
    rdelay:2, altkey[0..255], xstep,backf,insmf,autof,tabsf,errmod,
    hlpstr,ermstr,wrkstr (3x filename{drv,nam[8],ext[3]}),
    pasext,bakext,comext,chnext (4x[3]).

INSTALL.TRM / INSTALL.DAT (CONFIRMED-BY-SOURCE: typed FILE OF):
  4-byte header: record count (word), record size (word) — emitted
  by PolyPascal for FILE OF <record>; then count records of that
  size. TRM: 40 x str31 (name slots). DAT: 40 x pdatrec = 590 bytes
  captured from &data.termname, so record layout starts at termname.

Usage: tools/parse_install.py [dir]  (default org/)
Prints a terminal table + PPAS.COM config; --json for machine form.
"""
import json, os, struct, sys

args = [a for a in sys.argv[1:] if not a.startswith('--')]
DIR = args[0] if args else 'org'
SEQS = ['gxyls','clhs','cess','cels','ilns','dlns','rons','rofs',
        'ions','iofs','uons','uofs','bons','bofs','aofs']

def s8(b, o):   # ShortString: length byte + chars
    n = b[o]
    return b[o+1:o+1+min(n, 8)].decode('latin-1') if n <= 8 else ''

def fname(b, o):
    drv = b[o]
    nam = b[o+1:o+9].decode('latin-1').rstrip()
    ext = b[o+9:o+12].decode('latin-1').rstrip()
    pre = '' if (drv & 0x7F) == 0 else chr((drv & 0x7F) + 64) + ':'
    return f'{pre}{nam}.{ext}'

def parse_datrec(d):
    """d = 590 bytes starting at termname (DAT record) — mirrors datarec."""
    n = d[0]
    r = {'termname': d[1:1+n].decode('latin-1') if n <= 31 else '',
         'width': d[32], 'height': d[33]}
    r['gxyls'] = s8(d, 34); r['gxyss'] = s8(d, 43)[:4]; r['gxyts'] = s8(d, 48)[:4]
    r['colblin'] = d[53]; r['coorofs'] = d[54]; r['coorfmt'] = d[55]
    off = 56
    for k in SEQS[1:]:
        r[k] = s8(d, off); off += 9
    # rdelay sits after f3 (150 filler bytes): 182 + 150 = 332
    r['rdelay'] = struct.unpack_from('<h', d, 332)[0]
    return r

def hexs(s):
    return ' '.join(f'{ord(c):02X}' for c in s) if s else '(empty)'

def main():
    out = {}
    pp = open(os.path.join(DIR, 'PPAS.COM'), 'rb').read()
    edofs = struct.unpack_from('<h', pp, 1)[0]
    pstwd = struct.unpack_from('<H', pp, 3)[0]
    n = pp[32]
    cfg = {'f1': pp[0], 'edofs': edofs, 'pstwd': hex(pstwd),
           'pstwd_ok': pstwd == 0x9090,
           'termname': pp[33:33+n].decode('latin-1') if n <= 31 else '',
           'width': pp[64], 'height': pp[65]}
    # block-1 seq fields per datarec: gxyls str8@66, gxyss/gxyts str4@75/80,
    # colblin/coorofs/coorfmt@85..87, then the 14 str8 sequences from 88
    cfg['gxyls'] = s8(pp, 66)
    cfg['gxyss'] = s8(pp, 75); cfg['gxyts'] = s8(pp, 80)
    cfg['colblin'] = pp[85]; cfg['coorofs'] = pp[86]; cfg['coorfmt'] = pp[87]
    off = 88
    for k in SEQS[1:]:
        cfg[k] = s8(pp, off); off += 9
    if pstwd == 0x9090:
        # INSTALL.PAS getdata: b2sec=(edofs+3) DIV 128 - 2; seek+blockread
        # 4 sectors; source = b2sec*128 + (edofs+3 MOD 128) = edofs+3-256.
        b = pp[edofs+3-256: edofs+3-256+312]
        cfg['rdelay'] = struct.unpack_from('<h', b, 0)[0]
        cfg['altkey_nonzero'] = sum(1 for x in b[2:258] if x)
        f = b[258:264]
        cfg.update(zip(('xstep','backf','insmf','autof','tabsf','errmod'), f))
        cfg['hlpstr'] = fname(b, 264); cfg['ermstr'] = fname(b, 276)
        cfg['wrkstr'] = fname(b, 288)
        cfg['exts'] = [b[300:303], b[303:306], b[306:309], b[309:312]]
        cfg['exts'] = [e.decode('latin-1').rstrip() for e in cfg['exts']]
    out['ppas_com'] = cfg

    trm = open(os.path.join(DIR, 'INSTALL.TRM'), 'rb').read()
    dat = open(os.path.join(DIR, 'INSTALL.DAT'), 'rb').read()
    tcnt, tsz = struct.unpack_from('<HH', trm, 0)
    dcnt, dsz = struct.unpack_from('<HH', dat, 0)
    terms = []
    for i in range(min(tcnt, dcnt)):
        name = ''
        t = trm[4+i*tsz: 4+(i+1)*tsz]
        if t and t[0] <= 31:
            name = t[1:1+t[0]].decode('latin-1').strip()
        d = dat[4+i*dsz: 4+i*dsz+dsz]
        rec = parse_datrec(d) if d else {}
        if name or rec.get('termname'):
            terms.append({'index': i, 'slot_name': name, **rec})
    out['terminals'] = terms
    out['headers'] = {'trm': [tcnt, tsz], 'dat': [dcnt, dsz]}

    if '--json' in sys.argv:
        print(json.dumps(out, indent=1))
        return
    c = out['ppas_com']
    print(f"PPAS.COM config: name={c['termname']!r} {c['width']}x{c['height']} "
          f"f1={c['f1']} edofs=0x{c['edofs'] & 0xFFFF:04X} pstwd={c['pstwd']} "
          f"(ok={c['pstwd_ok']})")
    for k in ('rdelay','xstep','backf','insmf','autof','tabsf','errmod',
              'hlpstr','ermstr','wrkstr','exts','altkey_nonzero',
              'gxyls','gxyss','gxyts','colblin','coorofs','coorfmt',
              *SEQS[1:]):
        if k in c:
            print(f'  {k:15} {c[k]}')
    print(f"\n{len(terms)} populated terminal configurations "
          f"(TRM {out['headers']['trm']}, DAT {out['headers']['dat']}):")
    for t in terms:
        print(f" [{t['index']:2}] {t['termname']!r} "
              f"{t['width']}x{t['height']} coor(fmt={t['coorfmt']},"
              f"ofs={t['coorofs']},lineFirst={t['colblin']}) "
              f"rdelay={t['rdelay']}")
        for k in SEQS:
            if t.get(k):
                print(f"      {k:6} {hexs(t[k])}")

if __name__ == '__main__':
    main()
