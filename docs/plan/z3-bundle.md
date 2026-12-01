# Bundling Z3 in place of bitwuzla

Investigation for plan step 2 (`docs/plan/labs-2026-02-plan.md`, "### 2. Z3
replaces bitwuzla"). Nothing in the recipe was changed. Evidence and logs are in
`build/z3-investigate/`. Date: 2026-11-29.

## Summary

**Superseded by the owner decision below (build Z3 from source per target).**
Original recommendation: switch to Z3. Take `bin/z3` from the `z3-solver` PyPI wheel,
pinned to `z3-solver==4.15.4.0` on every platform. Build Z3 4.15.4 from source
only for `manylinux_2_28_aarch64`. Drop bitwuzla, gmp, mpfr, meson and the
python-venv completely, with no option to keep them.

- **Z3 is the more compatible solver, measured on 244 randomization tests**
  (`t_randomize*`, `t_constraint*`, `t_std_randomize*`, SMT back-end, release
  v5.055-labs.2026.01.3):

  | Solver | Passed | Failed | Wall time (-j8) |
  |---|---|---|---|
  | bundled bitwuzla 0.9.1 | 238 | 6 | 117 s |
  | z3 4.15.4 (wheel) | **244** | **0** | 135 s |
  | z3 5.4.1 (wheel) | 243 | 1 | 128 s |

  Bitwuzla rejects SMT-LIB that Verilator emits: it printed 4,611
  `expected at least 2 arguments to 'and', got 1` errors and was spawned
  4,766 times. Z3 was spawned 165 times.
- **4.15.4 is the newest version whose wheels cover nearly every target.**
  Every wheel from 4.15.8 to 5.4.1 is `manylinux_2_27_x86_64` and
  `manylinux_2_38_aarch64`, so it can't run on `manylinux2014` or on either
  aarch64 container. 4.15.5 to 4.15.7 have no Linux wheels. Z3 5.x does not
  compile on manylinux2014 at all, because it needs `<format>` (GCC 13), and
  that image has GCC 10.
- **The one gap is `manylinux_2_28_aarch64`.** No wheel of any version runs
  there. The `manylinux2014_aarch64` wheel of 4.13.0 is mislabelled: it really
  needs GLIBC_2.34. Z3 4.15.4 builds from source with that image's
  gcc-toolset-14. It took 202 s at -j8 here (x86_64 build as a stand-in).
- **The switch also fixes two existing bugs:**
  - The macOS release's `bin/bitwuzla` loads
    `/Users/runner/work/_temp/ecwork/release/verilator/lib/libbitwuzla.0.dylib`
    by absolute path, so bundled SMT is very likely broken on users' Macs.
  - The GMP licence text is missing from the tarballs (LGPL).
- **Effort: about 1 day** for Linux and macOS (recipe edits 3-4 h, local
  docker builds of the five Linux targets 2-3 h, one CI run and fixes 2 h).
  **Add 0.5 day** if Windows bundles `z3.exe` too.
- **CI time: 2 to 4 minutes faster per job**, because the gmp → mpfr →
  bitwuzla chain is on the critical path. `manylinux_2_28_aarch64` is about
  5 to 8 minutes slower, but that job is not the longest one in the run.

## Decision (owner, 2026-11-29): build Z3 from source for each target

This replaces the wheel recommendation above. Each release builds `bin/z3` in
the same image and with the same toolchain as Verilator. Every target is then
built and tested the same way, with no PyPI dependency and no mislabelled
wheels. The wheel findings in §1 stay as the fallback.

**Version: `z3-4.15.4` on every target**, pinned by tag. It is the newest
version that builds on `manylinux2014_x86_64`; 4.15.8 and 5.x need `<format>`,
which that image's GCC 10 lacks (§2). Moving to 5.x waits until manylinux2014
is dropped. A different version per target isn't worth the extra
"which z3 did you have?" in bug reports. It is the same version as the wheel
that passed 244/244 (§3).

**Build** (the flags measured in §2): Release, static libz3, the executable
only (`--target shell`), and no bindings or tests. Install `bin/z3` and
`share/licenses/z3/LICENSE.txt`. Per platform:

| Target | Toolchain | Link | Measured / expected |
|---|---|---|---|
| `manylinux2014_x86_64` | devtoolset GCC 10 | system libstdc++, as built | built here, 162 s at -j8; GLIBC 2.14 / GLIBCXX 3.4.19 |
| `manylinux_2_28_x86_64`, `_2_34_x86_64` | gcc-toolset-14 | same | 2_28 built here, 202 s |
| `manylinux_2_28_aarch64`, `_2_34_aarch64` | gcc-toolset-14 | same | not built on aarch64 (no qemu here); first real check is CI |
| macOS arm64 | Apple clang, `CMAKE_OSX_DEPLOYMENT_TARGET` as for Verilator | libc++ | not built here |
| Windows (MinGW, UCRT64) | MinGW GCC | `-static` like `verilator_bin.exe`, so there's no `libstdc++-6.dll` | not built here; Z3 supports MinGW builds, but this is the main unknown |

Check after install, on every target: `echo '(check-sat)' | bin/z3 -in`
prints `sat`; `ldd`/`otool -L`/`objdump -p` shows only system libraries; and
on Linux, the highest GLIBC version is at most the image's.

**Recipe changes:** as in §4, except the `build.sh` `fetch_z3()` wheel helper:
- `CMakeLists.txt`: replace the python-venv/gmp/mpfr/bitwuzla
  ExternalProjects with a single `ExternalProject_Add(z3 URL
  https://github.com/Z3Prover/z3/archive/${Z3_SHA}.tar.gz ...)`. Use the CMake
  args above, with `BUILD_COMMAND cmake --build . --target shell -j N` and an
  install step that copies `z3` and `LICENSE.txt`. `Z3_TAG`/`Z3_SHA` comes
  from `build.sh`, replacing `-DBITWUZLA_TAG`. `option(WITH_Z3 ON)` on every
  platform, including MinGW. Verilator does not need `DEPENDS z3`, because
  configure only records `--with-solver`, so the two build in parallel.
- `scripts/build.sh`: `z3_sha="$(ec_input_get z3 resolved_sha)"`, passed as
  `-DZ3_SHA`; drop meson/ninja; drop the Cygwin gmp/mpfr DLL copy.
- `build-inputs.yaml`, `linux-post-install.sh`, `deps/`, `build-local.sh`,
  pacman script, `ci.yml` example, smoke test, docs: as in §4.

**CI time:** this adds a Z3 build to every job, about 7-10 min on GitHub's
4-vCPU runners (extrapolated, not measured), in place of the 2-4 min
gmp → mpfr → bitwuzla chain. That is about +4 to +7 min per job. Jobs run in
parallel, so a run gets that much longer, not 7× that. The fix is
an `actions/cache` of the Z3 install, keyed on image + Z3 SHA + the CMake
args, which makes the step near zero on a hit. The jobs come from
`edapack/edapack-common/.github/workflows/build-release.yml@v1`, so the cache
would go there (or into a pre-build hook it offers). It's optional, and can
come after the first release.

**Effort: about 1.5-2 days.**
- CMake ExternalProject and `build.sh`: half a day.
- Local docker builds of the three x86_64 Linux images, the smoke test, and
  the 244-test comparison rerun with the from-source z3: half a day.
- CI iterations for aarch64, macOS and Windows, which can't be built here:
  half a day to a day, most of it Windows.

**Order:** Linux and macOS first. If the Windows build is still fighting back
after half a day, ship Windows without a bundled solver for this release, as
it ships today (models still default to `z3 --in` from PATH), and finish it
afterwards.

## Corrections to the plan sketch

| Claim in the plan | Finding |
|---|---|
| Latest release is `z3-5.3.3` (2026-10-29) | GitHub's "latest" flag is still on 5.3.3, but 5.4.0 (11-10) and 5.4.1 (11-11) are out and not marked as pre-releases. A `latest-release` policy would resolve to 5.3.3. Pin a tag instead. |
| Prebuilt Linux binaries need glibc >= 2.31 | The release zips are `x64-glibc-2.39` and `arm64-glibc-2.38`. The wheels need GLIBC 2.26 (x86_64) or 2.38 (aarch64) from 4.15.8 on. |
| Linux builds run on manylinux2014 (glibc 2.17) | There are five Linux targets (`ci.yml`): `manylinux2014_x86_64`, `manylinux_2_28` and `_2_34` on x86_64, and `manylinux_2_28` and `_2_34` on aarch64. All five ship as tarballs. The tightest are 2014 for x86_64 (glibc 2.17, libstdc++ GLIBCXX_3.4.19) and `2_28` for aarch64 (glibc 2.28, GLIBCXX_3.4.25). |
| Build from source with `-DZ3_BUILD_LIBZ3_SHARED=OFF -DZ3_BUILD_EXECUTABLE=ON` | These flags still work (`Z3_BUILD_LIBZ3_SHARED` is the legacy spelling of `BUILD_SHARED_LIBS`). Z3 ≥ 4.15.8 fails on manylinux2014 (`array_decl_plugin.cpp:20: fatal error: format: No such file`). 5.x also needs CMake ≥ 3.26; the images ship 4.x, so that is fine. |
| 15-25 min per platform | At -j8 here: 5.3.3 took 233 s and 4.15.4 took 202 s (2_28) or 162 s (2014). On 4-vCPU runners, estimate 7-10 min. With wheels, only one target builds Z3. |
| Only the Cygwin branch hard-codes `--with-solver=bitwuzla` (~L297) | **The Unix/macOS branch does too, at L328.** Both have an unconditional `DEPENDS bitwuzla` (L294, L325). So `-DWITH_BITWUZLA=OFF` already breaks Linux, and only MinGW (L284) uses `VERILATOR_SOLVER_ARG`. Cygwin is not a CI target at all. |
| Quoting of `z3 --in` | The Unix branch's `CONFIGURE_COMMAND` is a CMake list with no shell, so `"--with-solver=z3 --in"` reaches configure as one argv. The MinGW and Cygwin branches use `bash -c "..."`, so the value needs inner single quotes there: `'--with-solver=z3 --in'`. `src/Makefile_obj.in:146` then does `-DDEFENV_VERILATOR_SOLVER='"$(CFG_WITH_SOLVER)"'`, which is upstream's own default form. |
| Solver found through PATH | Correct. The runtime uses `execvp` (`verilated_random.cpp:303`) or `CreateProcessA(nullptr, cmdline)` (L371), and both search PATH. |
| Windows: keep unbundled, configure `z3 --in` | Even without configuring, models already default to `z3 --in`: `verilated.cpp:113` uses it when `VM_SOLVER_DEFAULT` is unset, and the Windows release's `verilator_bin.exe` has no solver baked in. So a z3 on PATH works today. The smoke test skips SMT on Windows because `-V` shows an empty `VERILATOR_SOLVER`. |

## 1. Getting Z3 per platform

Every `z3-solver` wheel contains a standalone `z3_solver-<v>.data/data/bin/z3`.
It is linked only against libstdc++, libm, libgcc_s, (libpthread) and libc, and
does not need `libz3.so`.

Measured with `readelf -d` / `readelf -V`. Each binary was also run in each
x86_64 container with a bit-vector query (`sat ((x #x0f))`).

| Wheel | GLIBC max | GLIBCXX max | Size (stripped) | Runs on |
|---|---|---|---|---|
| 4.15.4 `manylinux2014_x86_64` | 2.14 | 3.4.19 | 22.5 MB (19.2) | 2014, 2_28 and 2_34 x86_64 (all ran it) |
| 5.4.1 `manylinux_2_27_x86_64` | 2.26 | 3.4.22 | 29.3 MB (25.6) | 2_28 and 2_34. On 2014 it fails: `GLIBC_2.26 not found`, `GLIBCXX_3.4.22 not found` |
| 4.15.4 `manylinux_2_34_aarch64` | 2.34 | 3.4.29 | 19.7 MB | 2_34_aarch64 (its glibc and libstdc++ read from the image: 2.34+, GLIBCXX_3.4.29) |
| 5.4.1 `manylinux_2_38_aarch64` | 2.38 | 3.4.32 | 23.7 MB | neither aarch64 container |
| 4.13.0 `manylinux2014_aarch64` | **2.34** (mislabelled) | 3.4.29 | 29.5 MB | 2_34 only |
| 4.12.2 `manylinux2014_aarch64` (2023) | 2.17 | 3.4.19 | 18.5 MB | 2_28 too, but 3.5 years old |
| 4.15.4 `macosx_13_0_arm64` | minos 13.0 | libc++ / libSystem only | 25.7 MB | our macOS release has minos 15.0 (`verilator_bin`), so yes |
| 4.15.4 `win_amd64` | `z3.exe` imports MSVCP140, VCRUNTIME140, VCRUNTIME140_1 | n/a | 17.9 MB | yes, if the three MSVC runtime DLLs that the wheel carries in `z3/lib/` ship next to it |

- **libstdc++.** The wheel binary uses the system libstdc++, unlike our own
  binaries, which link the newer parts statically through the gcc-toolset
  nonshared library. 4.15.4 x86_64 needs GLIBCXX_3.4.19, which is exactly
  CentOS 7's and so meets the oldest glibc we claim (2.17). 4.15.4 aarch64
  needs 3.4.29, which RHEL 9 / glibc 2.34 systems have, matching the tarball's
  `2_34` name.
- **Newest version per aarch64 container.**
  - `manylinux_2_34_aarch64`: 4.15.4.
  - `manylinux_2_28_aarch64`: none newer than 4.12.2.
  - Choice: build only that target from source, at the same 4.15.4 (recommended,
    one version everywhere), or pin 4.12.2 everywhere (too old), or ship that
    tarball without z3 (users fall back to PATH).
- **pip gotcha.** `pip download --platform manylinux_2_28_x86_64` does *not*
  match a `manylinux_2_27` or `manylinux2014` wheel (pip 24.0: "from versions:
  none"). Pass the wheel's exact tag, or several `--platform` flags.
- **The wheel has no licence file**, only `License: MIT License` in METADATA.
  Fetch `LICENSE.txt` from the tag.
- **The release zips are not usable on any Linux target**: they need glibc
  2.39 (x64) or 2.38 (arm64).

## 2. From-source build (fallback), measured

The build is in docker, executable only, with a static libz3 and no bindings
(`build/z3-investigate/build-z3.sh`):
`-DCMAKE_BUILD_TYPE=Release -DZ3_BUILD_LIBZ3_SHARED=OFF -DZ3_BUILD_EXECUTABLE=ON
-DZ3_BUILD_TEST_EXECUTABLES=OFF -DZ3_BUILD_{PYTHON,JAVA,DOTNET}_BINDINGS=OFF
-DZ3_INCLUDE_GIT_{HASH,DESCRIBE}=OFF`, then `cmake --build -j8 --target shell`.
Host: 32 cores, so these numbers are at -j8.

| Version / image | Wall time | `bin/z3` (stripped) | GLIBC / GLIBCXX max | NEEDED |
|---|---|---|---|---|
| 5.3.3, manylinux_2_28_x86_64 (gcc 14) | 233 s | 41.2 MB (36.1) | 2.26 / 3.4.22 | libstdc++, libm, libgcc_s, libpthread, libc |
| 5.3.3, manylinux2014_x86_64 (gcc 10) | **fails** | n/a | n/a | needs `<format>` |
| 4.15.4, manylinux_2_28_x86_64 | 202 s | 34.9 MB | 2.14 / 3.4.22 | same |
| 4.15.4, manylinux2014_x86_64 | 162 s | 33.5 MB | 2.14 / 3.4.19 | same |

Comparison: the bitwuzla bundle in the 2_28_x86_64 release is 11.3 MB
uncompressed and 3.8 MB gzipped. That is `bin/bitwuzla` (77 KB) plus
`lib64/` (9.8 MB: libbitwuzla*, gmp, mpfr .so/.a/.la) plus headers and
gmp/mpfr info and docs. Its GLIBC max is 2.14.

The 4.15.4 wheel's z3, stripped, gzips to 9.0 MB, so the tarball grows by about
5 MB (from 20.6 MB, about 25%). The 5.4.1 wheel's z3 gzips to 12.1 MB.
Separately, `bin/verilator_bin_dbg` (30.6 MB) ships in the Linux tarball today.
Dropping it would more than pay for z3.

## 3. Verilator with Z3

Set-up:
- Release v5.055-labs.2026.01.3 for `manylinux_2_28_x86_64` (SMT is its default
  back-end).
- `test_regress` taken by `git archive` of its source commit 7ce82b56 from the
  verilator-integ clone, read-only.
- Command: `driver.py -j8` over the 244 tests that match
  `t_(randomize|constraint|std_randomize)*`.
- The solver was chosen with `VERILATOR_SOLVER=<wrapper>`, a wrapper that logs
  each spawn and then execs the solver. Z3 has to be on PATH in every run,
  because `driver.py` gates SMT tests on `z3 --help` (`have_solver`).

Logs: `build/z3-investigate/full-{bwz,z3,z3-415}.log`.

Bitwuzla's 6 failures:
- `t_constraint_foreach`, `t_randomize_prepost`, `t_randomize_with_dyn_arr`
  fail with a solver error or a wrong value after one: unary `and`/`or`/
  `bvand`/`bvxor` are rejected.
- `t_constraint_unsat` and `t_constraint_unsat_protect_ids`: the golden `.out`
  files list unsat cores in Z3's order.
- `t_randomize_uniform_bitcount`: JSD 5.48 > 2.5.

Z3 5.4.1's 1 failure: `t_constraint_dist_randmode_frozen` at line 925 (`got=70
exp=5`). Verilator declares a non-rand member (`m.nf`) as a solver variable, so
a `dist {5, 70}` lets the solver choose either value.
- Z3 5.4.1 always picks 70.
- Z3 4.15.4 and bitwuzla pick 5.
- This is a Verilator or test issue that depends on which model the solver
  returns, not a Z3 defect. Worth a look on `dvs-integ`.

**Performance.** The suite takes about the same time with either solver, so it
is not a benchmark. Compiling dominates, and bitwuzla's failing tests stop
early. Single runs of the models bitwuzla fails:

| Test | z3 5.4.1 | bitwuzla |
|---|---|---|
| `t_randomize_uniform_bitcount` | 0.48 s | 5.66 s |
| `t_randomize_with_dyn_arr` | 0.49 s | 0.16 s (wrong result) |
| `t_constraint_foreach` | 9.89 s | 0.04 s (solver error) |

There is no evidence that Z3 is slower on the cases that work.

## 4. Recipe changes

All paths are relative to the repo root.

- **`build-inputs.yaml`**
  - Replace the `bitwuzla` entry with:
    `- name: z3` / `repo: https://github.com/Z3Prover/z3` /
    `policy: tag:z3-4.15.4`.
  - The resolver is git-only (ls-remote to a SHA), which is fine. `_strip_v`
    turns the tag into `version` = `4.15.4`, so the manifest records it and
    `input_overrides` `{"z3":"z3-4.15.4"}` keeps working.
  - The wheel version is `${version}.0`.
  - Rewrite the header comment (L19-21): say why the pin is 4.15.4 (the last
    version with manylinux2014 x86_64 and 2_34 aarch64 wheels), and do not
    use `latest-release`.
- **`scripts/build.sh`**
  - L43-45: drop the meson and ninja install; PyYAML stays.
  - L78-81: replace `bwz_sha` with `z3_ver="$(ec_input_get z3 version)"` and
    `z3_sha=...`.
  - Add `fetch_z3()`, modelled on `build_dv_solve()`. It picks the wheel tag
    from the platform:
    - x86_64 Linux: `manylinux2014_x86_64`
    - `manylinux_2_34_aarch64`: `manylinux_2_34_aarch64`
    - macOS: `macosx_13_0_arm64`
    - MinGW: `win_amd64`
  - In `fetch_z3()`, run
    `python3 -m pip download --no-deps --only-binary=:all: --platform $tag
    --python-version 3.12 --implementation py --abi none
    "z3-solver==${z3_ver}.0" -d $WORK_DIR/z3`.
  - Then `python3 -m zipfile -e` the wheel, and copy `*/data/bin/z3` (or
    `z3.exe` plus `z3/lib/{msvcp140,vcruntime140,vcruntime140_1}.dll`) into
    `$release_root/bin`.
  - Copy `LICENSE.txt` into `share/licenses/z3/`, from
    `https://raw.githubusercontent.com/Z3Prover/z3/$z3_sha/LICENSE.txt`.
  - Finally, check with `echo '(check-sat)' | bin/z3 -in`, which must print
    `sat` (skip it when cross-tagged).
  - For `EC_IMAGE_NAME=manylinux_2_28_aarch64`: fetch
    `https://github.com/Z3Prover/z3/archive/<sha>.tar.gz`, then build it with the
    flags in §2.
  - MSYS2's python may lack pip: add `mingw-w64-ucrt-x86_64-python-pip` to
    `scripts/msys2-packages.txt`. Alternatively, have the helper read the
    URL and sha256 from `https://pypi.org/pypi/z3-solver/<v>/json` with
    `urllib`, which needs only python3.
  - L171: change `-DBITWUZLA_TAG` to `-DWITH_Z3=ON`.
  - L183-190: drop the Cygwin `cyggmp-`/`cygmpfr-` DLL copy.
- **`CMakeLists.txt`**
  - Delete L18 (`BITWUZLA_TAG`), L61-101 (the option and version logic) and
    L104-267 (the python-venv, gmp, mpfr and bitwuzla ExternalProjects).
  - Add `option(WITH_Z3 ON)`, which sets the solver argument:
    - `VERILATOR_SOLVER_ARG` as `"'--with-solver=z3 --in'"` for the bash
      branches;
    - a separate list-form value, `"--with-solver=z3 --in"`, for the Unix
      branch.
  - L294 and L325: remove `DEPENDS bitwuzla`. Z3 is placed by `build.sh`, and
    configure does not need the binary when given `--with-solver`.
  - L297 and L328: use the variable instead of `--with-solver=bitwuzla`.
  - MinGW (L284) then also gets `z3 --in` when `WITH_Z3` is on.
- **`scripts/linux-post-install.sh`**: delete L18-41 (bitwuzla's internal libs
  and the `lib/` to `lib64/` merge). Stripping `bin/*` also strips z3
  (29 → 25.6 MB for 5.4.1). The patchelf rpath on z3 is harmless.
- **`deps/gmp-6.3.0.tar.xz`, `deps/mpfr-4.2.2.tar.xz`**: delete.
- **`scripts/build-local.sh`**: drop the `bwz_tag` argument and the
  bitwuzla-latest lookup. The script also passes `vlt_latest_rls` and
  `bwz_latest_rls`, which `build.sh` no longer reads; it is stale beyond this
  change.
- **`scripts/create-pacman-package.sh`**
  - L28, L62: change "with Bitwuzla" to "with Z3".
  - L33-35, L70-72: drop the gmp and mpfr depends.
  - Add `MIT` to the licence list.
  - Nothing calls this script; consider deleting it.
- **`.github/workflows/ci.yml`** L62: change the override example to
  `{"z3":"z3-4.15.4"}`.
- **`tests/run_smoke_test.sh`** L155-161: assert that
  `command -v z3` resolves into `$VLT_ROOT/bin`, so a system z3 can't mask a
  missing bundle. On Windows, once `z3 --in` is configured, the SMT smoke test
  starts running there too.
- **Docs**
  - `docs/launch/README.md:96-97` says "The bundled SMT solver stays bitwuzla".
  - `docs/plan/labs-release-plan.md:380`.
  - `docs/launch/try-it.md:11`.
  - `docs/blog/dvs-series-outline.md` already assumes Z3.
  - Release notes in `releases/<tag>.yaml`.

**CI time per job**, from the 2026-11-13 run 43520097639. Each figure is the
solver chain on the critical path before Verilator, measured from the log
timestamps:

| Job | gmp → bitwuzla today | With wheel | Change |
|---|---|---|---|
| manylinux_2_28_x86_64 | 3 m 31 s | under 15 s | about −3 m |
| manylinux2014_x86_64 | 2 m 21 s | under 15 s | about −2 m |
| manylinux_2_28_aarch64 | 2 m 15 s | from source, estimated 7-10 m on 4 vCPU | +5-8 m (job is 15.5 m; the run's longest job is 2_28_x86_64 at 20.8 m) |
| macos-arm64 | 4 m 02 s | under 15 s | about −4 m |
| windows | 0 (no solver) | under 15 s if bundled | about 0 |

## 5. Risks

- **Licensing.**
  - Z3 is MIT; ship `share/licenses/z3/LICENSE.txt`.
  - Today the tarballs ship bitwuzla (MIT, with CaDiCaL/SymFPU inside) and
    GMP (LGPLv3/GPLv2) and MPFR (LGPLv3) as shared libraries. Only MPFR's
    `COPYING*` is included, with no GMP or bitwuzla licence text. That is an
    existing compliance gap, which the switch removes.
- **Windows.** Wheel `z3.exe` is an MSVC build: no `libstdc++-6.dll` on PATH,
  which matches the reason `verilator_bin.exe` is linked `-static`. It needs
  three MSVC runtime DLLs beside it in `bin/`. Their app-local deployment is
  allowed. A MinGW-built simv does not load them. **Not run on Windows.**
  Optional: leaving Windows unbundled costs nothing, since models already
  default to `z3 --in`.
- **aarch64 `2_28`.** The only from-source target, so it is the one place a
  Z3 build break would show. It was built here only as an x86_64 stand-in
  (no qemu).
- **Version pin.** 4.15.4 is from Oct 2025. Moving to 4.15.8+ or 5.x needs
  manylinux2014 x86_64 dropped (or from source with GCC ≥ 13) and both aarch64
  targets built from source. Upstream Verilator CI uses distro Z3 (for
  example, Ubuntu 24.04 has 4.8.x), so 4.15.4 is not behind what upstream
  tests against.
- **Keeping bitwuzla as an option: not worth it.** It fails 6 of 244 tests and
  throws thousands of parse errors on Verilator's SMT-LIB. Upstream golden
  files assume Z3's core order. It also brings the gmp/mpfr/meson chain and
  the macOS dylib bug. Users can still point `VERILATOR_SOLVER` at their own
  bitwuzla.

## Not verified

- Wheel `z3` on real aarch64 (no qemu here; checked only by symbol versions),
  on macOS, and on Windows.
- The macOS bitwuzla breakage: inferred from `LC_LOAD_DYLIB`, not run on a Mac.
- Z3 build times on GitHub runners (extrapolated from the 32-core host at -j8).

## Status (2026-11-29)

Recipe changed, uncommitted (see the decision section; the launch kit README
lists the files). Local checks, logs in `build/z3-recipe/`:
- manylinux2014_x86_64: the recipe's `z3` target builds in 197 s at -j8;
  `bin/z3` 4.15.4, 33.5 MB, GLIBC_2.14 at most, system libraries only, `sat`.
- manylinux_2_28_x86_64: full recipe (Verilator `v5.055-labs.2026.01`, no
  topics, + Z3 + post-install); configure gets `--with-solver=z3 --in` as one
  argument (`DEFENV_VERILATOR_SOLVER="z3 --in"`). Smoke test passed: bundled
  z3 found first on PATH, default and `--solver-smt` runs both used it.
- Not checked here: manylinux_2_34, aarch64, macOS, Cygwin; a full
  `build.sh` run (needs edapack-common). First check is CI.
