# Design: dynamic arrays across objects in `--solver-dvs` (parts and imports)

Status: design only, not implemented. Date: 2026-11-28.
Covers GAP-14 (the part that is left after batch E), the array side of GAP-19, and the
remaining failures of t_constraint_dyn_size_class and t_constraint_dist_randmode_frozen
(see `docs/plan/dvs-default-triage.md`).

Source references:
- Verilator: `build/dvs-fix` (branch `dvs-integ`, with the uncommitted batch E changes).
  `Check` = `src/V3SolverDvsCheck.cpp`, `Build` = `src/V3SolverDvsBuild.cpp`,
  `Dvs` = `src/V3SolverDvs.cpp`, `rt.h`/`rt.cpp` = `include/verilated_solver_dvs.{h,cpp}`.
- dv-solve: `packages/dv-solve` (branch `labs-randc-fixes`), `src/c/`.

## 1. How parts work today, and why arrays cannot cross them

### Verilator side
- A class that has rand class handles (its *slots*), the class of a slot, and every class
  derived from them gets a *part*. A part is the problem of the class's own constraint
  blocks (Dvs:18-38, Build:131-158).
- **Slots** are the rand handle members, one per element of a fixed array of handles. A
  rand dynamic array or queue of handles is one *slot array* (`dvsSlots`, Build:2758;
  `slotArrayId`, Build:665).
- **Exports** are the part's random scalars in *layout* order: the base class first, so the
  layout of a base class is a prefix of the layout of each class derived from it
  (Build:2538-2548). `isLayoutVar` (Build:211) leaves out dynamic arrays, queues, assoc
  arrays and unpacked structs. **Arrays are never exported.**
- **Imports.** A read of `s.t.x` through rand handles is a problem variable with
  `DVS_INFO_IMPORT`. It is bound to a slot path and to the export index of `x` in the
  layout of the declared class of the last handle (`importVarId`, Build:845-908). A path
  element is a constant slot index. For a slot array, the element is a constant or a
  `foreach` loop level (`slotSelector`, Build:678; it refuses any other index at Build:686
  and Build:866).
- At runtime the virtual `__Vdvs_part` evaluates the part's STATE values into members. It
  then registers the part (`VL_DVS_PART`, rt.h:573), and then the part of each non-null
  slot. `randomize()` brackets this with `VL_DVS_PARTS_BEGIN` and `VL_DVS_SOLVE_PARTS`.
- **Site part.** A `randomize() with {...}` on an object whose class has slots is a part of
  its own (`newSitePartResultp`, Dvs:307). Its inline constraints read the object's
  variables as imports through slot 0 (`DvsSite::inlinePart`, Build.h:38). It iterates the
  object's slot arrays through *mirrors*: slot arrays of its own that are passed the same
  queue. The runtime unifies their sizes by the queue's address (rt.cpp:441-457).
- **Batch E (GAP-14, partial).** When no class that the object may be has slots
  (`hasVirtualSite`, Dvs:331), an inline site that would otherwise be a site part becomes a
  call of a generated virtual method `__Vdvs_<randomize fn>` instead. Each class in the
  hierarchy defines it, and it solves *one ordinary problem*: that class's blocks plus a
  clone of the inline items (`newVirtualSiteResultp`, Dvs:346; chosen at Dvs:715). It
  involves no parts, so own arrays work there. It does **not** help a class that has rand
  handles, because those still need a site part.
- **Runtime solve** (`VlDvsParts::solve`, rt.cpp:370-499): builds a `dvs_part_t` per
  registered object, with `refs`, `arrays` (the part's own problem arrays, read into packed
  buffers) and `slots`. It then calls `dvs_randomize_parts_sizes`, then
  `dvs_randomize_parts`, and writes back each part's own arrays.

### dv-solve side
- Builder: `dvs_builder_set_n_slots`, `dvs_builder_add_export(var_id)`,
  `dvs_builder_add_import(var_id, n_path, path, export_index)`,
  `dvs_builder_add_slot_array(array_id, slot)` and `DVS_PATH_LOOP(level)` (dvs_writer.h:447-495).
  Image specs: `ExportSpec` and `ImportSpec` hold only a `var_id` (dvs_problem.h:466-490).
  `ArraySpec` has a `slot` field and nothing for import or export (dvs_problem.h:431-443).
