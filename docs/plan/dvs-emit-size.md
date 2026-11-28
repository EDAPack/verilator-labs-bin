# Constraint data in the generated code: dvs vs SMT

Measured 2026-11-28 with `packages/verilator` at `7ce82b56b` (labs/2026-01, dvs-integ merged).
Scripts and per-test data are in `dvs-emit-size/` (`run.sh`, `measure.py`, `rows.json`).

## Method

- Verilated (`--cc --timing`, no C++ build) every `t_dvs_*`, `t_randomize*`, `t_constraint*`,
  `t_std_randomize*`, `t_rand*` test with `--solver-dvs` and with `--solver-smt`.
  141 tests verilate with both back-ends, so they are compared.
- **SMT**: measured the SMT-LIB string passed to each `hard()`/`soft()`, and the full source of
  every `VlRandomizer` call (`hard`, `soft`, `write_var`, `update_var`, `next`, ...).
- **dvs**: measured the problem image passed to each `VL_DVS_*` call, both its size in bytes and
  its source text in `__ConstPool`. The two side arrays (widths, plus location and source
  strings) and the `VL_DVS_*` calls themselves are counted separately.

## Results (141 tests)

| What | SMT | dvs |
|---|---:|---:|
| Constraint payload, binary (`.rodata`) | 101 KB of SMT-LIB text | **348 KB** image |
| Constraint payload, source text | ~101 KB (string literals) | **1,770 KB** (hex array) |
| Code that hands it to the runtime | 638 KB of `VlRandomizer` calls | 118 KB of `VL_DVS_*` calls + 41 KB side arrays |
| All generated `.cpp`/`.h` | 12.60 MB | 13.82 MB (+9.6%) |

- **Binary:** the image is about 3× the size of the SMT-LIB text that says the same thing
  (median 2.96× over the 30 tests with more than 500 bytes of SMT-LIB). The smallest image is
  220 bytes.
- **Source:** each image byte is written as `0x44U, ` (about 5 characters), so the image is
  about 17× the SMT text in source. dvs does save code: it has no `write_var`/`hard` call
  sequences, about 480 KB less than SMT. But the hex arrays more than cancel that saving, so the
  total generated source is larger with dvs.

Largest cases:

| Test | SMT-LIB bytes | Image bytes | Image source bytes |
|---|---:|---:|---:|
| t_constraint_array_index_simple | 23,670 | 47,212 | 232,127 |
| t_dvs_foreach | 4,687 | 36,936 | 179,526 |
| t_constraint_array_index | 9,758 | 28,208 | 140,264 |
| t_dvs_global | 4,201 | 21,004 | 111,290 |
| t_dvs_array | 8,140 | 19,628 | 95,830 |

`t_dvs_foreach` (8× SMT) and `t_dvs_global` (5×) stand out. They are worth looking at before any
redesign, in case something is duplicated per element or per part.

### Why the image is big

The image is dv-solve's in-memory `dvs_problem_t` pool, copied verbatim (`dvs_problem.h`). Its
nodes are fixed-layout and aligned for direct use. For example, an `ExprConst` is 24 bytes to
hold `10`, with 8 bytes of padding, and `ExprExtend` carries two 32-bit widths. On top of that
come the header, the variable table and the constraint table. That layout is what makes zero
parsing at runtime possible, but it is not a compact way to transmit a problem.

## Readability

Same site, `x > 10; x < 20;` on `bit [7:0] x` (`t_dvs_class_basic.v:15-16`):

SMT, in `__VnoInFunc_c_setup_constraint`:
```cpp
this->__PVT__constraint.hard("(__Vbv (bvugt ((_ zero_extend 24) x) #x0000000a))"s,
                             {"x"}, "test_regress/t/t_dvs_class_basic.v", 0x0000000fU, "    x > 10;");
```

dvs: 380 bytes, emitted as 2,027 characters in `__ConstPool__0__Slow.cpp`:
```cpp
extern VL_CONSTINIT_CXX20 const ::VlUnpacked<::CData/*7:0*/, 380> ..._CONSARRAY_0{{
    0x44U, 0x56U, 0x53U, 0x50U, 5U, 0U, 0U, 0U,
    1U, 0U, 0U, 0U, 2U, 0U, 0U, 0U,
    ...
```
followed by `VL_DVS_SOLVE(CONSARRAY_0, CONSARRAY_1, CONSARRAY_2, this->__PVT__x)`.

The SMT form can be read, and grepped for a variable, without tools. The dvs form cannot: you
can't tell from the generated code what Verilator asked the solver, and a bug report that quotes
it says nothing. The source strings (`"x > 10;"`) in the side array are the only readable part.

dv-solve has no round-trippable text form today. `dvs_expr_dump()` (`dvs_validate.c:754`) is a
one-line s-expression for diagnostics only. It is internal and needs a solving context.

## Decision (2026-11-28): emit a text form, build the image once at runtime

The alternatives were byte arrays, struct aggregates and byte macros. All three put dv-solve's
binary layout into the generated code, and upstream reviewers are likely to push back on large
arrays of byte literals. The text form looks like what the SMT path emits today. It is about the
same size, it reads and diffs cleanly in golden tests, and it doubles as a bug-report and replay
format.

