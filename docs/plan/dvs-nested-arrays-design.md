# Design: nested dynamic arrays and per-element solve order in `--solver-dvs`

Status: design only, not implemented. Date: 2026-11-28.
Covers GAP-17 (nested dynamic arrays, multi-dimensional `foreach`) and GAP-18 (per-element
`solve before` in a dynamic `foreach`) from `docs/plan/dvs-default-triage.md`. It is written to
sit next to `docs/plan/dvs-shared-arrays-design.md` (option A, agreed), and section 6 says how
the two fit together.

Source references (line numbers as of today, which have drifted from the triage):
- Verilator `build/dvs-fix`: `Check` = `src/V3SolverDvsCheck.cpp`, `Build` =
  `src/V3SolverDvsBuild.cpp`, `rt.h`/`rt.cpp` = `include/verilated_solver_dvs.{h,cpp}`.
- dv-solve `packages/dv-solve/src/c` (branch `labs-randc-fixes`).

## 1. How it works today

### Arrays
- dv-solve: an `ArraySpec` is a 1-D array of scalars, `elem_width` 1..64, with one
  `order` stage for all its elements, `size_random`, and `slot` (dvs_problem.h:428-443). Its
  size is given on each call. `dvs_tmpl` expands the template for each set of sizes and caches
  4 expansions (dvs_tmpl.c:1-35, `expand` at 1088). An `EXPR_ELEM` whose index folds to a
  constant becomes that element's variable. Any other index becomes an ITE choice over all
  the elements (`xp_elem`, dvs_tmpl.c:649-692). `fold()` (dvs_tmpl.c:204) folds constants,
  sizes and loop indices only. It does not fold STATE values.
- Verilator: a rand dynamic array or queue of scalars is one problem array. One of unpacked
  structs is one problem array per rand member (`randArrayId`, Build:632-660). An
  associative array of leaves (fixed arrays, assoc arrays or structs under an assoc array,
  `dvsAssocLeaves`, Build:2910) is already **flattened**: one problem array of its leaves in
  key order (`VlDvsLeaves`, `VlDvsFlat`, rt.h:357-401), plus a STATE array of ordinals
  (`VlDvsOrdinals`, rt.h:403-430). A read `a[k1][k2]` is a reduction over the leaves that
  matches an ordinal computed before the call (`vlDvsOrdinal`, rt.h:304; Build:1460-1495). Its
  size is never random.
- A dynamic array or queue whose elements are dynamic arrays or queues is refused by
  `dvsRandVarUnsupported` (Build:2832-2895). The element type is not integral, so the message
  is "random variable of type 'int$[]'" (Build:2890).
- Runtime: the single-site path reads the sizes, calls `dvs_randomize_sizes`, reads each
  array at its new size into a packed buffer, calls `dvs_randomize_arrays`, and writes back
  (rt.cpp:211-237). The parts path does the same through `dvs_randomize_parts_sizes` and
  `dvs_randomize_parts` (rt.cpp:439-467).

### foreach
- dv-solve: a `ForeachSpec` iterates one array at one loop level. Nested foreachs name their
  parent (dvs_problem.h:445-463), and `expand_foreach` instantiates the body for each element
  (dvs_tmpl.c:1069-1085). The inner foreach iterates a *fixed* array id. There is no way to
  iterate "the row of the outer element".
- Verilator: a foreach over a dynamic array or queue has exactly one loop variable
  (Check:722-733, "'foreach' over more than one dimension of ..."). Fixed dimensions are
  unrolled at Verilator time (`addForeach`, Build:2292-2311). Dynamic ones become a dv-solve
  foreach (`addDynForeach`, Build:2312).

### solve before
- dv-solve: a stage per variable (`dvs_builder_set_var_order`, dvs_writer.h:181-193) or per
  whole array (`dvs_builder_set_array_order`, dvs_writer.h:372-376). Expansion copies the
  array's stage to every element variable (dvs_tmpl.c:1123-1129). The engine itself already
  works per variable, so the expanded problem could hold a different stage per element.