- Runtime: `dvs_randomize_parts(root, seed)` and `_sizes` (dv_solve.h:626-679,
  dvs_parts.c). The call walks the active slots and keys a *shape* (the class of each
  part, each slot's state, each slot array's size). It **assembles one flat problem** per
  shape and caches 4 shapes per root handle (LRU, dvs_parts.c:311-410):
  - The variables of every part are declared anew. An import that is active along its whole
    path *becomes the exporter's variable* (`import_var`, dvs_parts.c:253). Otherwise it
    becomes a STATE variable, read from the exporter's ref (inactive slot) or 0 (null slot).
  - The arrays of part `i` are placed at a fixed offset `aoff[i]`. The constraints are
    replayed by `dvs_tmpl_assemble(b, p, var_map, array_base, ...)` (dvs_tmpl.c:1291), where
    every array id becomes `array_base + a` (dvs_tmpl.c:663,699,874,1043,1282,1320,1350).
  - `parts_call` (dvs_parts.c:530) binds `refs[j]` and `arr[k]` of the assembled problem to
    the parts' own refs and arrays, then calls `dvs_randomize_arrays` or `_sizes` on it.

So **solving is already simultaneous across objects**: one flat problem per call, as IEEE
1800-2023 18.5.8 requires. Arrays cannot cross a part for two reasons:
1. The image has no way to say "this array is another object's array": there is no array
   export and no array import. Variables have a `var_map`, but arrays have only an
   offset (`array_base`), so two parts cannot name the same assembled array.
2. Verilator therefore refuses any read of an array through a slot path, and in a site part
   any read of the object's own arrays:
   - Check:128, `m_inlinePart`: "dynamic array or queue in randomize() with {...} on a
     class with rand class handles..."
   - Check:227 and Check:745: "dynamic array or queue of another object in a constraint"
   - `isLayoutVar`, Build:211: arrays are not in the layout.

A Verilator-only "mirror", as is done for slot arrays, works for slot arrays only because a
slot array's elements are never solved: only its size is, and the runtime equates that by
queue address. For a data array, the two copies would be solved independently.

## 2. Requirements

In scope. *P* is the parent, *c* a rand handle in it, and *a* a rand dynamic array or queue
of integral scalars of at most 64 bits.

| # | SV shape | Example | Today |
|---|----------|---------|-------|
| R1 | Child's own constraints on its own array, randomized from the parent | `class C; rand int a[]; constraint {a.size()<4;}` | works (the part's own array) |
| R2 | Parent's class constraint on a child's array: elements, `size()`, `foreach`, reductions, `inside`, `unique` | `constraint { c.a.size()==3; foreach (c.a[i]) c.a[i] < x; c.a.sum() == 10; }` | Check:227/745 |
| R3 | Inline `with {}` on an object whose class has slots, touching the object's own array | `p.randomize() with { a.size() == n; }` | Check:128 (rest of GAP-14) |
| R4 | Inline `with {}` touching a child's array through a handle, including random size | `cls.randomize() with { sc.subArr.size > 25; }` (t_constraint_dyn_size_class:125-126) | Check:227 |
| R5 | Size constraints split across objects: the child bounds `a.size()`, the parent fixes it | child `a.size()<10`, parent `c.a.size()==7` | Check:227 |
| R6 | A back-reference: the child reads the parent's array through a rand handle back (a cycle) | `class C; rand P up; constraint { x < up.a.sum(); }` | Check:227 |
| R7 | A STATE index into an array of rand handles | `q[pick].x dist {...}` (t_constraint_dist_randmode_frozen:312), `arr2[k].x` | Build:686/866 |

The parent's arrays read through a *non-rand* handle are read before the call as STATE
copies. That path is already supported and is not covered here. Semantics to keep:
- The whole object graph is solved together. Sizes are solved before elements (18.5.8.1),
  with all parts' size constraints.
- Through an inactive slot (`rand_mode(0)` handle), the array is a STATE value: its current
  size and elements. Through a null slot it is a STATE read of nothing (size 0). A read that
  no STATE guard rules out fails as `DVS_RANDOMIZE_NULL`, as scalars do.
- An array whose size no part constrains is not resized (18.4).

Out of scope for this design:
- **Random index into an array of handles** (`q[ridx].x`, rand `ridx`). The element can
  only be chosen inside the solve, so it needs a library expression that selects over the
  imports of a slot array's elements. It is a separate library feature with no target test.
- **Arrays per slot-array element** (`foreach (q[i]) q[i].a.size()==2`): one imported
  array per element. This is phase 3 below, if wanted.
- Assoc arrays of handles, nested paths through slot-array elements (`m[i].b.x`), and
  randc across objects. These are the other GAP-19 blockers of
  t_constraint_assoc_class_member and t_constraint_global_arr_nested. See section 4.5.
- Nested arrays (GAP-17), per-element solve order (GAP-18), and per-call array rand_mode
  (GAP-13).

