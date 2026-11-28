#!/usr/bin/env python3
"""Tabulate runs/all/<bench>.<eng>.log: per call us, #bitblast answers, escalations, min entropy, invalid."""
import re, sys, glob, os
D = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), 'runs/all')
def parse(f):
    if not os.path.exists(f): return None
    s = open(f).read()
    r = {}
    m = re.search(r'captured (\d+) problems \((\d+) answered on bitblast', s); r['n'], r['bb'] = (int(m[1]), int(m[2])) if m else (0, 0)
    m = re.search(r'^api-cache\s+per call\s+([\d.]+) us', s, re.M); r['us'] = float(m[1]) if m else None
    m = re.search(r'(\d+) CDCL answers escalated to bitblast, (\d+) bitblast failures, (\d+) unsolved', s); r['esc'], r['bbf'], r['uns'] = (int(m[1]), int(m[2]), int(m[3])) if m else (0, 0, 0)
    m = re.search(r'quality \d+ models: \d+ checked, (\d+) invalid.*min entropy ([\d.\-]+)', s); r['inv'], r['ent'] = (int(m[1]), m[2]) if m else (None, None)
    return r
rows = []
for f in sorted(glob.glob(D + '/*.auto.log')):
    b = os.path.basename(f)[:-9]
    a, c = parse(f), parse(D + '/' + b + '.cdcl.log')
    rows.append((b, a, c))
def fmt(r):
    if not r or r['us'] is None: return 'n/a | | | '
    eng = 'bb' if r['bb'] == r['n'] and r['n'] else ('cdcl' if r['bb'] == 0 else 'mix %d/%d' % (r['bb'], r['n']))
    extra = (' esc=%d' % r['esc'] if r['esc'] else '') + (' fail=%d' % (r['bbf'] + r['uns']) if r['bbf'] + r['uns'] else '') + (' INV=%d' % r['inv'] if r['inv'] else '')
    return '%s%s | %.1f | %s' % (eng, extra, r['us'], r['ent'])
print('| bench | default engine | default us | default min-ent | cdcl engine | cdcl us | cdcl min-ent | cdcl/default |')
print('|---|---|---:|---:|---|---:|---:|---:|')
for b, a, c in rows:
    ratio = '%.2f' % (c['us'] / a['us']) if a and c and a['us'] and c['us'] else ''
    print('| %s | %s | %s | %s |' % (b, fmt(a), fmt(c), ratio))
