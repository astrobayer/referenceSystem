# The data pool: how and where every toolbox stores its data

The organisation's convention, approved by the owner on 2026-11-28. Sections 1-5 are
copied verbatim from `toolboxInstaller/DATA_POOL_CONVENTION.md` and are the same in every
astrobayer repository; section 6 is this toolbox's own.

## 1. One root

All data of all toolboxes live below one folder, the **pool**. Each product is stored
once, in one folder, whichever toolbox documents it or reads it.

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

| Folder below the pool | Content | Owner (documents it) | Also read by |
|---|---|---|---|
| `EOP/` | IERS EOP 20 C04, finals2000A | referenceSystem (`downloadData`) | NonGravForces, orbitintegration |
| `SPICE/` | NAIF kernels: de440s, de440, pck, moon, sb441, **gm_de440.tpc, de421.bsp** | referenceSystem (`downloadData`) | NonGravForces, orbitintegration |
| `SpaceWeather/` | SW-All.csv, `Dst/`, `F30/` | NonGravForces | orbitintegration |
| `IGRF/` | IGRF-14 coefficients | NonGravForces | |
| `CERES/EBAF/` | CERES EBAF fluxes | NonGravForces | |
| `EarthRadiationPressure/` | GROOPS Earth-radiation grids | NonGravForces | |
| `GRACEFO/L1B/RL04/<yyyy>/<yyyy-mm-dd>/` | GRACE-FO Level-1B, one folder per day | gracefoReading | timeSeriesPreparation, lgdToolbox, NonGravForces, orbitintegration |
| `GRACEFO/L1A/RL04/<yyyy>/<yyyy-mm-dd>/` | GRACE-FO Level-1A | gracefoReading | timeSeriesPreparation |
| `GRACEFO/LRI1B/AEI_v52/<yyyy-mm>/` | AEI LRI1B | gracefoReading | orbitintegration |
| `GRACE/L1B/JPL/RL02/<yyyy>/<yyyy-mm-dd>/` | GRACE Level-1B (gets a day folder) | gracefoReading | timeSeriesPreparation |
| `AOD1B/<RL06\|RL07>/<yyyy>/` and `AOD1B/RL06/tides/` | 6-hourly AOD1B and its tide set | orbitintegration | |
| `ITSG/operational/<sat>/<product>/<yyyy>/` | TU Graz kinematic and reduced-dynamic orbits, attitude, non-conservative forces | NonGravForces | timeSeriesPreparation, gracefoReading, orbitintegration |
| `Swarm/DNSxPOD/<yyyy>/`, `TOLEOS/<dataset>/<yyyy>/` | thermospheric densities | NonGravForces | orbitintegration |
| `GravityField/` | everything gravity-field: `TN/`, `DDK/`, `static/` (all ICGEM static models), `series/<name>/` (ICGEM and ITSG series), `series/GAX/`, `loveNumbers/`, `mascon/`, `GravIS/` | shAnalysis | lgdToolbox, orbitintegration |
| `Tides/<model>/` | ocean and atmospheric tide models (`graz/<MODEL>`, `desai/`, FES2014b, EOT11a) | orbitintegration | lgdToolbox |
| `ESAESM/` | ESA Earth System Model | by hand (no server) | lgdToolbox, orbitintegration |
| `COSTG/softwareComparison/` | the COST-G benchmark | orbitintegration | |
| `DEM/CopernicusGLO90/` | Copernicus GLO-90 tiles | lgdToolbox | |
| `ETOPO/2022/`, `NaturalEarth/`, `GSHHG/2.3.7/` | relief and coastlines | geoMap | |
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

## 4. One documenting toolbox per product

Each product is documented by exactly one toolbox, its owner: section 6 of that toolbox
names the source, the files and the folder. A toolbox that reads another's product
points to the owner's section 6. No setup downloads anything. The one download function
is `referenceSystem.downloadData`, which you call yourself: with no arguments it
downloads all of referenceSystem's products (EOP, SPICE), or only the products you name.

