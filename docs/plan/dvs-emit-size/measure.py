"""Compare constraint data emitted by --solver-dvs and --solver-smt."""
import glob, os, re, sys, json
S = os.environ.get("S") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "work")
ok = {}
for l in open(f"{S}/rc.txt"):
    n, s, rc = l.split(); ok.setdefault(n, {})[s] = rc == "0"

def files(d): return [f for f in glob.glob(f"{d}/*") if f.endswith((".cpp", ".h"))]
def text(d): return {f: open(f, errors="replace").read() for f in files(d)}

def stmts(src, pat):
    """Full text of each statement starting at pat, up to the ';' that ends it."""
    out = []
    for m in re.finditer(pat, src):
        i = m.start(); depth = 0; q = False; j = i
        while j < len(src):
            c = src[j]
            if q:
                if c == "\\": j += 1
                elif c == '"': q = False
            elif c == '"': q = True
            elif c in "([{": depth += 1
            elif c in ")]}": depth -= 1
            elif c == ";" and depth == 0: break
            j += 1
        out.append(src[i:j + 1])
    return out

def lit(s):
    m = re.search(r'"((?:[^"\\]|\\.)*)"s', s); return m.group(1) if m else ""

rows = []
for n, r in sorted(ok.items()):
    if not (r.get("dvs") and r.get("smt")): continue
    sm, dv = text(f"{S}/out/{n}_smt"), text(f"{S}/out/{n}_dvs")
    smt_all = "".join(sm.values()); dvs_all = "".join(dv.values())
    # SMT: every constraint.* API statement; the SMT-LIB expressions alone
    calls = stmts(smt_all, r"[\w>.-]+\.(hard|soft|write_var|update_var|next|next_check_only|clear_arr_table|clear_var_disabled|disable_soft|mark_var_static|pin_var|rand_unique|record_arr_table|record_struct_arr|set_randmode|set_static_randmode|set_var_disabled|update_arr_table|update_struct_arr|write_var_dynamic)\(")
    hs = stmts(smt_all, r"[\w>.-]+\.(hard|soft)\(\"")
    smt_expr = sum(len(lit(c)) for c in hs)
    smt_calls = sum(len(c) for c in calls)
    # DVS: pool arrays referenced by VL_DVS_* calls
    pool = "".join(v for k, v in dv.items() if "ConstPool" in k)
    arrs = {m.group(2): m for m in re.finditer(r"VlUnpacked<::(\w+)[^>]*?, (\d+)> \w+__ConstPool__(CONSARRAY_\d+)\{\{", pool)}
    defs = {}
    for m in re.finditer(r"(extern [^\n]*VlUnpacked<::(\w+)(?:/\*[^*]*\*/)?, (\d+)> \w+__ConstPool__(CONSARRAY_\d+)\{\{.*?\}\};)", pool, re.S):
        defs[m.group(4)] = (m.group(2), int(m.group(3)), m.group(1))
    dcalls = stmts(dvs_all, r"\bVL_DVS_[A-Z_]+\(")
    img_bin = img_src = info_src = 0; seen = set()
    # Text form: the string literals passed to VL_DVS_* calls
    txt_bin = txt_src = 0
    for c in dcalls:
        for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', c):
            txt_src += len(m.group(0)); txt_bin += len(m.group(1).encode().decode("unicode_escape"))
    for c in dcalls:
        refs = re.findall(r"__ConstPool__(CONSARRAY_\d+)", c)
        for k, ref in enumerate(refs):
            if ref in seen or ref not in defs: continue
            seen.add(ref); ty, cnt, body = defs[ref]
            if ty == "CData" and k == 0: img_bin += cnt; img_src += len(body)
            else: info_src += len(body)
    rows.append(dict(test=n, smt_expr=smt_expr, smt_calls=smt_calls, n_hard=len(hs),
                     dvs_img_bin=img_bin, dvs_img_src=img_src, dvs_info_src=info_src,
                     dvs_txt_bin=txt_bin, dvs_txt_src=txt_src,
                     dvs_call_src=sum(len(c) for c in dcalls),
                     smt_total=len(smt_all), dvs_total=len(dvs_all)))
json.dump(rows, open(f"{S}/rows.json", "w"), indent=1)
T = lambda k: sum(r[k] for r in rows)
print(f"tests verilated by both: {len(rows)}")
for k in rows[0]:
    if k != "test": print(f"  {k:14s} {T(k):>10,d}")
rows.sort(key=lambda r: -r["dvs_img_bin"])
print("\nlargest images: test  n_hard  smt_expr  smt_calls | img_bin img_src info_src  | total smt dvs")
for r in rows[:15]:
    print(f"  {r['test']:40s} {r['n_hard']:4d} {r['smt_expr']:7d} {r['smt_calls']:8d} | {r['dvs_img_bin']:7d} {r['dvs_img_src']:7d} {r['dvs_info_src']:7d} | {r['smt_total']:8d} {r['dvs_total']:8d}")
