# `data/` — the committed tables only; downloads go to the data pool

**Where every product lives, who fetches it, its host, size and licence, and
the test data: [`docs/DATA_POOL.md`](../docs/DATA_POOL.md).** That file is the
organisation's data-pool convention (sections 1-5, the same in every
astrobayer repository) followed by this toolbox's products (section 6).

**Nothing is downloaded into this folder.** Every file the toolbox fetches goes
to the shared data pool, by product: SPICE kernels to `<pool>/SPICE`, Earth
orientation series to `<pool>/EOP` (decisions D133 and D134). `referenceSystem.dataFolder`
resolves the pool root - an explicit argument, `DATAPOOL`, the shared preference
`astrobayer/dataPool`, and for one release the retired `referenceSystem/dataFolder`
and `READING_DATA_POOL` - and refuses when none is set; it never falls back to here.

**What this folder holds is committed and stays:** `eopc04_20.1962-now` and
`finals2000A.all`, pinned copies tracked by git so that the CI gate needs to
fetch only the kernels. They are not downloads, nothing writes them, and setup
lists them as `committed` beside the pool's series.

**Kernels stay out of git, wherever they are.** `.gitignore` still refuses
kernel extensions here as a guard: the files are third-party data that are not
ours to redistribute, they are reissued by their publishers so a committed copy
goes stale silently, and they are large enough to make a hand-over archive
unusable. `sb441-n16.bsp` alone is about 650 MB against a toolbox of roughly two.

**Record the filename and a digest in the result, never the file.** That is the
same rule D15 applies to kernel pairing and the one `mexSourceDigest` applies to
the C sources: identity travels, bulk does not.

## Where the files come from

**`referenceSystem.dataCatalogue` is the single authority for the URLs, sizes
and SHA-256 digests of the kernels and the Earth orientation series** (D135).
This file deliberately does not repeat them. A prose table that no code reads is
how handover section H.7.1 came to carry a wrong host for `sb441-n16.bsp` across
four sessions (obligation O26); the catalogue is executable, so it is checkable,
and `docs/DATA_POOL.md` section 6.2 is held to it by a test.

```matlab
referenceSystem.dataCatalogue()                         % what there is, offline
referenceSystem.downloadData()                          % everything, size printed first
referenceSystem.downloadData("SPICE", Set = "minimal")  % selected kernels
setupReferenceSystem()                                  % [ok]/[missing] per file
```

Setup downloads nothing (docs/DATA_POOL.md section 5); `downloadData` is the one
function that does, and it skips a kernel already present with its catalogued
SHA-256.

There are **two axes**, because there are two independent questions.

| `Set` — how much content, **accumulating** | |
|---|---|
| `minimal` | the planetary ephemeris and `gm_de440.tpc` (~33 MB) |
| `orientation` | adds the PCK, the lunar orientation and the lunar frame kernel |
| `all` | adds `sb441-n16.bsp` (~646 MB) and `de421.bsp` (~17 MB). It means all. |

| `Span` — which issue of the ephemeris | |
|---|---|
| `short` | `de440s.bsp`, 1849–2150, ~33 MB. Ample for anything GRACE-era. |
| `full` | `de440.bsp`, 1550–2650, 119.8 MB (measured 2026-11-30) |
| `both` | both files; `downloadData`'s default |

`de440s.bsp` and `de440.bsp` are the **same integration** over different
intervals, so they agree where they overlap; holding both is a deliberate choice
`downloadData` offers (D114). That is why the span is a separate option and
not another step in the set. `de421.bsp` is a different generation and is never
furnished beside them.

Handover section H.7.1 keeps the narrative — the toolkit-version trap in
`pck00011.tpc`, and why `codes_300ast_20100725.bsp` is the wrong file even though
it is the one NAIF's asteroid directory contains — and `dataCatalogue` carries
both as `Note` rows so they travel with the download rather than beside it.

## What to hand over instead of a kernel

A kernel cannot be uploaded to a review session and does not need to be. What
carries the information is small and textual:

- `cspice_dafec` on the kernel's comment area — it names the planetary
  ephemeris the file expects, which is D15's pairing check;
- `cspice_spkobj` — the body identifiers and their coverage intervals;
- the HORIZONS fixture `test/fixtures/horizonsVectors.txt`, whose header records
  every request;
- the measured DE440−DE441 residual required by §H.7.5.
