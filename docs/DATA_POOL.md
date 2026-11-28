# The data pool: how and where every toolbox stores its data

The organisation's convention, approved by the owner on 2026-11-28. Sections 1-5 are
copied verbatim from `toolboxInstaller/DATA_POOL_CONVENTION.md` and are the same in every
astrobayer repository; section 6 is this toolbox's own.

## 1. One root

All data of all toolboxes live below one folder, the **pool**. Each product is stored
once, in one folder, whichever toolbox fetched it or reads it.

Every toolbox resolves the pool the same way, in this order:

1. the `DataPool` argument of the call or setup, if given;
2. the environment variable **`DATAPOOL`**;
3. the MATLAB preference **`astrobayer/dataPool`**, which every setup writes when it is
   given `DataPool`;
4. otherwise an error with an identifier, saying how to set it.

`READING_DATA_POOL`, `ORBITINTEGRATION_DATAPOOL`, the hard-coded `E:\DATAPOOL` and the
per-toolbox preferences (`referenceSystem/dataFolder`, `shAnalysis/dataFolder`,
`geoMap/DataFolder`) are read for one release as fallbacks, with a warning naming the
replacement, and then removed.

Set the pool once, either with a system environment variable (Windows:
`setx DATAPOOL E:\DATAPOOL`) or by passing `DataPool=...` to any one setup.

## 2. One folder per product

A product folder is named after the **product**, never after a toolbox. Inside it, a
time series is split by release, then year, then day or month where it has them:

    <pool>/<Mission or source>/<Product>/<Release>/<yyyy>/[<yyyy-mm-dd> | <yyyy-mm>]/

Upstream file names are kept unchanged. Compressed files stay compressed when the
readers can read them (`.gz`); archives (`.tgz`, `.zip`) are unpacked into the folder
of their day or product, and the archive is not kept.

## 3. The product folders