## 3. Options

### Option A: array exports and imports in dv-solve (path-based, like scalars)
Add an array layout per part, plus array imports bound to a slot path and an array export
index. In `assemble()`, an active import array *becomes* the exporter's assembled array. An
inactive one becomes a STATE array that reads the exporter's `dvs_array_ref_t`, and a null
one becomes an empty STATE array. `dvs_tmpl_assemble` takes an `array_map[]` instead of
`array_base`.
- Correctness: full. It reuses the flat assembly, so solving stays simultaneous, and the
  size phase covers all parts.
- Caching: the shape key is unchanged. Whether an import is active or null is already fixed
  by the slot states in the key. Array sizes are not in the key, and `dvs_randomize_arrays`
  caches its instantiations per size as it does today.
- API churn: moderate and additive. Two builder calls, one handle query, a new
  `ArraySpec`/`ArrayImportSpec` field, and a bump of `DVS_PROBLEM_FORMAT_VERSION` from 6 to
  7, which forces re-verilation; that is already detected (rt.cpp:357).
- Effort: dv-solve 4-6 days (builder, image, tmpl map, assembly, null check, capture/replay,
  tests). Verilator 4-6 days.

### Option B: identity-based array sharing (the slot-array mirror pattern, generalized)
The importing part declares an ordinary problem array flagged *borrowed*. Verilator
evaluates `c.a` in `__Vdvs_part` and passes the same `VlQueue` as the exporter.
`dvs_array_ref_t` gains an identity pointer, and assembly merges arrays that have the same
identity. A borrowed array with no owner in the walk becomes STATE.
- Correctness: full when the merge is right. Verilator must evaluate `c.a` safely through a
  null `c`, and the merge pattern must go into the shape key.
- API: small. There is no array layout and no paths, and it would also replace the special
  handling of slot-array mirrors.
- Drawbacks: the semantics depend on pointer identity, not on the problem image. It needs
  null-safe evaluation of handle chains in generated code. It bypasses the `rand_mode` and
  inactive-slot logic that paths already encode (`follow()`, dvs_parts.c:192). It is harder
  to capture and replay (dvs_capture). It does not fit the existing export model, and the
  scalar path would still use exports. Effort is about the same as A, but the runtime is
  less transparent.

### Option C: Verilator only, with staged solving and copy-in/copy-out STATE arrays
Solve the exporting object first, then solve the importer with the array as a STATE copy.
Alternatively, mirror the array into each importer and reconcile afterwards.
- Correctness: **wrong** in general. The parent's constraints on `c.a.size()` or on its
  elements would not constrain the child's solve. That breaks 18.5.8 (R2, R4 and R5 fail or
  go UNSAT). It is correct only when the importer just reads the array and the array's
  object is inactive, which is already a STATE read.
- API churn: none. Effort is 3-4 days, but for the wrong semantics.
- Rejected, except as an idea: no fallback path is wanted (design D2).

Flattening everything into one problem **at Verilator time** (one problem per call site
over the declared classes) is also rejected. The actual classes, null handles, aliasing and
slot-array sizes are known only at runtime, which is why parts exist. dv-solve already
flattens at runtime, per shape. Option A extends that mechanism to arrays.

## 4. Recommendation: Option A

### 4.1 Semantics
- Each part has an **array layout**: its RAND dynamic arrays and queues of scalars, base
  class first and then its own in declaration order, so a base class's layout is again a
  prefix. Phase 1 covers only scalar-element dynamic arrays and queues. Assoc arrays (an
  element array plus a STATE keys array) and struct arrays (one problem array per member,
  `vlDvsField`) come in phase 2, each exporting its group of arrays.