## 5. What a setup does

With no arguments, every setup:

1. puts the toolbox on the path and saves it (`Save=true`; CI passes `Save=false`);
2. builds everything it compiles (MEX gateways) and registers its documentation;
3. checks the pool. For every product the toolbox reads, it prints whether it is there,
   and for each missing one where to download it, which files, and the folder below the
   pool where they go (and whether to unpack them). Without a pool it prints how to set
   `DATAPOOL`. Missing data never make the setup fail.

The tests that run on every change use only small excerpts committed to the
repository. The tests that read the full data in the pool (tag `realdata`) and the
speed tests (tag `speed`) run only when you start them, and a realdata test skips
when its data are absent.

## 6. This toolbox's products

`referenceSystem` is the foundation of the pool: it owns the two products every other
toolbox's frames, epochs and ephemerides rest on. `referenceSystem.dataFolder` resolves
the pool in the order of section 1 and spells the two product folders; no other file in
the toolbox composes a pool path.

### 6.1 Pool resolution (`referenceSystem.dataFolder`, v5.0)

| Rule | Source | `location.source` |
|---|---|---|
| 1 | `dataFolder(DataPool = path)`, or setup's `DataPool` (alias `DataFolder`) | `"argument"` |
| 2 | environment variable `DATAPOOL` | `"DATAPOOL"` |
| 3 | shared preference `astrobayer/dataPool`, written by `dataFolder(path)` and by `setupReferenceSystem(DataPool = path)` | `"preference"` |
| 4 | none: error `referenceSystem:dataFolder:noDataPool` | - |

`dataFolder("reset")` removes the shared preference. The one-release fallbacks of 3.1 and
4.0 - the retired preference `referenceSystem/dataFolder` and `READING_DATA_POOL`, with
their warning `referenceSystem:dataFolder:legacySource` - are removed in 5.0 (D136): a
leftover of either is ignored. Because `DATAPOOL` outranks the preference, the 3.0
warning `referenceSystem:dataFolder:preferenceOverridesPool` is retired too.

### 6.2 Products this toolbox documents

`referenceSystem.dataCatalogue()` is the authority for every row below (source, file,
folder, size, SHA-256); this table is the same catalogue, and
`TestDispatch/dataCatalogue_provenance_dataPoolSectionSixIsTheCatalogue` keeps the two in
step. Nothing is unpacked: every file is used as published. `setupReferenceSystem()` prints
each row as `[ok]` or `[missing]`, with the source and folder of a missing one.

