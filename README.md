# referenceSystem v10.0

Time systems, Earth orientation and coordinate transformations for satellite
geodesy, in MATLAB with a C/MEX floor. Built on the **IERS Conventions (2010)**
and the unmodified **IAU SOFA** library.

It consolidates three earlier toolboxes — `ecef2eci`, `geodesyToolbox` and
`convertTimeSystem` — into one package with a single set of conventions, one
epoch type, one leap-second authority and one set of frame names.

## Install

Distribution is by **zip archive** or **git repository**. There is no packaged
installer and no `.mltbx`.

```matlab
>> cd <wherever you unpacked or cloned it>/referenceSystem
>> setup_referenceSystem
```

That is the whole procedure. `setup_referenceSystem` is the **one setup** of the
toolbox (the organisation's convention, [`docs/DATA_POOL.md`](docs/DATA_POOL.md)
section 5): it sets **and saves** the path (`savepath` writes the whole current
MATLAB path to the `pathdef.m` in use, not only this entry; pass `Save=false` in
scripts, CI and shared installations), compiles the MEX gateway, builds the
function reference and the help search database — **each step only when it is
out of date or absent** — and **prints where the data come from**: for every file
of `referenceSystem.dataCatalogue` (both Earth orientation series, the NAIF
kernels) where it is published, its format and the folder it is expected in.
**Setup downloads nothing, creates no data folder and stores no data location**
(see [Data](#data)).

```matlab
>> setup_referenceSystem(DataPool="E:\DATAPOOL")  % also report what that folder holds
>> setup_referenceSystem(Save=false)        % this session only, pathdef.m untouched
>> setup_referenceSystem(Verbose=false)     % no summary
>> setup_referenceSystem(Build="always")    % rebuild everything
>> setup_referenceSystem(Build="never")     % report only, build nothing
```

**Add the parent folder to the path, never `+referenceSystem` itself.** A folder
whose name begins with `+` is a namespace folder and is never on the path — that
is what makes it a namespace. `setup_referenceSystem` removes it if it finds it
there.

A build failure never stops setup: the path is the one thing it must get right,
and a toolbox on the path with no gateway still gives a working namespace,
readable help and an error that names the missing piece. The two build steps,
`referenceSystem.buildMex` and `referenceSystem.buildDocumentation`, are also
callable directly; `referenceSystem.runTestSuite` is the engine
`runTest_referenceSystem` drives and returns results without judging them.

### Working from git

The repository holds **sources only**; every artefact is built locally and is
listed in `.gitignore`. The MEX binary in particular is never committed: it is
platform-specific, so a committed one is wrong for most people who clone, and
wrong *silently* on the platform it was built for once the C sources move on.
Setup compares a content digest of the C sources (`referenceSystem.mexSourceDigest`)
with the one recorded when the binary was built and rebuilds when they differ —
which works only because the binary is local.

The generated function reference **is** committed, deliberately, so that it can
be read from a web view of the repository without a MATLAB session. Setup
regenerates it when a help block is newer, and a test asserts it has a section
for every function in the package.

For a release archive, `git archive` gives the right contents for free:

```bash
$ git archive --format=zip --prefix=referenceSystem/ -o referenceSystem_v<version>.zip HEAD
```

See `html/referenceSystem_installation.html` for requirements, the Help browser
files, and removal.

## Tests

```matlab
>> runTest_referenceSystem                  % the fast test tier; writes referenceSystem_testReport.txt
>> runTest_referenceSystem("deep", DataPool="E:\DATAPOOL")   % plus the realdata and speed tests
```

`runTest_referenceSystem` is the **one test entry point** (`referenceSystemCiGate`
through 8.x): it calls `setup_referenceSystem(Save=false)`, runs a tier, judges the
run and puts the path back. The 3.x download options of setup (`Fetch`,
`KernelSet`, `KernelSpan`, `TestData`, `Downloader`, `TestDataSources`), 4.x's
`MovePool` and 6.x's `DataFolder` are refused with
`referenceSystem:setup_referenceSystem:optionRemoved`, which names what replaces
each. The NAIF MICE toolkit, which the `realdata` tests use, is detected and never
installed; see `docs/DATA_POOL.md` section 6.4, and section 6.5 for what changed
in 9.0.

One further instrument ships beside the suite and is **not** part of the toolbox
API: `tests/profileRotationCall.m`. It profiles a single-epoch
`rotationItrsToGcrs` call, times the time-scale chain against a set of untouched
control functions, and writes a report that it can later read back as its own
baseline. Run it from a folder you can write to, with the `tests` folder on the
path:

```matlab
>> before = profileRotationCall('Output', "profileBefore.txt");
>> after  = profileRotationCall('Output', "profileAfter.txt", 'Baseline', before);
```

Absolute times are meaningful only against a baseline recorded on the same host
and MATLAB release; the report records both and marks the comparison unsafe if
either moved. Call counts per rotation are exact and host-independent.

## Data

The data are yours to place, by hand or with the one function that downloads. It
runs only when you call it, with the absolute folder to fill:

```matlab
>> pool = "E:\DATAPOOL";                      % your own folder; it must exist
>> referenceSystem.downloadData(DataPool=pool)            % everything, ~840 MB, size stated first
>> referenceSystem.downloadData("EOP", DataPool=pool)     % the two EOP series, ~9 MB
>> referenceSystem.downloadData("SPICE", DataPool=pool, Set="minimal", Span="short")  % ~33 MB
>> referenceSystem.dataCatalogue()            % what each file is, offline
```

**Every function takes absolute paths, and nothing looks a data folder up**
(since 9.0, `docs/DATA_POOL.md` section 1). `readEop`, `readEphemeris`,
`readImu1b`, `readInterpolant` and `writeInterpolant` take the absolute path of
a file; the four readers also take a bare file name that `which` finds on the
MATLAB path (since 9.1). Any other relative name is refused
(`referenceSystem:<function>:pathNotAbsolute`), not resolved against the current
folder. Data never go into the toolbox. If you
keep them below one folder, the pool, it is laid out by product: kernels in
`<pool>/SPICE`, Earth orientation series in `<pool>/EOP`.
`referenceSystem.dataPool` is an **optional helper** that returns the absolute
pool root and spells the two product folders:

1. `referenceSystem.dataPool(DataPool=...)` checks and returns the folder you name;
2. `referenceSystem.dataPool()` returns the folder the environment variable
   `DATAPOOL` names (Windows: `setx DATAPOOL E:\DATAPOOL`);
3. otherwise a refusal, `referenceSystem:dataPool:noDataPool`.

You call it yourself and pass the result on; no function calls it for you, nothing
is stored and nothing is created. The shared preference `astrobayer/dataPool` of
3.1 to 8.x, `dataPool(folder)` and `dataPool("reset")` are gone. The two EOP tables
committed to `data/` are part of the repository and stay there; nothing downloads
into `data/`.

## Layout

The common layout of every astrobayer toolbox (ci-admin `docs/REPO_LAYOUT.md`):

```
+referenceSystem/          the code (one namespace; private/ holds the MEX gateway when built)
setup_referenceSystem.m    the one setup
runTest_referenceSystem.m  the one test entry point
README.md  CHANGELOG.md  HANDOVER.md  CLAUDE.md  LICENSE  THIRD_PARTY_NOTICES.md  info.xml
codeAnalyzerConfiguration.json   the Code Analyzer rules codeIssues reads
docs/      DATA_POOL.md, the reference manual (PDF) and the five development guides
html/      the Help-browser pages; the function reference is generated
examples/  three runnable MATLAB scripts and a C example of the public API
tests/     the MATLAB test classes; data/ (fixtures), c/ (the standalone C suites)
tools/     auditPackage.py (the static gate), buildReferenceManual.py
mex/       the C floor: rsCore, rsApi, the gateway, SOFA and the IERS transcriptions
data/      the two committed Earth orientation tables
```

## Documentation

| File | Contents |
|---|---|
| `html/referenceSystem_installation.html` | zip and git, build artefacts, requirements, the Help browser |
| `html/referenceSystem_gettingStarted.html` | the namespace, the two data types, workflows |
| `html/referenceSystem_functionReference.html` | **generated** from the help blocks by `referenceSystem.buildDocumentation` |
| `html/referenceSystem_accuracy.html` | every approximation, measured, and when it matters |
| `html/referenceSystem_migration.html` | v1 → v2 names, the four behaviour changes, and the names changed in 7.0.0 |
| `examples/` | three runnable scripts and a C example of the public API |
| `HANDOVER.md` | **single point of truth** for the design, the workflow and the rules |

Never edit the function reference by hand. Edit the help block and build again
— or just run setup, which notices:

```matlab
>> referenceSystem.buildDocumentation
```

### Other documents

| File | What it holds |
|---|---|
| `HANDOVER.md` | **The single point of truth** — design, decisions, obligations, revision log, open items |
| `CHANGELOG.md` | What changed per version, from 9.1.1 on (earlier: the revision log in `HANDOVER.md`) |
| `docs/CODING_GUIDE.md`, `docs/VALIDATION_GUIDE.md`, `docs/DOCUMENTATION_GUIDE.md`, `docs/WORKFLOW_GUIDE.md` | The four development guides |
| `docs/BEST_PRACTICE.md` | The lessons this project paid for, as a template for future work |
| `LICENSE` | MIT, and what it does and does not cover |
| `THIRD_PARTY_NOTICES.md` | Third-party components, their terms, and the notices SOFA and IERS require |
| `docs/referenceSystem_manual.pdf` | Generated reference manual: theory, philosophy, installation, guides, accuracy, API |
| `html/*.html` | Browsable help, registered with the MATLAB Help browser |

## Licence

**MIT** — see `LICENSE`. Copyright (c) 2026 Matthias Weigelt.

The MIT grant covers this project's own code and documentation: the
`+referenceSystem/` package, the C sources at the top of `mex/`, the test
suite, the build and audit scripts, and the written documentation. **It does
not cover the third-party software and data distributed with it** — SOFA, the
IERS Conventions routines and the reference fixtures keep their own terms.
Those are listed with their licences, and with the statements SOFA and the
IERS Conventions licences require of a derived work, in
`THIRD_PARTY_NOTICES.md`.

### Licences and third-party code

| Component | Location | Terms |
|---|---|---|
| **IAU SOFA** | `mex/sofa/` | Unmodified. SOFA Software Licence; see the notice in each source file. Redistribution requires the notices to be retained. |
| **IERS Conventions software** | `mex/iers/` | Ported from the published Fortran, arithmetic byte-intact. The routines carry an `iers` prefix to satisfy clause 3(c) of the IERS Conventions Software Licence, which requires renaming a modified routine. Licence text in `mex/iers/IERS_CONVENTIONS_LICENSE.txt`. |
| **IGN Helmert tables** | `+referenceSystem/itrfParameters.m` | Published transformation parameters, transcribed and verified row by row against the source. |

The SOFA sources are **never modified**. Where a published IERS Fortran routine
had to be transcribed to C, the transcription is validated by differencing
against the compiled original over 2001 epochs spanning 1960–2100, not against
the single test case in its own header.

## Quick start

```matlab
file  = fullfile(fileparts(which("setup_referenceSystem")), "data", "eopc04.1962-now");
eop   = referenceSystem.readEop(file);          % a path: readEop searches nothing
utc   = referenceSystem.daySecondToEpoch([57754 43200], "UTC");  % MJD, s of day
rItrs = [6378137; 0; 0];                        % m, 3xN, one column per epoch
vItrs = [0; 0; 0];                              % m/s
[R, Rdot] = referenceSystem.rotationItrsToGcrs(utc, 'Eop', eop);
[rGcrs, vGcrs] = referenceSystem.applyRotation(R, Rdot, rItrs, vItrs);
```

The committed C04 series begins in 1962, before UTC had leap seconds, so each
interpolation warns `preUtcRowsIgnored` once; the rows before 1972 are not used.

`R` is `3x3xN` pages. The inverse is the transpose: use `invertRotation`, or
`applyRotation(..., 'Inverse', true)`. Apart from that one option, no function
takes a direction option: the direction is part of the name.

## Layers

| Layer | What it owns | Examples |
|---|---|---|
| **L0** | time scales, epochs, constants | `convertTimeScale`, `mjdToEpoch`, `j2000NanosecondsToEpoch`, `epochTo`, `leapSecondTable`, `fundamentalArguments` |
| **L1** | Earth orientation data | `readEop`, `interpolateEop`, `subdailyEopCorrection`, `zonalTideEopCorrection` |
| **L2** | ITRS ↔ GCRS | `cipCoordinates`, `earthRotationAngle`, `rotationItrsToGcrs`, `applyRotation` |
| **L3** | terrestrial realizations | `itrfParameters`, `convertItrf`, `applyHelmert7`, `applyMolodensky` |
| **L4** | coordinate representations | `cartesianToGeodetic`, `cartesianToEnu`, `geodeticToUtm`, `geoidUndulation` |
| **L4b** | rotation algebra | `rotationX/Y/Z`, `rotationFromQuaternion`, `eulerSequenceFromRotation` |
| **L5** | orbit, attitude, navigation | `rotationGcrsToOrbitFrame`, `orbitSunGeometry`, `interpolateQuaternions`, `integrateAttitude` |
| **L5e** | ephemerides and the BCRS | `barycentricBodyState`, `geocentricBodyState`, `readEphemeris`, `gcrsToBcrs` |
| **L5f** | body-fixed frames | `bodyRotationElements`, `rotationIcrfToBodyFixed` |
| **L6** | dispatch and infrastructure | `convertCoordinates`, `buildMex`, `buildDocumentation`, `runTestSuite`, `downloadData` |

`help referenceSystem` lists every function grouped this way; `lookfor` works
because every help block carries a `KEYWORDS` line.

## Accuracy in one paragraph

For an absolute Earth-fixed ↔ inertial rotation the error is set by the **EOP,
not by this toolbox**: about 1.5–2 mm at the surface for an IERS C04 series.
Every algorithmic term is at least an order smaller. The rotation reproduces the
SOFA cookbook to 2.6e-15 (5e-4 µas); the equinox and CIO routes agree to
4.4e-16 rad continuously; `geodeticToCartesian` matches PROJ 9.5.1 bit for bit;
UTM closes its round trip to 7.4e-4 m; SLERP tracks real GRACE-FO attitude to
4.4e-6 rad at 2 s gaps. Full budget in `html/referenceSystem_accuracy.html`.

## Things that will surprise a v1 user

1. Every call is now `referenceSystem.`-qualified and camelCase, so **every v1
   call site fails immediately** as an undefined function. Deliberately loud.
2. `R` returns `3x3xN` pages instead of `Nx9`; the `reshape` idiom is gone.
3. `ApplySubdailyCorrection` (v1 `ApplyTidalCorrections`) **defaults to
   `true`**, so results differ from v1 by about 15 mm unless explicitly disabled.
4. The `status` output is **gone entirely**. SOFA conditions surface as MATLAB
   warnings and errors. `info` is diagnostics, not a status code.
5. The default ellipsoid is **GRS80**, not WGS84.
6. Every epoch from **2029 onward raises a dubious-year warning** on the bundled
   SOFA leap-second table.

## Scope and limitations

- **In scope:** time scales, EOP, ITRS↔GCRS with derivatives, ITRF realizations,
  coordinate representations, rotation algebra, orbit and attitude kinematics.
- **Added after v2.0** (Part H of the handover): the interpolated (Chebyshev)
  CIP mode, EOP partial derivatives, barycentric frames, planetary ephemerides
  through NAIF MICE, planetary body-fixed frames.
- **Upgrading to 7.0:** 7.0.0 renamed functions, options and output fields and
  deleted the old names outright, so old call sites fail loudly. The list is in
  `html/referenceSystem_migration.html` and in the handover's revision 1.266.
- **Not ever:** force models, orbit determination filters, navigation filters.
  This toolbox supplies frames and kinematics; the dynamics belong elsewhere.
- **No geoid grid is bundled** (licensing and size). `geoidUndulation` documents
  the expected format and errors outside its grid rather than returning NaN.
- **The leap-second table is frozen at 2017-01-01.** Check IERS Bulletin C and
  supply an override before operational use.
- **The tests run in two tiers**, through the one test entry point. A pull
  request runs the **fast** tier, `runTest_referenceSystem()`: committed files
  only, no network, no data folder. The **deep** tier,
  `runTest_referenceSystem("deep", DataPool="E:\DATAPOOL")` or the `tier` input
  of the CI workflow, adds the tests tagged `realdata` (the eight tests against
  JPL's SPICE through MICE and the kernels in `<pool>/SPICE`, and one real
  download of the EOP series) and `speed`; a realdata test skips, naming what
  is missing, when its data are absent.

---

*referenceSystem v10.0*
*Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)*