- Verilator: the stage numbers are computed at Verilator time. `beforeIds` maps an item to
  problem ids: a dynamic array or a struct member of its elements is the **whole array**
  (Build:2357-2376), and so `cfg[f(i)].a` and `cfg[g(i)].a` are the same id. Edges are
  collected at Build:2271-2288. `addSolveOrder` (Build:2377-2417) assigns longest-path stages
  (at most `DVS_MAX_STAGE` = 255, Build:195) and reports "circular 'solve before' ordering"
  (Build:2416) for the self-edge `a before a`.
- `solve b before a[i]` (a scalar before an array) already works as "b before all of a",
  which is a stronger order than written. t_constraint_foreach class H relies on this today.

## 2. Requirements from the tests

**t_constraint_dyn_queue_basic** (GAP-17). Sizes are set by the constructor and never
constrained. The test checks values only.
- `queue[$][$]`, `queue_dyn[$][]`, `dyn_queue[][$]`, `unp_queue[3][$]`: 2-D `foreach (x[i, j])`
  with `x[i][j] == f(i, j)` (lines 25, 37, 41, 45). Rows have different lengths (`'{1,2}`,
  `'{3,4,5}`, `'{6}`).
- `dyn[][]`: element constraints at constant indices `dyn[1][1] > 50`, `dyn[0][2] inside {...}`
  (lines 28-34).
- `queue_unp[$][3]`, empty and unconstrained. `array_w[3][2]` is a fixed 2-D array, which
  already works.

**t_randomize_queue_size** (GAP-17). `rand int q2[$][$]` with only `q2.size() == 10` (line
32). This is a random **outer** size, with new rows empty. No inner element or size
constraint.

**t_randomize_with_dyn_arr_multi_dyn** (GAP-17). Inline `with {x == arr[1][1];}`:
- `Cls`: `arr` is not rand, so the read is a STATE read before the call. It should already work.
- `Cls2`, `Cls3`: `b.arr` is `rand int arr[][]` with sizes {0, 2}. The test checks
  `b.x == b.arr[1][1]`, so both are random and solved together. One constant-index element
  read. No foreach, no size constraint.

**t_constraint_foreach** (GAP-18, also GAP-9):
- E: `foreach (cfg[i]) { solve cfg[(i/2)*2].a before cfg[(i/2)*2+1].a; cfg[..+1].a != cfg[..].a; }`
  over a dynamic array of structs (size 10). The test checks only `!=` and that values vary.
  The order changes the distribution only (IEEE 1800-2023 18.5.10), so no check observes it.
- F: `cfg[i].subcfg[0].d[0] != b` with `solve b before cfg[i].subcfg[0].d`. `subcfg` is a
  **dynamic array inside the struct elements** of a dynamic array, which is a nested array and
  so in GAP-17 territory. `subcfg` is not declared `rand`, but `check_rand` expects `d` to vary.
- G, H: a scalar before array elements. They work with the whole-array order and need to keep
  working. G's `check_rand_min_count` (a == 0 at least 14 times in 100) depends on `b` being
  solved first.

Not required by any test: random **inner** sizes (`q[i].size() == ...`). The SMT back-end
treats an inner size as state with CONSTRAINTIGN (t_randomize_method_types_unsup.out:1), so
parity does not need them. No test needs `solve before` on elements of a nested array, or
nested arrays of another object.

## 3. GAP-17 options

### A. Flatten in Verilator: a leaves array plus STATE shape arrays (no library change)
Generalize the assoc-leaves model to dynamic outer dimensions. A rand variable with dynamic
(or mixed dynamic and fixed) dimensions over scalars or structs becomes a group of problem
arrays:
- `L` (one per rand struct member): the leaves in row-major order, RAND.
- `N`: one element per outer index, the row's leaf count, STATE. `N`'s size is the outer
  size, and it carries `size_random` when `q.size()` is constrained.
- `S`: row start offsets, STATE.
- `R` and `C`: per leaf, its row and column index, STATE. With more than two dimensions there
  is one index array per dimension.

Lowering:
- `foreach (q[i, j])` becomes a dv-solve foreach over `L`, with `i` mapped to `R[k]` and `j` to
  `C[k]`.
- `foreach (q[i])` becomes a foreach over `N`. `q[i].size()` is `N[i]`. `q.size()` is the size
  of `N`.
