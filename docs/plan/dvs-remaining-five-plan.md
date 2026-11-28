# Plan: the five remaining `--solver-dvs` failures (2026-11-28)

Status (2026-11-28): **Tracks 1-3 done and committed** (Verilator `dvs-integ` 6990f2a0b,
dv-solve `labs-randc-fixes` ce5cdd7; not pushed, dv-solve not tagged). Default set at 2
failures (`build/sa-after-fails.txt`): assoc_class_member and global_arr_nested.
**Track 4 stays in this packet** (owner, 2026-11-28, reversing decision 7), but it waits for
a change, owner-led, to how constraint sets are represented in the Verilator compiled
binary. That change goes first, before the more invasive Track 4 items; re-check the Track 4
items against the new representation before starting them.

The default set had 5 failures after batch F (that list was in `build/sa-after-fails.txt`, since overwritten by Track 1's result). All of them are
gaps in the DVS integration, not core Verilator problems, and all of them pass with
`--solver-smt`. Line numbers below are from the current uncommitted `build/dvs-fix` tree.
Related designs: `dvs-shared-arrays-design.md` (stages 3-8, R7) and
`dvs-nested-arrays-design.md` §10.

## Summary

| Test | Blocker | Work items | Est. |
|---|---|---|---|
| t_constraint_dyn_size_class | another object's dyn array size (`sc.subArr.size`) | SA3, SA4, SA5 | 5-6 d |
| t_constraint_dist_randmode_frozen | `q[pick].x`, STATE index into a handle array | R7 | 3-4 d |
| t_constraint_struct_complex | dyn, queue and assoc arrays as members of a rand struct | SM | 3-4 d |
| t_constraint_global_arr_nested | R7, assoc of handles, `m[i].b.x`, **randc across objects** | R7, VP, VA, VM, RC | 2.5-3.5 wk total |
| t_constraint_assoc_class_member | foreach over handle arrays in each element, assoc of handles, **randc across objects** | VP, VA, L1, L2, VN, RC | shares the above |

New finding: both GAP-19 tests also use **randc across objects**:
- assoc_class_member line 59 (`member_c[i].member_b.member_rc`);
- global_arr_nested line 202 (`m_holder.cyclic[0].cycle`).

That refusal (Build:3423) is a GAP-8 sibling. Neither test flips until it is done (item RC).

## Track 1: shared arrays (flips dyn_size_class)
Already designed in `dvs-shared-arrays-design.md` §4.3 and §4.7. Stages 1-2 are done.

- **SA3: dv-solve capture/replay and docs (1 d).**
  - Unit test 11 (`tests/c/test_capture_parts.sh`).
  - `builder_api.md`.
  - The "Parts" section of `verilator_problem_buffer.md` (partly done).
  - Gate: the owner commits and pushes labs-randc-fixes, then tags dv-solve and bumps `ivpm.yaml` and `build-inputs.yaml`.
- **SA4: Verilator array layout, exports and imports for class parts (3 d).**
  - Export only arrays that another object's constraints read (owner decision 6).
  - `importArrayId` next to `importVarId`.
  - Runtime: import arrays get `{nullptr,0}` refs.
  - New test `t_dvs_global_array`.
- **SA5: site parts (1-2 d).** Lift the Check refusal for dyn arrays in an inline part. Flips dyn_size_class.
- Goldens: `t_dvs_unsup.out` and `t_dvs_default_unsup.out`.
  - Lifted messages go away.
  - Phase-1 refusals are added: an assoc or struct array of another object; an import array in `solve before`; `q[i].a`.

### Track 1 status (2026-11-28)
SA4 and SA5 done in `build/dvs-fix` (uncommitted), against the local dv-solve in
`build/dvs-local/prefix-next` (dvs-fix was already configured there). Details and deviations in
`dvs-shared-arrays-design.md` §8 ("Steps 4 and 5").
- Done: export scan in `V3SolverDvs.cpp` (only arrays another object's constraints read),
  array layout, exports and import arrays in `V3SolverDvsBuild.cpp` (class and site parts),
  `{nullptr, 0}` import refs in the runtime, Check refusals lifted for dyn arrays and queues of
  scalars. New tests `t_dvs_global_array` and `t_dvs_global_array_unsup`; goldens of
  `t_dvs_unsup` and `t_dvs_default_unsup` drop 4 lifted messages.
- Deviations: phase-1 refusals in a new unsup test rather than `t_dvs_unsup.v`; an exporter
  holds its arrays' sizes while rand_mode() is off; an out-of-range constant index into a
  fixed-size handle array is reported for an import array.
- Still refused: assoc, nested, struct and handle arrays of another object; `solve before` of an
  import array; `q[i].a`; elements over 64 bits across objects.
- Regression (default set + all t_dvs_*, 342 tests, `build/sa4-regress.log`): 2 failures,
  t_constraint_assoc_class_member and t_constraint_global_arr_nested (`build/sa-after-fails.txt`);
  dyn_size_class flipped, nothing new. Focused rerun after a last Check tweak:
  `build/sa4-final.log`, 14/14.

## Track 2: R7 expression slots (flips dist_randmode_frozen)
Design §4.4, extended with what the GAP-19 tests need. Verilator only, and independent of Track 1, so it can go first.

- `__Vdvs_part` evaluates each non-loop handle selection into a hidden handle and passes it as a plain slot. It covers:
  - a variable or expression index into a fixed array or queue (Build:1142, Build:765);
  - an int, string or constant key into an assoc array, looked up with find/exists, **never `atWrite`**, which inserts the key;
  - several assoc levels (`m_assoc_nested[123][1]`).
- Out of range or a missing key gives null (owner decision 4).
- The slot is inactive if any handle on the path has rand_mode off, element by element.
- A constant key into an assoc array is a key, never a position in key order.
- One slot per unrolled constant. Watch the limit of 64 slots per part (`DVS_MAX_SLOTS`).
- Test: `t_dvs_global_state_index`: in range, out of range, missing key, rand_mode off, string key.
- Effort: 3-4 d. dist_randmode_frozen flips at the end of this track, unless a hidden Build error shows up (Build reports only the first one).

### R7 status (2026-11-28)
Done, for fixed-size arrays, dynamic arrays and queues of rand handles of this object:
- `V3SolverDvsBuild.cpp`: `selectsByState`, `hiddenSlot`, `m_hiddenSlots`. `importVarId` turns
  the whole prefix `q[pick]` into one hidden slot after the class's slots. The slot is a
  member (`__Vdvs_part_slotN`) set before the part is registered. Same selection is one
  slot (foreach loop variables bound, so an unrolled `q[idx[i]]` gets one per `i`). The
  inactive bit is the array's rand_mode. `q[pick] != null` is a state value.
  `dvs_builder_set_n_slots` and the 64-slot check moved after the items.
- Refused, each with its own message: a random index or one reading a dv-solve loop
  variable; an array of another object (`h.q[pick].x`); a `randomize() with {...}`.
- Found and fixed a core bug on the way (`V3Randomize.cpp`, `addBasicRandomizeBody`):
  `__VBasicRand` randomized the elements of an array of class handles whose rand_mode was
  off. A scalar handle was already guarded. This affects `--solver-smt` too.
- Tests: `t_dvs_global_state_index` (queue, fixed array with a path past the element,
  two indices, out of range and missing guard, rand_mode off, unrolled foreach) and
  `t_dvs_global_state_index_unsup`. t_constraint_dist_randmode_frozen passes.
- Goldens: in `t_dvs_unsup.v` `HandleQueueIndex.k` is now `rand` (a state index is
  supported); line 184's message is the new random-index one; both `.out` updated.
- Regression: default set + `t_dvs_*` (339 tests), 4 failures = `sa-after-fails.txt` minus
  dist_randmode_frozen. dv-solve untouched, so its ctest/pytest were not rerun.
- **Moved to Track 4 (VA):** a key into an associative array of handles. Such an array is
  not a slot today (`dvsHandleClassp`), so its objects have no part registered; that is
  VA's work, and only the GAP-19 tests need it.

## Track 3: array members of rand structs (flips struct_complex)
Verilator only, with no runtime change: `newArgp` already emits `this->s2.arr` paths.

- **Refusals that fire:**
  - Check:223 (`checkRandElement`, a member of a struct of type `int$[]`);
  - Check:296-302 (`checkAssocPath` requires a `VarRef` base).
- **Hidden refusals:**
  - `structUnsupported` (Build:3326-3345);
  - `structMembers` drops array members (Build:524);
  - `arrayId`, `nested()` and `dynElemp` fall back to STATE.
- **Steps:**
  1. Key `m_arrayIds` and `m_nesteds` by `ArrayKey{AstVar*, path of Steps}` instead of `AstVar*`.
     - Add `randPathBase()`, shared by Build and Check. It peels `StructSel` and constant fixed `ArraySel` down to a rand `VarRef`.
     - Add `keyDTypep(key)` and use it wherever `varp->dtypep()` is assumed (Build:1269, 1320, 3078, 3086).
  2. `arrayId` routes rand struct-member paths to `randArrayId`. Non-rand member arrays stay STATE, cached by key.
  3. Whole-struct ownership:
     - In `addVars`, rand array members register as problem arrays.
     - `varCount` and `memberOffset` give array members no problem variables, so the scalar members' offsets stay right.
  4. Check:
     - Lift Check:218-226, Check:296, the foreach dyn branch (Check:926) and `dynElemp`, plus `checkNestedForeach` for `s6.mix_arr[3][]`.
     - Keep refusing:
       - member arrays in site or inline parts;
       - member arrays of handles, structs, or assoc arrays of arrays;
       - member arrays reached through a non-constant index;
       - randc members;
       - rand_mode on a struct that has array members (new message).
  5. The constant-key assoc member (`s4.arr["one"]`) needs no new lowering. `assocElem` handles it once `arrayId` resolves the member.
- Tests:
  - New `t_dvs_struct_member_array`, covering:
    - dyn and queue members;
    - a constrained `size()`;
    - int and string assoc keys;
    - a `[3][]` member;
    - a scalar member next to an array member, to check offsets;
    - a non-rand member array that keeps its value;
    - an unconstrained array member that is still randomized;
    - `sa[1].q[i]`.
  - New `t_dvs_struct_member_array_unsup`.
  - In `t_dvs_unsup.v:290` (`Unpacked`), switch to a member that is still refused, and update both goldens.
- Risks:
  - Missing a cast that assumes a `VarRef` (Check:585, 607, 837, 926, 958; Build:1110, 3061).
  - `memberOffset` errors.
  - A rand array member left unregistered is never randomized, because `__VBasicRand` skips owned structs.
- Effort: 3-4 d.

### SM status (2026-11-28)
- Done; t_constraint_struct_complex passes. 341 tests: 3 failures (assoc_class_member, dyn_size_class, global_arr_nested), no regressions.
- Beyond the plan (~1 d extra): fixed-size members of elements of dyn/queue/assoc arrays of structs (`s_dyn_arr[i].arr[j]`). Each element's member becomes its own problem array via `vlDvsField`/`vlDvsLeaves` (`Field`, `Arg::elem`, `structFields`, `fieldIndex`, `fieldElem` in Build).
- Keys: `ArrayKey{var, path}`, `memberArrayKey()`, `keyDTypep()`, `newPathp()`; shared `dvsRandPathBase()` / `dvsMemberArrayUnsupported()`. Check: `checkMemberArray`, `checkElemSels`, `checkFieldElem`, `isLoopFrom`.
- Still refused (t_dvs_struct_member_array_unsup): member arrays of handles/structs/assoc-of-arrays; reached through a random, state or out-of-range index; used whole (reduction, inside, unique); non-constant index into a fixed member of an array element; rand_mode on a struct with array members; in `randomize() with` on a class with rand handles; randc members.
- Deferred: a dyn/queue/assoc member inside elements of another one (`q[i].d[j]`), which needs a problem array per element (runtime work). Clear refusal for now.
- Tests: new t_dvs_struct_member_array(_unsup); goldens updated for t_dvs_unsup, t_dvs_default_unsup (Unpacked now uses `lo[int][2]`), t_dvs_nested_array_unsup (new message). `docs/design/dvs_regress_expected.txt` hand-edited (normally regenerated with `--update`).
- Verilator only; dv-solve untouched.

## Track 4: GAP-19 remainder (in this packet; after the constraint-set representation change)
Flips global_arr_nested and assoc_class_member only once all items, including RC, are done. Until then, measure progress with local copies of the two tests that have the randc constraints removed.

| Id | Item | Where | Est. | Depends on |
|---|---|---|---|---|
| VP | Slot paths past a slot-array element (`q[i].b.x`). `importVarId` and dv-solve `follow_path` already handle it; lift Check:603-614. Test `t_dvs_slot_path_elem`. | V | 1 d | - |
| VA | Assoc arrays of handles as slot arrays. Accept `AssocSel` in `dvsIsSlotPath` (Build:3302), `importVarId`, `slotSelector`, `otherObject` and Check:957. Only a foreach loop index becomes a LOOP word; any other key goes to R7. Runtime: a `VlDvsVars` specialisation for assoc arrays of handles, in key order, with a bulk accessor (avoids quadratic cost at rt.cpp:446). A STATE key array for `m_assoc_foreach[i]` (Build:2676). Refuse size constraints. Test `t_dvs_slot_assoc`. | V | 2-3 d | R7 |
| L1 | Several `DVS_PATH_LOOP` words per import path. Today there is at most one (dvs_writer.h:512, dvs_parts.c:42/201/332, dvs_tmpl.c:1587 `vdep`). Unit test `check_two_loops()`. | dv-solve | 1.5-2 d | - |
| L2 | Imports of another object's slot array (`dvs_builder_add_slot_array_import`). Pass loop context to `length`/`live` (dvs_tmpl.c:693, 1541). Put inner sizes behind inactive slots in the shape key (dvs_parts.c:182). Unit test `check_slot_array_imports()`. | dv-solve | 3-4 d | L1 |
| VN | Nested foreach over slot arrays (`foreach (m[i].inner[j])`). Emits two loop words and a slot-array import. Test `t_dvs_slot_nested`. | V | 1.5 d | VP, VA, L2, dv-solve tag |
| VM | Assoc of assoc of handles (`m_assoc_nested[int][bit]`). Flatten to one slot array of leaves plus a STATE key array for each level. Also fixes Check:1014 (key read by position). | V | 2-3 d | VA |
| RC | Randc across objects (Build:3423). Needs its own design, building on GAP-8 randc in dv-solve. | both | 4-6 d (rough) | - |

Track 4 totals about 15-20 d plus RC. That is more than the 1.5-2 weeks in shared-arrays §4.5, because L1 and L2 are new library work.

dv-solve L1 and L2 can run in parallel with the Verilator items VP and VA. They change the image format: stay on v7 if no v7 dv-solve has been tagged by then, otherwise go to v8.

## Proposed order
1. **R7.** It has no dependencies, flips one test, and VA needs it.
2. **SM** (Track 3). Self-contained, flips one test.
3. **SA3.** Then the owner commits, pushes and tags dv-solve.
4. **SA4 and SA5.** Flips dyn_size_class. Default set at 2 failures.
5. Track 4 as its own packet:
   - VP, then VA (Verilator) alongside L1 and L2 (dv-solve);
   - tag dv-solve;
   - VN, then VM;
   - RC last. Its design can start earlier.

Items 1-4 take about 2.5 weeks and leave the two GAP-19 tests. Track 4 adds about 4 weeks.

## Per-step procedure (unchanged from batch F)
- Resource limits: at most 2 agents, one heavy job at a time; make -j8; driver -j8; pytest -n 4 with `ulimit -v 16000000`.
- After each item:
  - Run the default set from `build/dvs-fix/test_regress` with `--with-default-solver=dvs`.
  - Diff it against `build/sa-after-fails.txt` (no regressions).
  - Run dv-solve ctest and pytest against the baseline (5 failed, 1543 passed, 2 errors).
- Update the status line at the top of this file, and `labs-2026-02-plan.md` §3a.
- No commit or push without an explicit instruction.

## Out of scope / separate
- The front-end bug "Member call on object LAMBDAARGREF __Vrandwith_obj" (inline `with { vals.find(x) with (...) }` on a non-rand array). This is not one of the five, but it is a real Verilator bug: file it separately.
- A random index into a handle array (`q[ridx].x`). Owner decision 5.
