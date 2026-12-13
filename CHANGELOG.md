# Changelog — referenceSystem

What changed per version, newest first. Versions before 9.1.1 are recorded in the
revision log of `HANDOVER.md` (one row per revision, with the version it shipped).

## 9.1.2 — 2026-12-13

PATCH: the CI job `hosted` for the developers (ci-admin `docs/CI_GUIDE.md` D-29).
No function, option, error identifier or source file changes.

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