- `q[c1][c2]`, or `q[i][c]` inside a foreach, is `L[S[c1]+c2]` under `c2 < N[c1]`, and
  out of range it is 0 (7.4.6). The index reads STATE values, so `xp_elem` builds an ITE
  choice over the row's leaves (O(row) per read).
- Runtime: a `VlDvsNested` accessor in rt.h, like `VlDvsLeaves`, gives the group's
  read/write. A random outer size needs one runtime step: after `dvs_randomize_sizes`, the
  sizes of `L`, `R`, `C` and `S` are recomputed from the new outer size (rows dropped, new
  rows empty) before the arrays are read (rt.cpp:216-224, and the same in the parts path). On
  write-back, the outer container is resized first and the leaves are written in place.

Covers all three GAP-17 tests and F's nested struct member. It does not cover random inner
sizes, which stay refused ("size of an element of a nested array"). No format change. The cost
is O(n) ITE selects for non-loop indices, and nested arrays cannot take an element-level
`solve before` (section 4, option B).

### B. A true array-of-arrays type in dv-solve
`ArraySpec.parent`: a child array has one sub-array per element of its parent. The ref
carries a sizes vector. `EXPR_ELEM2(array, i, j)` is added, and a foreach can iterate "the
child of the element at level L". The size phase gains a second stage: outer sizes, then
inner sizes, then elements (18.5.8.1 applied per level). The expansion key includes every
row size, and parts assembly maps child arrays.
- Pros: full semantics, including random inner sizes. Element reads fold to variables directly.
  It is a natural place for nested arrays of other objects later.
- Cons: the largest change. It touches the builder, image (v7), tmpl key and expansion,
  sizes problem, parts assembly, capture, and the runtime ref ABI. No test needs what it adds
  over A. Library 7-10 days plus Verilator 4-5 days.

### C. A plus "shape arrays" in dv-solve (small library add-on)
`dvs_builder_set_array_shape(array_id)`: the values of a STATE array join the expansion key
(like sizes), and `fold()` reads them as constants. `N`, `S`, `R` and `C` from option A are
shape arrays. Then `L[S[i]+j]` folds to one variable per expansion: no ITE chains, and the
element-level `solve before` of section 4 B works on nested arrays too. The cost is one
re-expansion when row lengths change, as it is today when sizes change. Library 1.5-2 days,
in the v7 image.

## 4. GAP-18 options

### A. Per-element stage expressions
`dvs_builder_set_array_order_expr(array, expr)` is an expression of the element index,
folded at expansion. Verilator would have to derive a stage function from arbitrary index
expressions (E: stage = 1 + k % 2). That works only for patterns (affine indices, pairs), and
cycles could not be detected in general. It is a small library change but a fragile Verilator
analysis. Rejected.

### B. Solve-before edges in the problem, resolved after foreach expansion (partial order)
Edges become first-class data. `dvs_builder_add_before(b, lhs, rhs)`: each end is an
`EXPR_VAR`, an `EXPR_ELEM` (index of loop indices, sizes and constants), or a whole array
(`DVS_ARRAY_MEMBER_BIT`, as all-different already uses it, dvs_tmpl.c:513-519). It is allowed
at top level and inside a foreach body (a `BeforeSpec` list in `ForeachSpec` and the problem).
At expansion, each instance folds its ends to element variables (an out-of-range end drops
the edge, duplicates merge). The library then computes longest-path stages over the real
variables, with stage 1 reserved for dist selectors. A cycle among actual elements is a new
`DVS_RANDOMIZE_ORDER_CYCLE` at call time, and more than 255 stages is
`DVS_RANDOMIZE_TOO_LARGE`. Arrays named by element edges are not element-local (`classify`,
dvs_tmpl.c:502). `set_var_order`/`set_array_order` stay as explicit lower bounds.
- Correctness: matches the LRM. The order is defined on the variables actually solved, so E is
  two stages and no false cycle appears.