| Folder | File | From | Size | Selected by | Licence |
|---|---|---|---|---|---|
| `EOP/` | `eopc04_20.1962-now` (IERS EOP 20 C04) | https://hpiers.obspm.fr/iers/eop/eopc04/eopc04.1962-now | 5.2 MB, grows daily | default | IERS data product, its own terms |
| `EOP/` | `finals2000A.all` (IERS Rapid Service) | https://maia.usno.navy.mil/ser7/finals2000A.all | 3.8 MB, grows daily | default | IERS data product, its own terms |
| `EOP/` | `eopc04_14_IAU2000.62-now` (EOP 14 C04) | https://hpiers.obspm.fr/iers/eop/eopc04_14/eopc04_IAU2000.62-now | not measured | `Series` only | IERS data product, its own terms |
| `EOP/` | `eopc04_20_12h_dPsi_dEps.1984-now` | https://hpiers.obspm.fr/iers/eop/eopc04/eopc04_12h_dPsi_dEps.1984-now | not measured | `Series` only | IERS data product, its own terms |
| `SPICE/` | `de440s.bsp` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/spk/planets/de440s.bsp | 32 726 016 B | Set `minimal`, Span `short` | NAIF/JPL, its own terms |
| `SPICE/` | `pck00011.tpc` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/pck/pck00011.tpc | 131 226 B | Set `orientation` | NAIF/JPL, its own terms |
| `SPICE/` | `pck00011_n0066.tpc` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/pck/pck00011_n0066.tpc | 132 183 B | Set `orientation` | NAIF/JPL, its own terms |
| `SPICE/` | `moon_pa_de440_200625.bpc` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/pck/moon_pa_de440_200625.bpc | 12 863 488 B | Set `orientation` | NAIF/JPL, its own terms |
| `SPICE/` | `moon_de440_250416.tf` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/fk/satellites/moon_de440_250416.tf | 19 478 B | Set `orientation` | NAIF/JPL, its own terms |
| `SPICE/` | `sb441-n16.bsp` | https://ssd.jpl.nasa.gov/ftp/eph/small_bodies/asteroids_de441/sb441-n16.bsp | 645 727 232 B | Set `all` | JPL SSD, its own terms |
| `SPICE/` | `de440.bsp` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/spk/planets/de440.bsp | 119 799 808 B | Set `minimal`, Span `full` | NAIF/JPL, its own terms |
| `SPICE/` | `gm_de440.tpc` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/pck/gm_de440.tpc | 12 406 B | every Set | NAIF/JPL, its own terms |
| `SPICE/` | `de421.bsp` | https://naif.jpl.nasa.gov/pub/naif/generic_kernels/spk/planets/a_old_versions/de421.bsp | 16 790 528 B | Set `all` only | NAIF/JPL, its own terms |

None of these files is redistributed with the toolbox (`THIRD_PARTY_NOTICES.md`).
`gm_de440.tpc` and `de421.bsp` are orbitintegration's needs; `de421.bsp` is a different
generation from DE440 and must never be furnished beside it (decisions D15, D110).

**Fetching them (this toolbox's one exception to section 4, D11 of the plan of
2026-11-29, here D135).** Place the files by hand, or call
`referenceSystem.downloadData()`: every default row above, about 840 MB on a first run,
the size stated before the first transfer, every file already there skipped (a kernel
only when its SHA-256 matches the catalogue, an EOP series when younger than 7 days).
`downloadData(["EOP", "SPICE"])` selects products; `Set`, `Span` and `Series` select
rows. It refuses when no pool is set. Nothing else in the toolbox calls it: no setup,
no test that runs on a pull request, no workflow.

### 6.3 Products this toolbox reads from others

None. The two EOP tables committed in `data/` are pinned copies tracked by git for the
CI gate, not pool products; see `data/README.md`.

### 6.4 Test data

The tests that run on every change read only files committed to the repository: the two
EOP tables in `data/` (pinned copies, see `data/README.md`) and the fixtures in
`test/fixtures/`, among them the JPL HORIZONS state vectors with the request URL of each
body in the file's header. No excerpt is cut from a pool product.

The tests that read the pool carry the tag `realdata`: eight compare against JPL's SPICE
through the NAIF MICE toolkit and the kernels in `SPICE/` (`de440s.bsp`, `de421.bsp`,
`pck00011.tpc`), and one downloads the two EOP series into a scratch folder. They run
only when started (`referenceSystemCiGate(Suite="realdata")`, or the `tier` input of the
CI workflow) and skip when MICE or their kernels are absent. **MICE** is software, not
data: setup detects it (`status.toolkit`) and never installs it. Get it from
<https://naif.jpl.nasa.gov/naif/toolkit_MATLAB.html> and add its `src/mice` and `lib`
folders to the path.

### 6.5 Old folders

`<pool>/Ephemeris/spice/` (kernels orbitintegration fetched before the convention) is no
longer read or reported (5.0, D136), and `setupReferenceSystem(MovePool=true)` is refused
with `optionRemoved`. Move any kernel still there into `SPICE/` by hand; `downloadData`
does not read the old folder either, so a kernel that is only there is fetched again.
