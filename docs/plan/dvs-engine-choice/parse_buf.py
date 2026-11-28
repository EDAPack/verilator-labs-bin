#!/usr/bin/env python3
"""Tabulate runs/buf/<bench>.<auto|cdcl|bitblast>.log (handle path, --no-lift)."""
import re, sys, glob, os, collections
D = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'runs/buf')
def parse(f):
    if not os.path.exists(f): return None
    s = open(f).read(); r = {}
    m = re.search(r'^buffer\s+(\d+) calls on (\d+) handles \((\d+) on bitblast.*?(\d+) errors', s, re.M)
    r['n'], r['h'], r['bb'], r['err'] = (int(m[1]), int(m[2]), int(m[3]), int(m[4])) if m else (0, 0, 0, 0)
    m = re.search(r'^buffer\s+per call\s+([\d.]+) us', s, re.M); r['us'] = float(m[1]) if m else None
    m = re.search(r'quality \d+ models: \d+ checked, (\d+) invalid.*?(\d+) stuck.*min entropy ([\d.\-]+)', s)
    r['inv'], r['stuck'], r['ent'] = (int(m[1]), int(m[2]), m[3]) if m else (None, None, None)
    why = collections.Counter(re.findall(r'dvs-route: (\S+ \([^)]*\))', s))
    r['why'] = ', '.join(sorted({w for w in why if 'default' not in w or len(why) == 1}))
    return r
def cell(r):
    if not r or r['us'] is None: return 'TIMEOUT/err | |'
    eng = 'bb' if r['bb'] == r['n'] and r['n'] else ('cdcl' if r['bb'] == 0 else 'mix %d/%d' % (r['bb'], r['n']))
    x = (' err=%d' % r['err'] if r['err'] else '') + (' stuck=%d' % r['stuck'] if r['stuck'] else '') + (' INV=%d' % r['inv'] if r['inv'] else '')
    return '%s%s | %.1f | %s' % (eng, x, r['us'], r['ent'])
print('| bench | AUTO engine | AUTO us | AUTO min-ent | cdcl us | cdcl min-ent | bitblast us | bb min-ent | AUTO route reasons |')
print('|---|---|---:|---:|---:|---:|---:|---:|---|')
for f in sorted(glob.glob(D + '/*.auto.log')):
    b = os.path.basename(f)[:-9]
    a, c, bb = (parse('%s/%s.%s.log' % (D, b, e)) for e in ('auto', 'cdcl', 'bitblast'))
    def two(r): 
        if not r or r['us'] is None: return 'TIMEOUT/err |'
        return '%.1f%s | %s' % (r['us'], ' stuck=%d' % r['stuck'] if r['stuck'] else '', r['ent'])
    print('| %s | %s | %s | %s | %s |' % (b, cell(a), two(c), two(bb), a['why'] if a else ''))