### Flow

```
verilate time                                   runtime (first call of a site)
-------------                                   ------------------------------
V3SolverDvsBuild ─builder─▶ image ─validate─▶   VL_DVS_SOLVE(text, ...)
                              │                    └─ cache miss: dvs_problem_parse_text()
                              ├─ dvs_problem_write_text(image, names) ─▶ text          ─▶ image ─▶ handle
                              └─ parse text back, compare dvs_problem_fingerprint()
                                 (mismatch = internal error)            later calls: cache hit
```

- **Verilate time.** Verilator keeps building with the builder and validating the image. So
  unsupported constructs remain compile errors (D2 is unchanged), and the build code in
  `V3SolverDvsBuild.cpp` stays as it is. Only the step that writes the image out changes:
  `newPoolArrayp(flp, 8, image)` becomes a string constant holding the printed text.
- **Round trip at verilate time.** Verilator links libdvs already. Parsing its own text and
  comparing fingerprints proves that the runtime will build exactly the image that was
  validated. No runtime check is needed beyond what exists today.
- **Runtime.** `verilated_solver_dvs.cpp` already caches the handle by image address. Keying
  it by the text's address means one parse per site per run. Per-call cost doesn't change.
- **The side arrays.**
  - Variable widths and signedness are in the text's `var` lines, so the width array can go.
    Verilator still needs to pass the variable references themselves.
  - Constraint locations and source text move into the text (`@15 "x > 10;"`, see
    Locations), so the strings array can go too. That only holds if diagnostics can
    read them from the parsed problem; otherwise keep the array.
- **Ownership.** dv-solve owns the grammar, the writer and the parser, and versions the grammar
  (`(dvs 1 ...)`). The parser drives the public builder API, not the image layout. So a change
  to the image format needs no grammar change and no change to generated code.
- **Names.** The image has no variable names (`VarSpec` holds an id only). The writer takes an
  optional name table, which Verilator supplies from its argument list. Without names it
  prints `v0`, `v1`, ... and the parser accepts both.

### Grammar draft (v1)

The text is S-expressions with SV-flavoured names. Verilator builds EXPLICIT problems
(`dvs_builder_set_explicit`), so:
- every constant is sized and has a signedness,
- every operator works at one width and signedness, and
- every extend or cast is spelled out.

To keep that readable, a typed operator names its signedness, and the width comes from its
operands.

```
problem   := "(dvs" VERSION flags? file? decl* item* ")"
flags     := "(flags" ("explicit" | "part" | ("slots" N))* ")"

decl      := "(var"   NAME TYPE kind? order? bounds? ")"                ; VarSpec
           | "(array" NAME TYPE kind? order? "size_random"? slot? ")"   ; ArraySpec
           | "(export" NAME ")" | "(import" NAME EXPORT_INDEX path ")"
TYPE      := "u"W | "s"W                  ; u8 = bit [7:0], s32 = int
kind      := "rand" | "randc" | "state"   ; default rand
order     := "(order" N ")"               ; solve...before stage
bounds    := "(bounds" INT INT ")"

item      := "(hard" expr loc? SRC? ")"
           | "(soft" expr ("(pri" N ")")? loc? SRC? ")"
           | "(dist" NAME entry+ guard? ")"
           | "(unique" (NAME | "(elems" NAME ")")+ ")"
           | "(foreach" NAME LEVEL item* ")"          ; ForeachSpec, nests via parent
           | "(source" NAME+ ")"
loc       := "@" LINE | "@" FILEID ":" LINE    ; @15 = file 0; @1:30 = the second file
file      := "(file" STRING+ LINE ")"           ; the site's files (0 = its own) and its line

expr      := NAME | LIT
           | "(" binop expr expr ")" | "(" unop expr ")"
           | "(?" expr expr expr ")"                          ; ITE
           | "(inside" expr range+ ")"                        ; IN_RANGE / IN_SET / IN_RANGES
           | "(zext" W expr ")" | "(sext" W expr ")"          ; EXTEND
           | "(cast" TYPE expr ")"                            ; SV_CAST / CAST
           | "([:]" expr HI LO ")" | "({}" expr+ ")"          ; EXTRACT / CONCAT
           | "(sum" expr+ ")" | "($countones" expr ")" | "($clog2" expr ")"
           | "([]" NAME expr ")"                              ; ARRAY_SELECT / ELEM
           | "(.size" NAME ")" | "(idx" LEVEL ")"             ; ARRAY_SIZE / LOOP_INDEX
           | "(reduce" binop NAME expr ")"                    ; REDUCE (sum/and/or/xor with)
LIT       := W "'" ("d"|"h"|"b"|"sd"|"sh") DIGITS            ; 8'd10, 32'sd-3, 128'h...
range     := LIT | "[" expr expr "]"
binop     := + - * / % & | ^ << >> >>> == != && ||
           | <u <=u >u >=u <s <=s >s >=s /u %u /s %s mods >>l   ; typed (DVS_BIN_ULT..LSHR)
unop      := - ! ~
```

