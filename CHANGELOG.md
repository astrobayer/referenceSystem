# Changelog — referenceSystem

What changed per version, newest first. Versions before 9.1.1 are recorded in the
revision log of `HANDOVER.md` (one row per revision, with the version it shipped).


## [10.1.0] - 2026-12-21

Messaging (ci-admin `docs/OPTIONS_STANDARD.md` R8; the owner, 2026-12-21: "Adopt for all
messaging in all repos the attached function for messaging. fileID and showOnScreen become
Options in every function that prints messages on the screen"). Every message goes through
`referenceSystem.internal.logbook`, carried word for word from ci-admin `options/`: on screen
when `ShowOnScreen` (default true) and into the file `FileID` (default -1, none) names.
`downloadData` takes the two options through its schema, `setup_referenceSystem` and
`runTest_referenceSystem` through their arguments blocks; `optionSet(target, "-doc")` prints its
table through logbook. Nothing changes for a caller who gives neither. New carried files
`+referenceSystem/+internal/logbook.m`, `tests/tLogbook.m`; `tests/tOptionsConformance.m` 1.3.0
(R8). Three slow points move to the deep tier (the fast job had passed A8's 8-min stop): `rotationAlgebra_reference_matchesSpice`, `runTestSuite_contract_reportIsWrittenAndWellFormed`, `toolbox_layering_noFunctionCallsUpward`, each naming a fast representative. HANDOVER rev. 1.289.

## [10.0.3] - 2026-12-21

CI only: the pull-request job runs on ci-actions v3.1.0 with `records-only: CHANGELOG.md`.
A commit that changes only `CHANGELOG.md` since MATLAB last ran green on the pull request runs
the static script and skips MATLAB. No function changes (HANDOVER rev. 1.288).

## [10.0.2] - 2026-12-19

The reference manual `docs/referenceSystem_manual.pdf` is reproducible: it is dated by
`buildDate` of `toolboxVersion.m` (`SOURCE_DATE_EPOCH`, which reportlab takes for the dates and
the file identifier), and reportlab is pinned in `tools/docs-requirements.txt`. The CI script
rebuilds it and compares its document with the committed one (`tools/pdfSame.py`: the objects
and their inflated streams; the deflate bytes follow the runner's zlib). No function changes
(HANDOVER rev. 1.287).

## [10.0.1] - 2026-12-19

The common entry helper `optionsEntry` 1.3.0 (ci-admin #69): a call that gives only small
name-value pairs, or only a stamped options struct, is answered from a memo of what the
engine returned for the same input. No result changes (HANDOVER rev. 1.286).

## [10.0.0] - 2026-12-18

Every name-value option goes through the common options engine of the astrobayer
toolboxes (ci-admin `docs/OPTIONS_STANDARD.md`; HANDOVER rev. 1.285). Breaking: option
names are exact, and a wrong option raises `referenceSystem:options:<kind>`.

### Added

- `referenceSystem.optionSet(target, ...)`: the options of any function as one complete,
  checked, stamped struct; `"-doc"` prints them. Every function with options takes
  name-value pairs, that struct, or both (pairs win).
- The carried files `+referenceSystem/private/optionsEngine.m`,
  `+referenceSystem/+internal/optionsEntry.m`, `tests/tOptionsEngine.m`,
  `tests/tOptionsConformance.m`.

### Changed

- 70 functions take their options through the engine. Option names are matched exactly; a
  wrong option is `referenceSystem:options:unknownName`, `badType`, `badSize`,
  `badRange`, `notAllowed` or `badValue` instead of MATLAB's validator identifiers.

- `Convention`, `Ellipsoid` and `SourceEllipsoid` are options (`string | struct`) and part of the stamp; a number for them is `referenceSystem:options:badType`. `Ephemeris`, EOP structs and interpolants are data, passed as before.

## 9.1.2 — 2026-12-14

PATCH: the CI job `hosted` for the developers (ci-admin `docs/CI_GUIDE.md` D-29), and
the two build fixes its first run on GitHub's machines called for. No function,
option or error identifier changes.

### Fixed

- **Linux and macOS builds gave results that differed from Windows in the last bits.**
  `buildMex` now passes `-ffp-contract=off` to GCC and clang, so a multiply and an add
  are no longer fused into one FMA instruction. Measured on Linux before the fix:
  SOFA's fundamental arguments `l` and `F` differed by up to 5.8e-13 rad in 217 and 62
  of 799 epochs. The next `setup_referenceSystem` rebuilds the gateway by itself.
- **A gateway built with Microsoft Visual C++ had no OpenMP.** `rsDeltaAt` in
  `mex/rsCore.c` used `min` and `max` reduction clauses (OpenMP 3.1), which Visual C++
  cannot build; the build then fell back to the serial one without saying so in the
  setup summary. The two worst status codes are now found by a serial pass after the
  parallel loop. Results are identical (checked against the previous source on 200000
  epochs, serial and with OpenMP).

### Changed

- `.github/workflows/ci.yml` runs the fast tier on GitHub's machines (Ubuntu and
  Windows) for a pull request from the fork of a member of the organisation, and by
  hand with the input `hosted`. The owner's pull requests run on A8 as before.

## 9.1.1 — 2026-12-12

PATCH: the file layout every astrobayer toolbox shares (ci-admin `docs/REPO_LAYOUT.md`).
No function, option or error identifier changes.

### Changed

- `HANDOVER_referenceSystem.md` is `HANDOVER.md`.
- The five guides (`BEST_PRACTICE.md`, `CODING_GUIDE.md`, `DOCUMENTATION_GUIDE.md`,
  `VALIDATION_GUIDE.md`, `WORKFLOW_GUIDE.md`) and the reference manual
  `referenceSystem_manual.pdf` are in `docs/`.
- The Help-browser pages are in `html/` (was `doc/`); `info.xml` points there and
  `referenceSystem.buildDocumentation` writes there.
- The example scripts are in `examples/` (was `doc/examples/`).
- The tests are in `tests/` (was `test/`), their fixtures in `tests/data/` (was
  `test/fixtures/`), the standalone C suites in `tests/c/`.
- `auditPackage.py` and `buildReferenceManual.py` are in `tools/`.
- New `CHANGELOG.md` and `CLAUDE.md`; the README follows the common skeleton.