- Verilator: `beforeIds` returns an element end for `a[idx]` or `cfg[idx].m` inside a dynamic
  foreach (the index through the existing `expr()`), and a whole array elsewhere.
  `addSolveOrder`'s stage computation moves to the library. Verilator keeps a static cycle
  check over whole variables only, to report a certain cycle early. An end whose index reads a
  STATE value (`cfg[i].subcfg[0].d` under GAP-17 A) falls back to the whole array, which is
  today's stronger order for H. With GAP-17 C it resolves exactly.
- Cost: stages are computed per expansion, O(V+E), and cached with it. Many stages mean more
  solver passes.
- Effort: library 3-4 days (spec, builder, image v7, expansion, classify, parts replay,
  capture, tests). Verilator 1.5-2 days.

### C. Verilator only: drop the edges within one array
`solve x[f(i)] before x[g(i)]` is ignored (with a note), and everything else is kept as
today. It passes E, because nothing observes the distribution, and costs half a day. But
the solve order the user wrote is silently not honored. The design rule from the shared-arrays
note (no fallback paths, D2) argues against it. It is only an interim option.

## 5. Recommendation

- **GAP-17: option A now, C when wanted, B deferred** until a test or user needs random
  inner sizes.
- **GAP-18: option B**, in the same v7 image as the array imports.

Steps (V = Verilator only, L = library):
1. **V, GAP-17 A (Build, Check).** Add the nested group (`L`/`N`/`S`/`R`/`C`) next to
   `randArrayId`. Accept nested dynamic arrays in `dvsRandVarUnsupported`. Lower multi-variable
   foreach, `size()`, and constant and loop indices. Lift Check:730 for nested dynamic arrays
   of scalars and structs. Refuse random inner sizes and nested arrays of another object.
   2.5-3 days.
2. **V, GAP-17 A (runtime).** `VlDvsNested` read/write, derived sizes after the size phase in
   both runtime paths, write-back order. 1-1.5 days.
3. **V, tests.** A new `t_dvs_nested_array.v` (2-D foreach, ragged rows, constant indices,
   outer random size with element constraints, struct leaves), and updates to `t_dvs_unsup`.
   This flips t_constraint_dyn_queue_basic, t_randomize_queue_size and
   t_randomize_with_dyn_arr_multi_dyn. 1 day.
4. **L, GAP-18 B.** `BeforeSpec`, `dvs_builder_add_before`, stages at expansion, classify,
   parts replay (through `array_map` from shared-arrays step 1), capture/replay, unit tests
   (E pattern, a cycle among elements, out-of-range ends, a mix with explicit stages,
   parts). 3-4 days.
5. **V, GAP-18 B.** Element ends in `beforeIds`, emit edges, remove the Verilator stage
   computation, and keep the static whole-variable cycle check. Flip t_constraint_foreach if
   its GAP-9 part is done. 1.5-2 days.
6. *(Optional)* **L+V, GAP-17 C**: shape arrays, then switch `N`/`S`/`R`/`C` to them. 2-3 days.

Total: GAP-17 about 5-5.5 days (all Verilator). GAP-18 about 5-6 days (3-4 library). Option
C adds 2-3 days. That is about 2 weeks for both without C.

## 6. Interaction with the shared-arrays design (option A, v7)

- **Format.** GAP-17 A needs no image change. GAP-18 B (and GAP-17 C's shape flag, which
  fits `ArraySpec._p32`) should land in the **same 6 -> 7 bump**: do steps 4 (and 6) on
  `labs-randc-fixes` before the v7 dv-solve tag in shared-arrays step 3, or else it is 7 -> 8.
- **Ordering.** Step 4 builds on shared-arrays step 1 (`array_base` -> `array_map` in
  `dvs_tmpl_assemble`), because `BeforeSpec` ends carry array ids that assembly must remap.
- **Rules carried over.** An import array cannot be in `solve before` (shared design
  section 4.1). In B, an edge end is therefore always the part's own variable or array.
  Stages are computed over the assembled flat problem, so parts stop mixing independently
  numbered stages.
- **Exports.** A nested group is a multi-array export group, like the assoc and struct groups
  of shared-arrays phase 2. The owner chose scalar arrays only for phase 1, so nested arrays
  of another object stay refused.
- **Site parts.** t_randomize_with_dyn_arr_multi_dyn inlines on a class with no slots, so it
  is an ordinary problem and does not depend on the shared-arrays work.