- An **import array** stands for array export `k` of the object at the end of a slot path.
  It declares its element width and sign (checked against the export when assembled), and
  whether the importer constrains its size (`size_random`). The assembled array's
  `size_random` is the OR of the exporter's and every importer's flag. Without this, an
  array whose size only the parent constrains would never be resized (Build:2563 marks
  only sizes that the part's own constraints read).
- Active path: the same assembled array. Inactive: a STATE array bound to the exporter's
  `arrays[k]`. Null: an empty STATE array. `reads_null` (dvs_parts.c:487) extends to
  `size()` and element reads of such an array outside a `foreach` over it, since a foreach
  over an empty array is vacuous.
- Solve order: an import array cannot be in `solve before`. Its order is the exporter's, the
  same rule as scalar imports (refused in Check).

### 4.2 dv-solve API (proposed)
```c
/* dvs_writer.h */
#define DVS_HAS_ARRAY_IMPORTS 1

/** Export array `array_id` (RAND, not a slot array): the next array export index,
 *  in call order; a derived class's part declares its base class's first.
 *  @return the index, or -1 if the array is not declared, is a slot array or an import. */
DVS_API int dvs_builder_add_array_export(dvs_builder_t *b, uint32_t array_id);

/** Make array `array_id` (declared first with dvs_builder_add_array, its kind ignored) an
 *  import: array export `export_index` of the object reached through slot path `path`
 *  (as dvs_builder_add_import; phase 1: no DVS_PATH_LOOP word). A
 *  dvs_builder_set_array_size_random() on it makes the exported array's size random.
 *  @return 0, or -1 if not declared, already an import or a slot array, or a bad path. */
DVS_API int dvs_builder_add_array_import(dvs_builder_t *b, uint32_t array_id,
                                         uint32_t n_path, const uint32_t *path,
                                         uint32_t export_index);

/* dv_solve.h */
#define DVS_NO_IMPORT 0xFFFFFFFFu
/** The array export index that array `array_id` imports, or DVS_NO_IMPORT. The
 *  dvs_part_t.arrays entry of an import is not read (pass {NULL, 0}). */
DVS_API uint32_t dvs_handle_array_import(const dvs_handle_t *h, uint32_t array_id);
```
Internal changes:
- `ArraySpec` gets `import_spec` (an `EXPR_NULL` or `ArrayImportSpec` offset). Add an
  `ArrayExportSpec` list. Bump `DVS_PROBLEM_FORMAT_VERSION` to 7. Validation refuses an
  import array outside `dvs_randomize_parts`, as it does for scalar imports.
- `dvs_tmpl_assemble`: replace `uint32_t array_base` with `const uint32_t *array_map` at
  its 8 uses.
- `assemble()`: declare non-import arrays as today. Resolve each import array through
  `follow()` to the exporter's assembled id, or to a new STATE array recorded in
  `shape_t.arr` with its source part and import. OR the `size_random` flags and check the
  widths.
- `parts_call()`: bind an inactive import to `at->arrays[export]` and a null one to an
  empty ref. Only owners' sizes are written back in the size phase.
- `dvs_capture`/replay: record the new spec in the image. The part records do not change.

### 4.3 Verilator changes
- **Build**
  - Add `arrayLayout(classp)`: `isDynArray` rand vars that `dvsRandVarUnsupported` accepts,
    in layout order. In `newImage()` of a class part, export them all, whether used or not,
    because an importer may read any of them. Do this as is already done for slot arrays
    (Build:2493-2496).
  - Add `importArrayId(MemberRef)` next to `importVarId` (Build:845), sharing the path code
    (factor out `slotPath()`). Use it in `arrayId`/`randArrayId` where the base is a slot
    path, and in a site part for the object's own arrays (path `[0, ...]`). Record
    `DVS_INFO_IMPORT` in the array infos so no argument is passed.
  - Mark `m_sizedArrays` on import arrays too, and call `set_array_size_random` on them.
- **Check**: lift Check:128 (`m_inlinePart` dynamic arrays), Check:227 and Check:745 for
  dynamic arrays and queues of scalars in phase 1. Keep refusing: imported arrays in
  `solve before`; import arrays at a slot-array element (`q[i].a`, phase 3); assoc and
  struct arrays of another object until phase 2, with a message naming them. Update the
  header comment (Check:16-71).
- **Runtime** (`VlDvsParts::add` and `solve`, rt.cpp:345-469): count import arrays in the
  argument check (rt.cpp:357). Give them `{nullptr, 0}` refs and no `arrayArgs` entry, so
  nothing is read or written for them. Exporters' arrays are read and written as today.
- **Dvs**: no change to site selection. Batch E's virtual path stays for classes with no
  slots. The site part, now with arrays, handles the rest.

### 4.4 R7: STATE index into an array of handles (Verilator only, "expression slots")
`q[pick].x` with `pick` not random selects one handle before the call. Lower it as an extra
plain slot of the part:
- `__Vdvs_part` evaluates `q[pick]` into a handle member, out of range giving null
  (7.4.6), and passes it as a slot.
- The slot's inactive bit is `q`'s `rand_mode` (or the element's).
- Imports through it use that slot index.

The object is also reached through the slot array `q`. It is still the same `dvs_part_t`
(identity is the object address, rt.cpp:347), so it is solved once. That is the semantics
we want. This gives the shape key one more slot, whose state may change from call to call,
with no library change. It also covers fixed arrays of handles (`arr2[k].x`, Build:866). The
limit is `DVS_MAX_SLOTS` (64) per part. Effort: 2-3 days. It should flip
t_constraint_dist_randmode_frozen, unless another blocker shows up after Build:686, since
Build reports only the first unsupported construct.

### 4.5 Rest of GAP-19 (accounted for, not designed in detail)
These do not need array imports. They need:
- Assoc arrays of rand handles as slot arrays: a `VlDvsSlot` whose `elem` accessor iterates
  in key order and whose size is never random. This is Verilator only.
- Slot paths that continue past a slot-array element (`m[i].b.x`). dv-solve `follow()`
  already continues a path after an element word (dvs_parts.c:200-209), so this is mostly
  Check:486 and `importVarId`.
- Randc across objects (Build:2880, a GAP-8 sibling).
- Multi-level assoc arrays of handles.

Together that is about 1.5-2 weeks, a separate packet.

### 4.6 Test plan
- **dv-solve unit tests** (`tests/c/test_parts.c`, new `check_array_imports()`):
  1. A parent fixes the size of a child's array (`size==3`, child `size<10`): sizes solved
     in the size phase, child resized to 3.
  2. A parent constrains the child's elements through `foreach` and a `sum` reduction over
     an import array.
  3. Only the importer constrains the size (`size_random` OR).
  4. Inactive slot: the import is a STATE array with the current values, and an
     unsatisfiable read is UNSAT.
  5. Null slot: an unguarded `size()` read gives `DVS_RANDOMIZE_NULL`, and a guarded one is
     OK.
  6. A cycle (a child imports the parent's array).
  7. A derived class's layout as a prefix: import an array export through the base layout
     when the actual class is derived.
  8. `unique` over an import array (`DVS_ARRAY_MEMBER` remap).
  9. A shape-cache hit across calls with different array sizes.
  10. Width mismatch refused. An import array outside parts is refused by
      `dvs_problem_validate`.
  11. Capture and replay round trip (`tests/c/test_capture_parts.sh`).
- **Verilator t_dvs tests**: a new `t_dvs_global_array.v` covering R2-R6 with value checks
  and rand_mode/null variants, and a new `t_dvs_global_state_index.v` for R7. Extend
  `t_dvs_with.v` with R3. Update `t_dvs_unsup.v/.out` and `t_dvs_default_unsup.out`: drop
  the lifted messages and add the phase-1 refusals (assoc or struct array of another object,
  import array in `solve before`, `q[i].a`).
- **Upstream tests expected to flip**:
  - t_constraint_dyn_size_class: R4, lines 125-126. These are the only messages in batch E's
    log.
  - t_constraint_dist_randmode_frozen: R7.

  Not flipped by this design: t_constraint_assoc_class_member and
  t_constraint_global_arr_nested (section 4.5). Rerun all t_constraint*, t_randomize* and
  t_dvs* tests with `--with-default-solver=dvs` and diff against `build/e-after-fails.txt`.

### 4.7 Staging
1. **dv-solve: tmpl array map.** A pure refactor: `array_base` becomes `array_map`, and the
   existing test_parts tests must pass unchanged. Half a day.
2. **dv-solve: array exports and imports.** The builder, image format v7, assembly, the
   `parts_call` binding, the null check and unit tests 1-10. 3-4 days.
3. **dv-solve: capture/replay and docs.** `docs/verilator_problem_buffer.md` "Parts",
   `builder_api.md` and test 11. 1 day. Then tag a dv-solve version and bump it in
   `ivpm.yaml`.
4. **Verilator: array layout, exports and imports** for class parts (R2, R5, R6), with the
   runtime argument changes and `t_dvs_global_array`. 3 days.
5. **Verilator: site parts** (R3, R4), lifting Check:128. Flip t_constraint_dyn_size_class.
   1-2 days.
6. **Verilator: expression slots** (R7). Flip t_constraint_dist_randmode_frozen. 2-3 days.
   This step does not depend on 1-5 and can go first.
7. *(Optional, phase 2)* Assoc and struct arrays as export groups. 3-4 days.
8. *(Optional, phase 3)* Import arrays per slot-array element (`DVS_PATH_LOOP` in an array
   import, with an array map per element in `dvs_tmpl` foreach instantiation). About 1 week.

## 5. Open questions for the owner
1. **Scope of phase 1.** Is it enough to cover dynamic arrays and queues of scalars, with
   assoc and struct arrays of other objects (phase 2) left for later? No failing upstream
   test needs them today, except `sc.assocArr.size`, which is already a STATE read.
2. **Format bump.** Is a `DVS_PROBLEM_FORMAT_VERSION` 7 bump acceptable on
   `labs-randc-fixes`, or should array imports wait for the next dv-solve release branch?
3. **Option B.** Should identity-based sharing replace the slot-array mirror special case
   later? The recommendation keeps mirrors as they are.
4. **R7 semantics.** For `q[pick].x` with `pick` out of range, should it be a null slot
   (null-read failure unless guarded) to match the SMT back-end? Should the inactive bit
   follow `q.rand_mode()` or the element's handle?
5. **Random index into a handle array** (`q[ridx].x`). Keep it out of scope, with no test,
   or plan a library `select over slot-array imports` feature?
6. **Exporting every rand array.** Each part with rand arrays then reads and writes all of
   them on every parts solve, even when nothing names them. Today the part only passes the
   ones its constraints name, and `__VBasicRand` randomizes the rest. Is that cost
   acceptable, or should the layout be limited to arrays that some importer names?
   Limiting it is a whole-program analysis, and the layout prefix rule makes it fragile.
7. **Packets.** Should the GAP-19 remainder (section 4.5) be its own packet, or be folded
   in after step 6?

## 6. Owner decisions (2026-11-28)

Option A agreed. Answers to §5: (1) phase 1 = dyn arrays and queues of
scalars only; (2) format bump to 7 on `labs-randc-fixes` is fine; (3) defer
replacing the handle-array mirror with identity sharing; (4) out-of-range
`q[pick]` acts as a null handle, rand_mode follows the element; (5) random
index into a handle array stays out of scope; (6) export only arrays that
another object's constraints read (known at compile time); (7) the GAP-19
remainder is its own work packet.

## 7. Note: image format 7 already bumped by GAP-18 (2026-11-28)

GAP-18 (`docs/plan/dvs-nested-arrays-design.md` section 9) has already made the 6 -> 7 bump
of `DVS_PROBLEM_FORMAT_VERSION` on `labs-randc-fixes` (uncommitted). Step 2 here should add
its fields to that same version 7, without bumping again, as long as no v7 dv-solve has been
tagged in between. What v7 already holds:
- `VarSpec.order` is u16.
- `ArraySpec` is reordered: `size_random` at 14, `_p8` at 15, `slot` at 16, `order` (u16) at
  20, `_p16` at 22. There is no spare 32-bit field left for `import_spec`, so step 2 grows
  `ArraySpec` to 32 bytes.
- `ForeachSpec` has `befores_head` and `n_befores`.
- The header has `n_befores` and `befores_head` before `_p32`, and `pool` is at 112.

Step 1 (`array_base` -> `array_map`) also has one more `array_base` use to convert: the
replay of each part's solve-before edges (`asm_befores` in `dvs_tmpl.c`).


## 8. Implementation status (2026-11-28)

Steps 1 to 3 are done in `packages/dv-solve` (branch `labs-randc-fixes`, uncommitted, on top
of the uncommitted batch F changes). Steps 4 and 5 are done in `build/dvs-fix` (dvs-integ, uncommitted), see the end of this section. Steps 6 to 8: step 6 (R7) was done separately as Track 2; 7 and 8 are not started. Step 3's tag and `ivpm.yaml` bump wait for the owner.

**Step 1 (tmpl array map).** `dvs_tmpl_assemble(b, p, var_map, array_map, prio_base, n_prios,
sa)`: the `uint32_t array_base` is now `const uint32_t *array_map` at every use (element,
reduction, `size()`, foreach, foreach dist, all-different and source members, the array
declarations, and the solve-before replay in `asm_befores`). `assemble()` in `dvs_parts.c`
passed an identity map at first. pytest and ctest were unchanged from the baseline
(`build/dvs-local/pytest-sa1.log`, `sa1-ctest.log`).

**Step 2 (array exports and imports).**
- API: `DVS_HAS_ARRAY_IMPORTS`; `int dvs_builder_add_array_export(b, array_id)`;
  `int dvs_builder_add_array_import(b, array_id, n_path, path, export_index)` (in
  `dvs_writer.h`); `DVS_NO_IMPORT` and `uint32_t dvs_handle_array_import(h, array_id)` (in
  `dv_solve.h`). Internal: `dvs_handle_array_export(h, k)` (`dvs_tmpl.h`).
- Image, still format 7: `ArraySpec` is 32 bytes (`import_spec` at 24, `_p32` at 28).
  `ArrayImportSpec` {`export_index`, `n_path`} + path words. `ArrayExportSpec` {`next`,
  `array_id`}. The header has `n_array_exports` at 108, `array_exports_head` at 112, `_p32` at
  116, and `pool` at 120, so the header is 136 bytes. `dvs_problem_check_image` checks the
  export list and each import (not a slot array, path in range, `path[0] < n_slots`).
  `_ProblemHeader` in `src/dv_solve/problem.py` follows.
- Assembly: each part's own arrays get ids first, then each import array is resolved through
  `follow_array()`. Active all the way: `array_map` points at the exporter's assembled array,
  and the importer's `size_random` is ORed into it (`dvs_builder_set_array_size_random` after
  all parts are replayed). Inactive: a new STATE array (`A_STATE`). Null: a new empty STATE
  array (`A_NULL`). `dvs_tmpl_assemble` skips declaring import arrays.
- `parts_call`: `A_STATE` is bound to a copy of the exporter's `arrays[export]` and `A_NULL`
  to `{NULL, 0}`. Neither is written back, so only owners' sizes are written in the size
  phase. `reads_null` treats `size()` and element reads of an `A_NULL` array as reads through
  null. A reduction over it, and a foreach over it (or nested in one), is vacuous.
- Tests: `check_array_imports()` in `tests/c/test_parts.c` covers tests 1 to 10, plus builder
  refusals. ctest 48/48 (`sa2-ctest.log`), including `test_capture_parts`, which captures and
  replays the new calls too. pytest is the same as the baseline: 5 failed, 1543 passed, 2
  collection errors (`pytest-sa2.log`).

Deviations from 4.2:
- The header placement of the array export list was not specified. It takes the old `_p32`
  slot and moves `pool` from 112 to 120.
- `ArrayImportSpec` has no `next` or `array_id`: `ArraySpec.import_spec` names it.
- `dvs_builder_add_array_export` also refuses a non-RAND array. `dvs_builder_add_array_import`
  refuses an array that is already an array export and a `DVS_PATH_LOOP` word (phase 1). It
  sets the array's kind to RAND, so `dvs_builder_set_array_size_random` works on it.
- "Refused outside parts": `dvs_problem_validate` refuses an import array only in a part with
  no slots, through the path check, as for scalar imports. `dvs_randomize_arrays` and
  `dvs_randomize_sizes` on a handle that has an import array return `DVS_RANDOMIZE_ERROR`.
- The width and sign check runs at assembly and again on every call for inactive slots,
  because the class of an inactive slot's object is not in the shape key.
- An importer's `size_random` has no effect through an inactive or null slot. The STATE copy's
  size is fixed, so test 4's "size mismatch is UNSAT" shows in the element phase, and the
  size phase returns OK.
- The library does not refuse `solve before` on an import array: the edge maps through
  `array_map`. Verilator's Check refuses it (4.1).
- Test 7 uses a derived part whose array export 0 is its array 1, with no separate
  base-class object.
- No Python builder bindings, because the other parts calls (`add_import`, `add_export`,
  `add_slot_array`) have none.

**Step 3 (capture/replay and docs).** Done, except the owner's gate below.
- Test 11: `dvs_capture_replay` counts, per root, the array import entries
  (`dvs_handle_array_import`) it rebuilds in `dvs_part_t.arrays` and those that are not
  `{NULL, 0}`, on a `handle ID: N array import entries, M not {NULL, 0}` line.
  `tests/c/test_capture_parts.sh` checks that each extracted root has the same line as in the
  full capture, that it has at least one entry and none that is not `{NULL, 0}`, that the
  extract replays with 0 mismatches, and that at least one root has array imports (11 of
  29 roots in test_parts). No library change: the capture records the client's entries,
  and test_parts passes `{NULL, 0}`.
- Docs: `docs/verilator_problem_buffer.md` "Parts" has the array exports and imports
  bullet in full (builder calls, `DVS_HAS_ARRAY_IMPORTS`, `dvs_handle_array_import` and
  `DVS_NO_IMPORT`, `{NULL, 0}` entries, active, inactive and null, the `size_random` OR, the
  v7 image fields and checks, capture). `docs/builder_api.md` has a new "Parts: exports and
  imports" section (it had no `add_import`/`add_export` before; both are added with the two
  array calls). `docs/site/reference/c-api.md` already listed the new calls (from step 2).
- ctest 48/48 (`build/dvs-local/sa3-ctest.log`, `sa3-capture.log`); pytest the same as the
  baseline (`build/dvs-local/pytest-sa3.log`).

Owner's gate (not done): tag a dv-solve version and bump it in `ivpm.yaml`.

Step 4 (Verilator) needs to:
- Build a per-class array layout, base class first.
- Call `dvs_builder_add_array_export` only for arrays that another object's constraints read
  (§6, item 6), in layout order.
- In the importer, call `dvs_builder_add_array` with the element width and sign, then
  `dvs_builder_add_array_import`, plus `set_array_size_random` when the importer constrains
  the size.
- Pass `{NULL, 0}` for import entries in `dvs_part_t.arrays`.
- Guard on `DVS_HAS_ARRAY_IMPORTS`.
- Keep refusing assoc and struct arrays of another object, `solve before` on an import, and
  `q[i].a`.

**Steps 4 and 5 (Verilator), done 2026-11-28.** In `build/dvs-fix`, uncommitted, built against
the local dv-solve in `build/dvs-local/prefix-next` (dvs-fix was already configured with
`DV_SOLVE_ROOT` there; no configure change).
- `V3SolverDvs.cpp`: `arrayExports()`, run once in the lowering constructor, finds the arrays
  that another object's constraints read (§6 item 6): `MemberRef`s through rand handles in
  class constraint blocks, and in the inline constraints of every `randomize() with`, both the
  object's own arrays and those through its handles. Before V3Randomize captures them, the
  inline constraints of `obj.randomize() with` read the object as a `LambdaArgRef`
  (`__Vrandwith_obj`), and those of an in-class `randomize() with` as `VarRef`s, so both forms
  are matched. The set reaches the builder as `DvsSite::arrayExportsp`.
- `V3SolverDvsBuild.cpp`: `dvsIsArrayExport()` (rand dyn array or queue of integral scalars
  up to 64 bits that a part solves); `arrayLayout(classp)` (exported arrays, base class
  first); `slotPath()` factored out of `importVarId()`; `isImportArray()`/`importArrayId()`
  (an array declared with the element width and sign, `DVS_INFO_IMPORT` in its info, then
  `dvs_builder_add_array_import`), used by `arrayId()` for `s.q` in any part and for the
  object's own arrays in a site part (path `[0, ...]`). `newImage()` of a class part calls
  `dvs_builder_add_array_export` for its layout after the scalar exports. Import arrays whose
  `size()` is read outside a `foreach` get `set_array_size_random` (and a bounded queue's
  bound). All of it is under `#ifdef DVS_HAS_ARRAY_IMPORTS`; without it Check refuses as
  before.
- Runtime (`verilated_solver_dvs.cpp`): `VlDvsParts::add` counts import arrays with the slot
  arrays as passed no argument; `solve` gives them a `{nullptr, 0}` ref and no argument, and
  skips them when writing back.
- `V3SolverDvsCheck.cpp`: `importArrayVarp()`/`checkImportArray()` lift the refusals for dyn
  arrays and queues of scalars of another object (element, `size()`, `foreach`, reductions,
  `inside`, `unique`) and in a site part (the old Check:128). Header comment updated.
- Tests: new `t_dvs_global_array` (parent fixes and limits a child's size; `foreach`, `sum`,
  `unique` over the import; only the importer sizes a queue and a bounded queue; child
  `rand_mode(0)` and child array `rand_mode(0)`; guarded and unguarded null handle; derived
  class with base layout prefix; `randomize() with` on another object and in-class).
  New `t_dvs_global_array_unsup` for the phase-1 refusals. `t_dvs_unsup.out` and
  `t_dvs_default_unsup.out` drop four lifted messages (lines 213, 470, 507 and 681 of
  `t_dvs_unsup.v`). `docs/design/dvs_regress_expected.txt`: dyn_size_class is `pass`.

Deviations from 4.3:
- Exports are only the arrays another object's constraints read (§6 item 6), not every
  array: the scan in `V3SolverDvs.cpp` is new. It over-approximates slightly (a read in a
  `randomize() with` whose object later turns out to need no site part still exports).
  An import of an array not in the set is reported ("... read where it is not exported").
- An exporter holds the size of each array export while its `rand_mode()` is off, as an
  importer may make the size random.
- The phase-1 refusals are in a new test `t_dvs_global_array_unsup`, not in `t_dvs_unsup.v`.
- An import through a constant index past the end of a fixed-size array of handles is
  reported, not read as a null handle (owner decision 4 holds for scalars only here).

Still refused, each with its own message: associative arrays, nested arrays, dyn arrays of
unpacked structs or of class handles of another object (and in a site part); `solve before` of
an import array or one of its elements; an import through an element of a dyn array or queue
of handles (`q[i].a`, phase 3); elements wider than 64 bits in a solve across objects.

Regression: the default set plus all t_dvs_* (342 tests, driver -j8, `build/sa4-regress.log`)
fails only t_constraint_assoc_class_member and t_constraint_global_arr_nested
(`build/sa-after-fails.txt`): against `build/sm-after-fails.txt`, dyn_size_class flipped and
nothing is new. Focused rerun after the last Check change: `build/sa4-final.log`, 14 passed.
