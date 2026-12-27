#!/usr/bin/env python3
"""mkindex.py OUT: arcade.idx = which arcade core knows which game, and the checksums of the files it needs. No game data, only names and CRC-32s.
Sources: the lists the cores publish (MAME 2000/2003/2003-Plus, FBNeo) and, for the FB Alpha 2012 cores, their own tables (fbadump)."""
import re, struct, sys, os, html
L = '/opt/pandorydx/ports/retroarch/work/libretro-super/'; D = '/opt/pandorydx/ports/es/build/corepick/'
def attrs(s): return dict(re.findall(r'(\w+)="([^"]*)"', s))
def dat(path):
    out = {}; bios = set(); t = html.unescape(open(path, encoding='utf8', errors='replace').read())
    for m in re.finditer(r'<(?:game|machine|resource)( [^>]*)>(.*?)</(?:game|machine|resource)>', t, re.S):
        a = attrs(m[1]); d = re.search(r'<driver ([^>]*)', m[2]); r = []
        std = re.search(r'<biosset name="([^"]*)"[^>]*default="yes"', m[2])      # of several BIOS versions only the usual one is needed
        for x in re.finditer(r'<rom ([^>]*)', m[2]):
            y = attrs(x[1])
            if y.get('bios') and not (std and y['bios'] == std[1]): continue
            if y.get('status') != 'nodump' and int(y.get('crc') or '0', 16): r.append(int(y['crc'], 16))
        out[a['name']] = [a.get('cloneof') or a.get('romof'), r, not (d and attrs(d[1]).get('status') == 'preliminary')]
        if a.get('isbios') == 'yes' or a.get('runnable') == 'no' or m[0].startswith('<resource'): bios.add(a['name'])
    return out, bios
def fba(path):
    out = {}; bios = set(); cur = None
    for l in open(path):
        w = l.split()
        if w[0] == 'G':
            cur = out[w[1]] = [w[2] if w[2] != '-' else w[3] if w[3] != '-' else None, [], w[4] == '1', w[3] if w[3] != '-' else None]
            if w[3] != '-': bios.add(w[3])
        elif int(w[1], 16) and not int(w[3], 16) & (1 << 27 | 1 << 28 | 1 << 25): cur[1].append(int(w[1], 16))
    return {k: v for k, v in out.items() if k not in bios} | {b: [None, [], False] for b in bios}, bios
cores = {'mame2000': dat(L + 'libretro-mame2000/metadata/MAME 0.37b5 XML.dat'), 'mame2003': dat(L + 'libretro-mame2003/metadata/mame2003.xml'),
         'mame2003_plus': dat(L + 'libretro-mame2003_plus/metadata/mame2003-plus.xml'), 'fbneo': dat(L + 'libretro-fbneo/dats/FinalBurn Neo (ClrMame Pro XML, Arcade only).dat')}
bad = set(re.findall(r'^([a-z0-9_]{2,8})\b', open(L + 'libretro-mame2000/metadata/MAME 2000 Not-Working Gamelist.txt', errors='replace').read(), re.M)) if os.path.exists(L + 'libretro-mame2000/metadata/MAME 2000 Not-Working Gamelist.txt') else set()
for g in bad & cores['mame2000'][0].keys(): cores['mame2000'][0][g][2] = False
src = L + 'libretro-mame2003_midway/src/drivers/'
mw = {n for f in os.listdir(src) if f.endswith('.c') for n in re.findall(r'^GAMEX?C?\( *[0-9?]+ *, *([a-z0-9_]+)', open(src + f, errors='replace').read(), re.M)}
cores['mame2003_midway'] = ({g: v for g, v in cores['mame2003'][0].items() if g in mw}, set())
for c in ('fbalpha2012', 'fbalpha2012.stock', 'fbalpha2012_cps1', 'fbalpha2012_cps2', 'fbalpha2012_cps3', 'fbalpha2012_neogeo'): cores[c] = fba(D + c + '.roms')
for b in ('neogeo',):       # MAME's lists do not mark these as BIOS sets everywhere
    for c in cores:
        if b in cores[c][0]: cores[c][1].add(b)
strs = bytearray(); so = {}; roms = bytearray(); ro = {}; tab = []
def s(x):
    if x not in so: so[x] = len(strs); strs.extend(x.encode() + b'\0')
    return so[x]
for c, (g, bios) in sorted(cores.items()):
    names = sorted(g, key=lambda x: x.encode()); ix = {n: i for i, n in enumerate(names)}; rec = []
    for n in names:
        v = g[n]; par = v[0]; b = v[3] if len(v) > 3 else None; seen = {n}; p = par
        while p and p in g and p not in seen:                       # the BIOS set at the end of the chain
            if p in bios: b = p
            seen.add(p); p = g[p][0]
        if par in bios or par not in ix: par = None
        if b == n or b not in ix: b = None
        skip = set(g[b][1]) if b and c.startswith('fb') else set()  # MAME needs its exact BIOS files; the FB cores take what neogeo.zip has
        r = struct.pack('<%dI' % len(x := sorted(set(v[1]) - skip)), *x)
        if r not in ro: ro[r] = len(roms) // 4; roms.extend(r)
        rec.append((s(n), ro[r], len(x), (1 if v[2] else 0) | (2 if n in bios else 0), ix[par] if par else -1, ix[b] if b else -1))
    tab.append((c, rec))
n = 16 + 32 * len(tab); head = b''; body = b''
for c, rec in tab:
    head += struct.pack('<24sII', c.encode(), len(rec), n + len(body)); body += b''.join(struct.pack('<IIHHii', *r) for r in rec)
rb = n + len(body); sb = rb + len(roms)
open(sys.argv[1], 'wb').write(b'ESCO' + struct.pack('<III', len(tab), rb, sb) + head + body + roms + strs)
for c, r in tab: print('%-20s %5d games' % (c, len(r)))
print(os.path.getsize(sys.argv[1]), 'bytes')