## 7. Open questions for the owner

1. **Random inner sizes.** Refuse them (DVS stops with an error), or match SMT and treat them
   as state with a CONSTRAINTIGN warning? This design proposes refusal, with option B as the
   path if they are needed later.
2. **GAP-17 C.** Do shape arrays now, in v7, so that nested arrays get exact element reads and
   element-level `solve before`? Or wait for a performance or test need?
3. **Stage limit.** A chain such as `solve a[i] before a[i+1]` over 300 elements is over 255
   stages. Should v7 widen `order` to 16 bits, or is it enough to fail with TOO_LARGE?
4. **Interim for GAP-18.** Is option C (drop edges within one array) acceptable as a stopgap
   before B, or is B the only path (D2)?
5. **F's non-rand `subcfg`.** The test expects `cfg[i].subcfg[0].d` to vary although `subcfg`
   is not declared `rand`. Should DVS follow the SMT back-end's reading (random) or the
   member's declaration (state)? This needs checking against SMT behavior before step 1.
6. **Cycle at call time.** A cycle that only appears for some sizes is a runtime failure
   (randomize returns 0 with a message). Is that acceptable, or should Verilator refuse any
   edge within one array that could cycle?

## 8. Owner decisions (2026-11-28)

1. Random inner sizes (`q[i].size() == ...`): match SMT. Treat the inner size as state and
   warn (CONSTRAINTIGN), do not refuse.
2. Shape arrays (GAP-17 option C): deferred. GAP-17 is option A only, no library change.
3. Stage limit: widen `order` to 16 bits in v7.
4. No interim: GAP-18 is option B only (no dropping of same-array edges).
5. F's non-rand `subcfg`: follow the SMT back-end's behaviour (check it first).
6. A cycle that only appears for some sizes is a call-time failure (randomize returns 0
   with a message). Cycles visible at Verilator time are still refused there.

## 9. Implementation status (2026-11-28)

GAP-17 steps 1-3 (option A) implemented in `build/dvs-fix` (uncommitted, on top of GAP-15).
Deviations from section 3 A: no `S` (row starts) array. A read at any indices is an OR
reduction over the leaves matching the per-dimension index arrays (as `assocElem` does), and
the outer size is carried by a separate RAND 1-bit array that is created only when `q.size()`
is constrained, because a STATE array cannot have a random size. Inner sizes are state with
CONSTRAINTIGN (section 8). Steps 4-6 (GAP-18, option C) not started. Class F of
t_constraint_foreach is still refused: its nested array is a dynamic-array member of struct
elements, not nested dimensions (open question 5 also applies).

### GAP-18 (steps 4-5, option B): implementation status (2026-11-28)

Implemented, uncommitted: dv-solve on `labs-randc-fixes` (on top of the GAP-15 changes) and
Verilator in `build/dvs-fix` (on top of GAP-15 and GAP-17).

- **Library API.** `dvs_builder_add_before(b, lhs, rhs)`: each end is an `EXPR_VAR`, an
  `EXPR_ELEM`, or `DVS_ARRAY_MEMBER(id)`. It can be at top level or in the open foreach (a
  `BeforeSpec` list in `ForeachSpec` and in the problem header). `DVS_HAS_SOLVE_BEFORE` and
  `DVS_RANDOMIZE_ORDER_CYCLE` (-4) are new. `set_var_order` and `set_array_order` take a
  `uint16_t`, which is a lower bound when there are edges. Python: `add_before`,
  `set_array_order`, `array_member`, `RANDOMIZE_ORDER_CYCLE`.
- **Format 7.** `VarSpec.order` is u16 at offset 14. `ArraySpec` is reordered: `size_random`
  is at 14 and `order` (u16) at 20. `ForeachSpec` is 48 bytes, and the header is 128 bytes
  with `n_befores` and `befores_head` before `_p32`. This is the same 6 -> 7 bump the
  shared-arrays design uses (noted there). `tests/c/test_image.c` pins 7.