Mapping to the node kinds is one-to-one: `EXPR_CONST` / `EXPR_CONST_WIDE` → `LIT`, and so on
for every kind in `ExprKind` (`dvs_problem.h:17-43`) and every record type.

Example (`t_dvs_class_basic.v`, class `Packet`):

```cpp
// VL_DVS_SOLVE(Vt_..._dvs_site_0, this->__PVT__x)
static const char Vt_..._dvs_site_0[] = R"dvs((dvs 1 (flags explicit)
  (file "test_regress/t/t_dvs_class_basic.v" 14)
  (var x u8)
  (hard (>u (zext 32 x) 32'd10) @15 "x > 10;")
  (hard (<u (zext 32 x) 32'd20) @16 "x < 20;"))
)dvs";
```

That is about 190 characters, against 2,027 for today's hex array and about 230 for the SMT
`hard()` calls of the same site.

### Locations

Locations take up more of today's side arrays than the source text does. Over the 141 tests
there are 1,703 `"path:line"` strings averaging 41 bytes (70 KB), against 51 KB of source
text, and they name only 109 distinct files. Every constraint repeats its file's full path. Real
testbenches usually pass long absolute paths, so the share is larger there.

- **A file table per site.** `(file PATH... LINE)` lists the site's files, its own file first,
  and gives the site's line. A location is then `@LINE` in file 0 (3–5 characters), or
  `@FILEID:LINE` in another. Several files are common, not rare:
  - a class's constraints inherited from a base class in another file (UVM: the base sequence
    item in one package file, the derived one in another);
  - `randomize() with {...}` in a sequence file, against a class declared elsewhere;
  - out-of-class (`extern`) constraint blocks and `` `include ``d constraint files.

  The cost is one path per distinct file per site. That saves about 90% of the location bytes
  here (70 KB down to about 7 KB plus the site paths).
- **Optionally, one file table per model.** Verilator emits the distinct paths once, for
  example in `__Syms`, and a site's table holds indices (`(file (3 7) 14)`). That only saves
  the per-site paths, so do it if large testbenches show it matters.
- **Line deltas are not worth it.** `@LINE` is already short, and absolute lines stay greppable.
- **Source text is data, not a comment.** The unsat-core report prints it, so it stays in the
  form (`"x > 10;"`, trimmed of leading whitespace; the SMT path currently passes
  `"    x > 10;"`). An option to leave it out (location only) could come later if it turns out
  to matter.

### Open points

- **Parse cost.** Measure it on `t_constraint_array_index_simple` (47 KB image), and on a large
  riscv-dv site, before switching. Even at 1 µs per node it is microseconds once per site, but
  it should be measured.
- **Golden tests.** The `t_dvs_*` tests could check the emitted text, which gives reviewers
  readable diffs. Decide whether that is worth the maintenance.
- **Normalising.** The writer prints from the image, so `x > 10` and `10 < x` produce
  different text. That is fine: the text says what was built, not what the user wrote. The
  `;` comment keeps the user's source.
- **Implicit `zext`.** It could be left out and inferred from operand widths. That would make
  the text smaller and closer to SV. Keep it explicit in v1, and decide once real output can be
  read.
- **Escaping.** `)dvs"` can never appear in the text, and names are SV identifiers (escaped
  identifiers printed as `|...|`).

## Other options considered

1. **Byte macros with an enum of offsets.** `DVS_BIN(DVS_LT, x_, k10)` expands to the node's
   bytes, and the offsets are computed by the compiler. The runtime parses nothing, but the
   generated code depends on the image layout, and after expansion it is still a byte array.
   Kept as a fallback if the parse cost turns out to matter.
2. **A per-site struct aggregate of the nodes, filled with named-constant macros.** It is
   readable and needs no parsing, but has the same layout coupling. It also needs a struct type
   for every variable-length node shape.
3. **Nested `constexpr` calls** (`hard(lt(var(0), lit(10)))`). These need a newer C++ standard
   than plain verilated code. The result size is unknown until evaluated, and large problems
   hit constexpr evaluation limits.
4. **The image as a string literal** (`"DVSP\x05..."`). It cuts the source by about a third, but
   is no more readable.
5. **A comment with the text form above today's byte array.** It makes the source larger still.

## Next steps

1. Check whether `t_dvs_foreach` and `t_dvs_global` really have 5–8× images, or whether
   something is duplicated.
2. **dv-solve:**
   - Write the grammar into `docs/` (from this draft).
   - Add `dvs_problem_write_text()` with a name table.
   - Add `dvs_problem_parse_text()` driving the builder.
   - Add a round-trip test (write → parse → fingerprint) for every node kind and record type,
     plus a fuzz test over the existing benches.
   - Coordinate with the other session working in `packages/dv-solve` before starting.
3. **Measure the parse cost** on the largest cases.
4. **Verilator:**
   - Emit the text in place of the image and side arrays, with the round-trip check at
     verilate time.
   - Key the runtime cache by text address and parse on a miss.
5. **Re-run `dvs-emit-size/`** to compare source bytes, binary bytes, and verilate and C++
   compile time.
