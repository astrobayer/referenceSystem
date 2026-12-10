# SPICE kernels for the fast tier (D141)

These three files let the kernel-backed tests run on every pull request
(ci-admin CI_GUIDE D-27). Before D141 each of those tests read the user's data
pool, so no pull request ever ran the MICE path of `readEphemeris`,
`barycentricBodyState`, `geocentricBodyState`, `bodyRotationElements` or
`rotationIcrfToBodyFixed`.

| File | Bytes | SHA-256 | What it is |
|---|---|---|---|
| `de440s.bsp` | 105472 | `7f422d53c97842d4037cb3bacbd6132662157ef4bd9ddc3aa373ed851f763682` | excerpt of NAIF's `de440s.bsp` |
| `sb441-n16.bsp` | 27648 | `77a4177e40f542779de193e1b847157dd52747001ff9d9d18554b9d18e61e938` | excerpt of JPL's `sb441-n16.bsp` |
| `pck00011.tpc` | 131226 | `3dff7b1dbeceaa01f25467767d3fa25816051c85d162d1edf04acb310ee28bb1` | NAIF's `pck00011.tpc`, unchanged |

`TestEphemeris/spiceFixtures_contract_digestsAreTheRecordedOnes` holds the
files to this table. `.gitattributes` marks the folder binary, so a Windows
checkout does not rewrite the text kernel's line ends and change its digest.

## How the excerpts were made

`make_spice_excerpts.py` (Python standard library only) cut them on 2026-12-10
from the source files whose SHA-256 `referenceSystem.dataCatalogue` records:

```
python3 test/fixtures/spice/make_spice_excerpts.py <folder with the two .bsp> test/fixtures/spice
```

A second run produces the same bytes.

- **The coefficients are copied, not refitted.** For each segment of the source,
  the excerpt keeps the whole type 2 records that cover a window of 10 days
  either side of four epochs (TDB): JD 2451544.5, 2457023.5 and 2460676.5 (the
  epochs of `horizonsVectors.txt`) and JD 2460000.5 (MJD 60000, used by
  `readEphemeris_contract_onlyTheLiveSetAnswers`). Each excerpt segment keeps
  the source segment's name, body, centre and frame.
- **The comment area is the original, byte for byte.** `readEphemeris` reads the
  ephemeris generation from it, so the excerpts name DE440 and DE441 exactly as
  the full files do.
- **MICE was not used to write them.** MICE N0067 has no SPK or DAF writer
  (`cspice_spkw02`, `cspice_spksub` and `cspice_dafbna` are absent), so the
  script writes the DAF records directly.

## Checked against the full kernels

- In the sandbox, with spiceypy 8.4.0 (CSPICE N0067): at 0, 12.3, 50 and 87.7
  per cent of every excerpt segment's span, `spkgeo` returns the same state
  from the excerpt as from the full kernel, bit for bit (224 + 256 states).
  At the end of a segment's span the two differ: there the full kernel answers
  from the following record. No test evaluates a segment's last instant.
- Outside the windows the excerpts refuse, as SPICE does for any epoch without
  coverage.
- `TestEphemeris/spiceFixtures_reference_excerptsEqualThePoolKernels` (realdata
  tier) repeats the comparison in MATLAB against the kernels of the user's pool.

## Terms

NAIF's planetary kernels and JPL's small-body kernel are products of NASA/JPL,
distributed without restriction; see `THIRD_PARTY_NOTICES.md`.