- **Stages.** Each expansion (`dvs_tmpl.c` `expand`) folds each instance's ends to element
  variables. An end out of range drops its edge, and an index that does not fold stands for
  the whole array. A whole array is a join node, so no edges are quadratic. The stages are
  longest paths over the variables (`dvs_before_stages`, Kahn). A cycle gives
  `DVS_RANDOMIZE_ORDER_CYCLE` for that call, and over 65535 stages gives `TOO_LARGE`. The
  stages are cached with the expansion. A problem without arrays computes its stages in
  `dvs_handle_new`, where a cycle refuses the handle. The engine's `var_order` and
  `dvs_problem_dist_order` are 16 bits, and the stage grouping now sorts instead of
  scanning every key. Arrays that edges name are never element-local (`classify`).
- **Parts.** No `array_map` was needed. `dvs_tmpl_assemble` replays each part's edges, with
  vars through `var_map` and arrays through `array_base` (one more use of `array_base` for
  shared-arrays step 1 to convert). Stages are then computed over the assembled problem.
  The problem of the random sizes replays only the edges between scalars. Capture records
  the images, edges included, and replay recomputes the stages. Nothing else changed there.
- **Verilator.** When the library defines `DVS_HAS_SOLVE_BEFORE`, `addBefore` emits the
  edges where the item is, so in a dv-solve foreach they apply per element. `cfg[idx].m`
  and `a[idx]` of a dynamic array or queue are element ends, with the index through
  `expr()`. Everything else is as `beforeIds`. `addSolveOrder` no longer computes stages. It
  refuses a cycle among whole-variable edges at Verilator time, and when there are `dist`
  selectors it sets them to stage 1 and gives every edge end a lower bound of 2. The old
  path remains when the macro is missing. Check now accepts `solve ... before a[i]` on a
  rand dynamic array (class H had been refused). The runtime reports
  `DVS_RANDOMIZE_ORDER_CYCLE` as "'solve before' orders the elements of arrays in a circle
  at these sizes", and randomize() returns 0.
- **Tests.** `tests/unit/test_solve_before_elem.py` covers the E pattern, out-of-range
  ends, a 300-element chain, a cycle at some sizes, more than 65535 stages, a whole array
  before itself, explicit stages as lower bounds, a scalar cycle, and parts. The new
  Verilator test `t_dvs_solve_before_elem` covers pairs of an array and of a struct member,
  a chain of 300, a runtime cycle (`.out` golden), and a scalar before and after elements.
  The default set has the same 8 failures. dv-solve unit tests match the baseline.
- **Deviations.** A same-variable edge that involves a bit select is still skipped for
  element ends ("members of the same packed value"), so `solve cfg[i].a[0] before
  cfg[j].a[1]` is dropped. Duplicate edges are not merged, which does not change the
  stages.
- **Remaining: t_constraint_foreach class F.** E, G and H pass (checked with F removed).
  F still fails at Verilator time: "random variable of type 'struct F.cfg_t'" and "member
  of a struct other than ...". `cfg[i].subcfg[j].d` is a dynamic array reached through a
  struct member of a dynamic array's elements, and GAP-17's nested group (`dvsNestedDims`,
  `Nested`, `VlDvsNested`) handles only nested dimensions. SMT behaviour, checked with
  `--solver-smt`: `d` of every `subcfg` element is randomized (even unconstrained ones),
  and the member nothing names (`c`) keeps its value. To match it, GAP-17 needs a nested
  group through a member path, with leaves for the named members, rows from
  `cfg[i].subcfg.size()` as state, and a runtime accessor. That also needs Check and
  `dvsRandVarUnsupported` to accept a non-rand dynamic-array member. The solve order itself
  already works for F: `b` before `cfg[i].subcfg[0].d` would be a scalar before the whole
  leaves array.

## 10. Struct member paths (class F): implementation status (2026-11-28)

Implemented, uncommitted, Verilator only (`build/dvs-fix`, on top of GAP-15/17/18). No
dv-solve change.

- **Shape.** A nested array is now its base plus `DvsNestVias` (V3SolverDvsBuild.h): per
  dimension but the last, the member of unpacked structs of its elements that is the next
  dimension (nullptr if none). `dvsNestedDims`, `dvsNestedLeafDTypep` and
  `dvsNestedUnsupported` take the vias (default none, so the GAP-17 callers are unchanged), and
  `dvsNestedElemDTypes` gives each dimension's elements. `dvsNestedPath` peels member selects
  of elements as well as element selects, returns the vias, and picks the outermost base that
  is a nested array. So `cfg[i].subcfg[j].d` is a 2-dimension nested array of `cfg` through
  `subcfg`, and `cfg[i].subcfg` is one of its rows.