| Folder below the pool | Content | Owner (fetches it) | Also read by |
|---|---|---|---|
| `EOP/` | IERS EOP 20 C04, finals2000A | referenceSystem (`downloadEop`) | NonGravForces, orbitintegration |
| `SPICE/` | NAIF kernels: de440s, de440, pck, moon, sb441, **gm_de440.tpc, de421.bsp** | referenceSystem (`downloadKernels`) | NonGravForces, orbitintegration |
| `SpaceWeather/` | SW-All.csv, `Dst/`, `F30/` | NonGravForces | orbitintegration |
| `IGRF/` | IGRF-14 coefficients | NonGravForces | |
| `CERES/EBAF/` | CERES EBAF fluxes | NonGravForces | |
| `EarthRadiationPressure/` | GROOPS Earth-radiation grids | NonGravForces | |
| `GRACEFO/L1B/RL04/<yyyy>/<yyyy-mm-dd>/` | GRACE-FO Level-1B, one folder per day | gracefoReading (`fetchL1b`, new) | timeSeriesPreparation, lgdToolbox, NonGravForces, orbitintegration |
| `GRACEFO/L1A/RL04/<yyyy>/<yyyy-mm-dd>/` | GRACE-FO Level-1A | gracefoReading | timeSeriesPreparation |
| `GRACEFO/LRI1B/AEI_v52/<yyyy-mm>/` | AEI LRI1B | gracefoReading | orbitintegration |
| `GRACE/L1B/JPL/RL02/<yyyy>/<yyyy-mm-dd>/` | GRACE Level-1B (gets a day folder) | gracefoReading | timeSeriesPreparation |
| `AOD1B/<RL06\|RL07>/<yyyy>/` and `AOD1B/RL06/tides/` | 6-hourly AOD1B and its tide set | orbitintegration | |
| `ITSG/operational/<sat>/<product>/<yyyy>/` | TU Graz kinematic and reduced-dynamic orbits, attitude, non-conservative forces | NonGravForces | timeSeriesPreparation, gracefoReading, orbitintegration |
| `Swarm/DNSxPOD/<yyyy>/`, `TOLEOS/<dataset>/<yyyy>/` | thermospheric densities | NonGravForces | orbitintegration |
| `GravityField/` | everything gravity-field: `TN/`, `DDK/`, `static/` (all ICGEM static models), `series/<name>/` (ICGEM and ITSG series), `series/GAX/`, `loveNumbers/`, `mascon/`, `GravIS/` | shAnalysis (`fetch*`) | lgdToolbox, orbitintegration |
| `Tides/<model>/` | ocean and atmospheric tide models (`graz/<MODEL>`, `desai/`, FES2014b, EOT11a) | orbitintegration | lgdToolbox |
| `ESAESM/` | ESA Earth System Model | by hand (no server) | lgdToolbox, orbitintegration |
| `COSTG/softwareComparison/` | the COST-G benchmark | orbitintegration | |
| `DEM/CopernicusGLO90/` | Copernicus GLO-90 tiles | lgdToolbox | |
| `ETOPO/2022/`, `NaturalEarth/`, `GSHHG/2.3.7/` | relief and coastlines | geoMap (new fetch) | |
| `Fixtures/<toolbox>/` | test files that are not a public product (excerpts, a private repository's fixture tag) | that toolbox | |
| `cache/<toolbox>/` | derived files, safe to delete | that toolbox | |

Changes this makes to today's folders:
- `Ephemeris/spice/` becomes `SPICE/`.
- `GravityStatic/icgem/` and `GravityTimeVariable/icgem/` become `GravityField/static/` and `GravityField/series/`.
- `AOD/` becomes `AOD1B/`.
- `<sat>/<product>/<yyyy>/` at the pool root becomes `ITSG/operational/<sat>/<product>/<yyyy>/`.
- `RawData/tests/realdata/` is dissolved: each file moves into its product folder (Level-1B days, ITSG files).
- geoMap's `<pool>/geoMap/` becomes `ETOPO/`, `NaturalEarth/` and `GSHHG/`.
- shAnalysis' `tests/test_data/` in the repository becomes `Fixtures/shAnalysis/`.

Each toolbox reads the old folder for one release as a fallback, and a setup offers to
move the files (`MovePool=true`, never by default).

## 4. One owner per product

Each product has exactly one owner, the toolbox whose function fetches it. A toolbox
that needs another toolbox's product calls the owner's fetch function, and only when it
already depends on the owner. It never has a second download of its own. NonGravForces'
own finals2000A download (from datacenter.iers.org) goes, for example, and it calls
`referenceSystem.downloadEop`.

## 5. What a setup does by default

With no arguments, every setup:

1. puts the toolbox on the path and saves it (`Save=true`);
2. builds everything it compiles (MEX gateways) and registers its documentation;
3. fetches every model source it compiles;
4. downloads its **test data** into the product folders, from its
   `tests/data/SOURCES.json` (URL, files, size, SHA-256, licence), skipping files
   already there with the recorded digest;
5. downloads its **bulk data**: every product it owns, at the extent its catalogue
   declares as its default (for an open-ended series, the reference days or months the
   catalogue names, not the whole mission);
6. prints what it did and what it skipped.

Every step has an option to turn it off (`Fetch="none"`, `TestData=false`,
`Build="never"`, ...). A step that downloads asks nothing, but it states the size
before it starts and refuses when the pool is not set.

## 6. This toolbox's products

`referenceSystem` is the foundation of the pool: it owns the two products every other
toolbox's frames, epochs and ephemerides rest on. `referenceSystem.dataFolder` resolves
the pool in the order of section 1 and spells the two product folders; no other file in
the toolbox composes a pool path.

### 6.1 Pool resolution (`referenceSystem.dataFolder`, v3.1)

| Rule | Source | `location.source` |
|---|---|---|
| 1 | `dataFolder(DataPool = path)`, or setup's `DataPool` (alias `DataFolder`) | `"argument"` |
| 2 | environment variable `DATAPOOL` | `"DATAPOOL"` |
| 3 | shared preference `astrobayer/dataPool`, written by `dataFolder(path)` and by `setupReferenceSystem(DataPool = path)` | `"preference"` |
| 4a | retired preference `referenceSystem/dataFolder` (3.1 only, warns `referenceSystem:dataFolder:legacySource`) | `"legacyPreference"` |
| 4b | `READING_DATA_POOL` (3.1 only, warns `referenceSystem:dataFolder:legacySource`) | `"READING_DATA_POOL"` |
| 5 | none: error `referenceSystem:dataFolder:noDataPool` | - |

`dataFolder("reset")` removes both preferences. Because `DATAPOOL` now outranks every
preference, the 3.0 warning `referenceSystem:dataFolder:preferenceOverridesPool` is retired.

### 6.2 Products this toolbox owns

| Folder | File | Fetch function | Host | Size | Selected by | Licence |
|---|---|---|---|---|---|---|
| `EOP/` | `eopc04_20.1962-now` (IERS EOP 20 C04) | `downloadEop("EOP 20 C04")` | hpiers.obspm.fr (IERS EOP Product Centre) | 5.2 MB | `Fetch="eop"`/`"all"` | IERS data product, its own terms |
| `EOP/` | `finals2000A.all` (IERS Rapid Service) | `downloadEop("finals2000A")` | maia.usno.navy.mil (IERS Rapid Service/Prediction Centre) | 3.8 MB | `Fetch="eop"`/`"all"` | IERS data product, its own terms |
| `SPICE/` | `de440s.bsp` | `downloadKernels` | naif.jpl.nasa.gov | 32.7 MB | Set `minimal`, Span `short` | NAIF/JPL, its own terms |
| `SPICE/` | `de440.bsp` | `downloadKernels` | naif.jpl.nasa.gov | ~120 MB (estimate) | Set `minimal`, Span `full` | NAIF/JPL, its own terms |
| `SPICE/` | `gm_de440.tpc` | `downloadKernels` | naif.jpl.nasa.gov | 12.4 kB | Set `minimal` (every set) | NAIF/JPL, its own terms |
| `SPICE/` | `pck00011.tpc`, `pck00011_n0066.tpc` | `downloadKernels` | naif.jpl.nasa.gov | 131 kB each | Set `orientation` | NAIF/JPL, its own terms |
| `SPICE/` | `moon_pa_de440_200625.bpc`, `moon_de440_250416.tf` | `downloadKernels` | naif.jpl.nasa.gov | 12.9 MB, 19 kB | Set `orientation` | NAIF/JPL, its own terms |
| `SPICE/` | `sb441-n16.bsp` | `downloadKernels` | ssd.jpl.nasa.gov | 646 MB | Set `all` | JPL SSD, its own terms |
| `SPICE/` | `de421.bsp` | `downloadKernels` | naif.jpl.nasa.gov | 16.8 MB | Set `all` only | NAIF/JPL, its own terms |

`downloadKernels` is the authority for every kernel URL and size; this table is
derived from it (`referenceSystem.downloadKernels(Set="all", Span="both")` prints it). None of
these files is redistributed with the toolbox (`THIRD_PARTY_NOTICES.md`). `gm_de440.tpc`
and `de421.bsp` are orbitintegration's needs; `de421.bsp` is a different generation
from DE440 and must never be furnished beside it (decisions D15, D110).

**Default extent.** `setupReferenceSystem()` takes `Fetch="all"`, `KernelSet="all"`,
`KernelSpan="both"`: both EOP series and every kernel above, about 840 MB on a first run
(the planned size is printed before the first transfer), nothing on later runs. The two
EOP series grow daily; `downloadEop` refreshes a copy older than 7 days.

### 6.3 Products this toolbox reads from others

None. The two EOP tables committed in `data/` are pinned copies tracked by git for the
CI gate, not pool products; see `data/README.md`.

### 6.4 Test data

`test/data/SOURCES.json` (this repository's test folder is `test/`) lists:

| File | Folder | Size | SHA-256 | Read by |
|---|---|---|---|---|
| `de440s.bsp` | `SPICE/` | 32 726 016 B | `c1c7feea...a49f2` | TestEphemeris |
| `pck00011.tpc` | `SPICE/` | 131 226 B | `3dff7b1d...e28bb1` | TestBodyFrames |

`setupReferenceSystem(TestData=true)`, the default, fetches a missing file, checks its
SHA-256 and keeps it only on a match; a file already there with another digest is
reported and left alone. Both are also kernels of the default fetch, so they cost
nothing extra. **The NAIF MICE toolkit**, which the kernel-backed tests also need, is
software, not data: setup detects it (`status.toolkit`) and never installs it. Get it
from <https://naif.jpl.nasa.gov/naif/toolkit_MATLAB.html> and add its `src/mice` and
`lib` folders to the path; without it those tests skip by assumption.

### 6.5 Old folders

`<pool>/Ephemeris/spice/` (kernels orbitintegration fetched before the convention) is
reported by setup; `setupReferenceSystem(MovePool=true)` moves its kernels into `SPICE/`,
leaving any name already there untouched. `downloadKernels` does not read the old
folder, so a kernel that is only there is fetched again into `SPICE/` unless moved.