- **Groups.** `m_nesteds` is keyed by (variable, vias). A group through members has a leaf
  array only for the members of the leaves that the site's constraints name
  (`namedLeafMembers`), RAND if the variable is. This is the SMT behaviour of section 8 item 5:
  `d` is solved in every `subcfg` element, `c` keeps its value. If none is named (only row
  sizes read), one integral member is a STATE leaf array, for the shape.
- **foreach.** `foreach (cfg[i])` over a dynamic array or queue variable of unpacked structs
  with no members of their own to solve, whose body reads a nested array through a member of
  its elements (`dvsNestedRowsForeach`), is a foreach over the rows of the first such group,
  as for `foreach (q[i])` of GAP-17. Reads at any indices are the OR reduction over the
  leaves.
- **Runtime.** `verilated_solver_dvs.h`: the dimension traits are `VlDvsNestDim<T, T_Sub>`
  (`VlDvsNest<VlQueue>` and `VlDvsNest<VlUnpacked>` derive from them), `VlDvsNestMember` steps
  into a member through a captureless accessor (a static copy, as `VlDvsNested`), and
  `VlDvsNestPath` composes the traits from the vias. Verilator passes
  `vlDvsNestVia(cfg, [](auto& vlElem) -> auto& { return vlElem.subcfg; })` (or `VlDvsNoVia{}`
  for a dimension without one) to `vlDvsNested`, `vlDvsNestIndex`, `vlDvsNestRows` and
  `vlDvsNestOuter`, which take a traits parameter (default `VlDvsNest<T>`).
- **Check.** Leaves, members of leaves and row sizes through members are checked against the
  vias. The variable itself (`cfg`, `random variable of type 'struct F.cfg_t'` before) is not
  checked as a whole on these paths. Refused: a path through a rand member ("nested array
  through a rand member of unpacked structs": the SMT back-end then solves all rand members of
  the leaves, not only those named), in `t_dvs_nested_array_unsup`.
- **solve before.** A leaf of a nested array (or a member of one) in `solve before` is now
  accepted as all its leaves (`beforeIds`), as the order of the leaves is not known before
  the call. This covers `solve b before cfg[i].subcfg[0].d` (and `q[i][j]` of GAP-17). A row
  is still refused; the message is now "... of an element of a nested array other than a
  leaf" (golden updated).
- **Fix found on the way (GAP-17).** A constant index of a fixed-size dimension (`q[i][2]` of
  `q[][3]`) was compared signed at its own width (2 bits: -2), so it matched no leaf and the
  problem was unsatisfiable. Fixed-size dimension indices are now compared unsigned.
- **Tests.** New `t_dvs_nested_member`: class F with ragged rows (`c` kept, `d` varies in every
  element, solve before), the last element of each row through the row size, a fixed-size
  dimension through a member, integral leaves, and a nested array through a member that is not
  random. `t_constraint_foreach` and `t_constraint_struct_unref` (class I is the same pattern)
  pass.
- **Not done.** A random size of the base (`cfg.size()` constrained) with paths through
  members is still refused ("random variable of type 'struct ...cfg_t'"), as there is no
  outer array for it. A base whose element structs
  have members of their own to solve and are read through a member in the same foreach is
  untested. `t_constraint_struct_complex` is a different cause: dynamic arrays, queues and
  associative arrays that are members of a scalar rand struct (`s2.arr`, `s3.arr`, `s4.arr`,
  `s6.mix_arr[3][]`); there is no outer dimension, so it needs problem arrays of a member path
  of a variable (`Arg::path` for dynamic arrays), not this nested group.
- **Result.** Default set plus `t_dvs_*`: 328 passed, 6 failed (`build/f19s-after-fails.txt`):
  the baseline 8 less `t_constraint_foreach` and `t_constraint_struct_unref`. No regressions.
