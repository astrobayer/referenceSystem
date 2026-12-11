# Setup, tests and data: the same in every toolbox

Approved 2026-11-28; sections 3 to 5 revised 2026-11-30 after the rollout of
`PLAN_USER_DATA_LEAN_CI.md` (no toolbox setup downloads; the user provides the data);
sections 2 to 5 revised 2026-12-01 (every file stays as it was downloaded: no
unpacking, no renaming, no sorting); sections 1, 4 and 5 revised 2026-12-11 (one
`setup_<reponame>.m`, one `runTest_<reponame>.m`, and every function takes the absolute
path of its data: nothing looks a data folder up). This text is `docs/DATA_POOL.md` in
every toolbox repository, the same in each, followed by that toolbox's own product
table (section 6).

## 1. One root, named by the caller

All data of all toolboxes can live below one folder, the **pool**: each product is
stored once, in one folder, whichever toolbox documents it or reads it (sections 2
and 3). The pool is a layout, not a place the code knows:

- **Every function takes absolute paths.** A function that reads, lists, verifies or
  downloads data is given the absolute path of the folder it works on, and for a file
  either its absolute path or a bare file name that MATLAB finds on its path (`which`,
  the current folder included). Anything else - a name with a folder part, a folder
  named relative - is refused with an error (`<toolbox>:path:notAbsolute`), not
  resolved against the current folder.
- **No function looks a data folder up.** No environment variable and no preference is
  read by a function that works on data, and no setup stores a data location. A
  function that needs the pool root (one that composes file names from the layout of
  section 3, or a download function) takes it as `DataPool`, which is required.
- **One optional helper per toolbox**, `<toolbox>.dataPool()`, returns the absolute
  pool root for those who keep one: the `DataPool` argument if given, otherwise the
  environment variable **`DATAPOOL`**, otherwise an error that says how to set it. You
  call it yourself and pass the result on:
  `f = gracefoReading.poolFiles(product, day, DataPool=gracefoReading.dataPool())`.
- **Tests and CI** are the only other reader of `DATAPOOL`: `runTest_<reponame>` hands
  the folder of its `DataPool` option (or the variable) to the tests, which build
  absolute paths from it (section 5).

The preference `astrobayer/dataPool`, which setups wrote through 2026-12-10, is neither
written nor read. `READING_DATA_POOL`, `ORBITINTEGRATION_DATAPOOL`, `REF_DATA_POOL`,
`GEOMAP_DATA_POOL`, the hard-coded `E:\DATAPOOL` and the per-toolbox preferences
(`referenceSystem/dataFolder`, `shAnalysis/dataFolder`, `geoMap/DataFolder`) are not
read either.

To keep one pool on a machine, set a system environment variable once (Windows:
`setx DATAPOOL E:\DATAPOOL`, then restart MATLAB) and use the helper.

## 2. One folder per product, files as downloaded

A product folder is named after the **product**, never after a toolbox. Below it, the
folders are those of the upstream server, so that a download (by hand, `wget -r`, or a
toolbox's `downloadData`) lands where the readers look:

    <pool>/<Mission or source>/<Product>/<Release>/<yyyy>/

**Every file stays exactly as it was downloaded.** Nothing is unpacked, renamed or
sorted into sub-folders:

- upstream file names are kept unchanged;
- compressed files (`.gz`) stay compressed;
- archives (`.tgz`, `.tar.gz`, `.zip`) are kept as they are, in the folder they were
  downloaded to.

The readers open `.gz` files and archives themselves. What they extract from an archive
goes to `<pool>/cache/<toolbox>/<path of the archive below the pool>/` when the caller
named the pool (`DataPool`), is reused while the archive is unchanged, and is safe to
delete; without `DataPool`, or where the pool is not writable, it goes below `tempdir`
instead. Nothing a reader extracts is ever written into a product folder.

## 3. The product folders

| Folder below the pool | Content, as downloaded | Owner (documents it) | Also read by |
|---|---|---|---|
| `EOP/` | IERS `eopc04.1962-now` (EOP 20 C04), `finals2000A.all` | referenceSystem (`downloadData`) | NonGravForces, orbitintegration |
| `SPICE/` | NAIF kernels: de440s, de440, pck, moon, sb441, **gm_de440.tpc, de421.bsp** | referenceSystem (`downloadData`) | NonGravForces, orbitintegration |
| `SpaceWeather/` | SW-All.csv, `Dst/`, `F30/` | NonGravForces | orbitintegration |
| `IGRF/` | IGRF-14 coefficients | NonGravForces | |
| `CERES/EBAF/` | CERES EBAF fluxes | NonGravForces | |
| `EarthRadiationPressure/` | GROOPS Earth-radiation grids | NonGravForces | |
| `ModelSources/<model>/` | model source code (NRLMSISE-00, `nrlmsis2.1.tar.gz`, HWM14, DTM2020) | NonGravForces | |
| `GRACEFO/L1B/RL04/<yyyy>/` | GRACE-FO Level-1B, `gracefo_1B_<yyyy-mm-dd>_RL04.ascii.<noLRI\|LRI\|ACX\|ACX2>.tgz` | gracefoReading | timeSeriesPreparation, lgdToolbox, NonGravForces, orbitintegration, lsqvce |
| `GRACEFO/L1A/RL04/<yyyy>/` | GRACE-FO Level-1A, `gracefo_1A_<yyyy-mm-dd>_RL04.ascii.<noLRI\|LRI\|ACX2>.tgz` | gracefoReading | timeSeriesPreparation, lgdToolbox |
| `GRACEFO/LRI1B/AEI_v54/<yyyy>/` | AEI LRI1B v54, `<yyyy>-month<mm>_RL54_Level1B.tgz` | gracefoReading | orbitintegration |
| `GRACE/L1B/JPL/RL02/<yyyy>/` | GRACE Level-1B, `grace_1B_<yyyy-mm-dd>_02.tar.gz` | gracefoReading | timeSeriesPreparation |
| `AOD1B/<RL06\|RL07>/<yyyy>/` and `AOD1B/RL06/tides/` | 6-hourly AOD1B (`.asc.gz`) and its tide set | orbitintegration | |
| `ITSG/operational/<sat>/<product>/<yyyy>/` | TU Graz kinematic and reduced-dynamic orbits, attitude, non-conservative forces (`.txt.gz`) | NonGravForces | timeSeriesPreparation, gracefoReading, orbitintegration |
| `Swarm/DNSxPOD/<yyyy>/`, `TOLEOS/<dataset>/<yyyy>/` | thermospheric densities | NonGravForces | orbitintegration |
| `GravityField/` | everything gravity-field: `TN/`, `DDK/`, `static/` (all ICGEM static models), `series/<name>/` (ICGEM and ITSG series, `.gfc` files or the series archive as downloaded), `series/GAX/`, `loveNumbers/`, `mascon/`, `GravIS/` | shAnalysis | lgdToolbox, orbitintegration |
| `Tides/<model>/` | ocean and atmospheric tide models (`graz/<MODEL>.zip`, `desai/`, FES2014b, EOT11a) | orbitintegration | lgdToolbox |
| `ESAESM/` | ESA Earth System Model | by hand (no server) | lgdToolbox, orbitintegration |
| `COSTG/softwareComparison/` | the COST-G benchmark | orbitintegration | |
| `DEM/CopernicusGLO90/` | Copernicus GLO-90 tiles | lgdToolbox | |
| `ETOPO/2022/`, `NaturalEarth/` (`ne_10m_coastline.zip`), `GSHHG/2.3.7/` (`gshhg-bin-2.3.7.zip`) | relief and coastlines | geoMap | |
| `Fixtures/<toolbox>/` | test files that are not a public product (excerpts, a private repository's fixture tag) | that toolbox | |
| `cache/<toolbox>/` | derived and extracted files, safe to delete | that toolbox | |

Changes the revision of 2026-12-01 makes to today's folders (no fallback: an unpacked
copy is not read; download the product again or put the archive back):
- `GRACEFO/L1B/RL04/<yyyy>/<yyyy-mm-dd>/` (unpacked day folders) becomes the `.tgz`
  archives in `GRACEFO/L1B/RL04/<yyyy>/`; the same for `GRACEFO/L1A/RL04/` and
  `GRACE/L1B/JPL/RL02/` (`.tar.gz`). The checksum file is no longer renamed.
- AEI LRI1B release v52 (`GRACEFO/LRI1B/AEI_v52/`) is no longer read; release v54
  replaces it: `GRACEFO/LRI1B/AEI_v54/<yyyy>/`, one `<yyyy>-month<mm>_RL54_Level1B.tgz`
  per month, as AEI serves it.
- `Tides/graz/<MODEL>/` becomes `Tides/graz/<MODEL>.zip`.
- `NaturalEarth/ne_10m_coastline.*` and `GSHHG/2.3.7/gshhs_*.b` become the downloaded
  `.zip` archives in the same folders.
- `EOP/eopc04_20.1962-now` becomes `EOP/eopc04.1962-now`, the name the IERS serves.
- Every other file that had to be renamed or moved after the download keeps its
  upstream name and place (section 6 of the owner lists them).

No toolbox reads the folders the revision of 2026-11-30 replaced (`Ephemeris/spice/`,
`AOD/`, ...), and no setup moves files (the option `MovePool` is gone): move a product
to its folder yourself, or download it again.

## 4. One documenting toolbox per product

Each product is documented by exactly one toolbox, its owner: section 6 of that toolbox
names the source, the files, their format and the folder. A toolbox that reads
another's product points to the owner's section 6. No setup downloads anything. Four
toolboxes have a download function. It runs only when you call it, takes the absolute
path of the folder to fill as `DataPool` (required), and writes the files exactly as a
download by hand would (section 2): `referenceSystem.downloadData` (EOP, SPICE),
`shLowLevel.downloadData` (shAnalysis: the ITSG and ICGEM series, TN, DDK, GAX, GravIS,
the Love numbers and CSR's mascons into `GravityField/`), `NonGravForces.downloadData`
(NonGravForces' products) and `gracefoReading.downloadL1b` / `gracefoReading.downloadL1a` /
`gracefoReading.downloadItsg` (the GRACE-FO Level-1B and Level-1A archives from ISDC into
`GRACEFO/L1B/RL04/` and `GRACEFO/L1A/RL04/`, and TU Graz's daily orbit products into
`ITSG/operational/<sat>/<product>/<yyyy>/`).

## 5. One setup and one test entry point

Every repository has exactly two entry points in its root, named after the repository:

**`setup_<reponame>.m`** is the only setup. With no arguments it

1. checks the MATLAB release and the toolboxes this one needs (on the path, with a
   minimum version). A missing one is **never fetched or set up from here**: the setup
   stops with an error that names the repository to clone and the `setup_<reponame>.m`
   to run first;
2. puts the toolbox on the path and saves the path (`savepath`), so it is there in
   every later session. `Save=false` writes nothing to disk and lasts for the session;
   CI and the test entry point pass it;
3. builds everything it compiles (MEX gateways) and registers its documentation;
4. prints, for every product the toolbox reads, where to download it, which files, in
   which format, and the folder below a data folder of your choice where they are
   expected, as they are. Given `DataPool=<absolute folder>` it also prints whether
   each product is there. The folder is inspected only: it is not created and not
   stored.

A setup downloads nothing, creates no data folder and stores no data location. Missing
data never make it fail.

**`runTest_<reponame>.m`** is the only test entry point; a developer, `buildtool` and
the CI job call it. `runTest_<reponame>(tier)` runs one of two tiers:

- **`"fast"`** (the default), the development tier: the tests that secure correctness
  on small excerpts committed to the repository. It reads no data folder and no
  network, runs on every pull request, and the whole CI job stays within 5 to 8 minutes.
- **`"deep"`**: the fast tier plus the tests that read the full data (tag `realdata`)
  and the speed tests (tag `speed`). It runs only when you start it. The data folder is
  given as `DataPool=<absolute folder>` or, without it, by `DATAPOOL`. A test whose data
  are absent is filtered as Incomplete, with a message that says which file is missing
  and where it comes from; missing data never fail a test.

It calls `setup_<reponame>('Save', false)`, restores the path it found, and with
`Exit=true` ends a batch MATLAB with the status of the run.

## 6. This toolbox's products

`referenceSystem` is the foundation of the pool: it owns the two products every other
toolbox's frames, epochs and ephemerides rest on. `setup_referenceSystem` prints table
6.2 with the format of each file; `setup_referenceSystem(DataPool="E:\DATAPOOL")` (your
own folder) adds `[ok]`, `[missing]` or `[size differs]` per file. It downloads nothing,
creates no folder and stores no data location (section 5).

Since 9.0 no function of referenceSystem looks a data folder up (section 1): `readEop`,
`readEphemeris`, `readImu1b`, `readInterpolant` and `writeInterpolant` take the absolute
path of a file, wherever it lies, and `downloadData` takes the absolute folder to fill.
Since 9.1 the four readers also take a bare file name that `which` finds on the MATLAB
path (the current folder included) and read the full path it names; `writeInterpolant`,
which writes, and every folder stay absolute only.
In this toolbox the refusal of a relative path carries the identifier of the function
that was called, `referenceSystem:<function>:pathNotAbsolute`, as its rule for error
identifiers requires (handover C.2); section 1 writes the same refusal as
`<toolbox>:path:notAbsolute`.

### 6.1 The optional helper (`referenceSystem.dataPool`, v9.0)

| Rule | Source | `location.source` |
|---|---|---|
| 1 | `dataPool(DataPool = path)` | `"argument"` |
| 2 | environment variable `DATAPOOL` | `"DATAPOOL"` |
| 3 | none: error `referenceSystem:dataPool:noDataPool` | - |

It returns the absolute root and spells the two product folders (`location.SPICE`,
`location.EOP`); no other file in the toolbox composes a pool path. The root must be
absolute and must exist (`pathNotAbsolute`, `pathIsAFile`, `noSuchFolder`); nothing is
created and nothing is stored. You call it yourself and pass the result on:
`referenceSystem.downloadData("EOP", DataPool = referenceSystem.dataPool())`. Only the
test suite and the CI job call it without `DataPool`, which is how `DATAPOOL` reaches
them (section 5). Through 8.x `dataPool(path)` stored the shared preference
`astrobayer/dataPool`, `dataPool("reset")` removed it, the preference was a third rule
and a root that did not exist was created on query; all four are gone, and a leftover
preference is ignored.

### 6.2 Products this toolbox documents

`referenceSystem.dataCatalogue()` is the authority for every row below (source, file,
folder, size, SHA-256); this table is the same catalogue, and
`TestDispatch/dataCatalogue_provenance_dataPoolSectionSixIsTheCatalogue` keeps the two in
step. Nothing is unpacked or renamed: every file keeps the name its server publishes
(the last path element of its URL, D137, held by
`TestDispatch/dataCatalogue_contract_everyFileKeepsItsUpstreamName`). Until 5.0 three
EOP series were stored under names of their own (`eopc04_20.1962-now`,
`eopc04_14_IAU2000.62-now`, `eopc04_20_12h_dPsi_dEps.1984-now`); since 6.0 those names
are not read, so rename such a file back to its IERS name or fetch it again.
`setup_referenceSystem()` prints each default row with its source, format and folder,
and with `[ok]` or `[missing]` when given `DataPool`.

| Folder | File | From | Size | Selected by | Licence |
|---|---|---|---|---|---|
| `EOP/` | `eopc04.1962-now` (IERS EOP 20 C04) | https://hpiers.obspm.fr/iers/eop/eopc04/eopc04.1962-now | 5.2 MB, grows daily | default | IERS data product, its own terms |
| `EOP/` | `finals2000A.all` (IERS Rapid Service) | https://maia.usno.navy.mil/ser7/finals2000A.all | 3.8 MB, grows daily | default | IERS data product, its own terms |
| `EOP/` | `eopc04_IAU2000.62-now` (EOP 14 C04) | https://hpiers.obspm.fr/iers/eop/eopc04_14/eopc04_IAU2000.62-now | not measured | `Series` only | IERS data product, its own terms |
| `EOP/` | `eopc04_12h_dPsi_dEps.1984-now` | https://hpiers.obspm.fr/iers/eop/eopc04/eopc04_12h_dPsi_dEps.1984-now | not measured | `Series` only | IERS data product, its own terms |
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

**Fetching them.** Place the files by hand, or call the one function that downloads. It
runs only when you call it, with the absolute folder to fill:

    referenceSystem.downloadData(DataPool="E:\DATAPOOL")                 % every default row, ~840 MB
    referenceSystem.downloadData("EOP", DataPool="E:\DATAPOOL")          % the two EOP series, ~9 MB
    referenceSystem.downloadData("SPICE", DataPool="E:\DATAPOOL", Set="minimal", Span="short")

The size is stated before the first transfer, and every file already there is skipped (a
kernel only when its SHA-256 matches the catalogue, an EOP series when younger than 7
days). `Set`, `Span` and `Series` select rows. Without `DataPool` it refuses
(`referenceSystem:downloadData:dataPoolRequired`). Nothing else in the toolbox calls it:
no setup, no test that runs on a pull request; the owner's `pool-sync.yml` workflow
passes the runner's `DATAPOOL` explicitly.

### 6.3 Products this toolbox reads from others

None. The two EOP tables committed in `data/` are pinned copies tracked by git for the
CI gate, not pool products; see `data/README.md`.

### 6.4 Test data

The fast tier, `runTest_referenceSystem()`, reads only files committed to the
repository: the two EOP tables in `data/` (pinned copies, see `data/README.md`) and the
fixtures in `test/fixtures/`, among them the JPL HORIZONS state vectors with the request
URL of each body in the file's header and the SPICE kernel excerpts in
`test/fixtures/spice`.

The deep tier, `runTest_referenceSystem("deep", DataPool="E:\DATAPOOL")`, adds the tests
tagged `realdata` and `speed`. Of the realdata tests, eight compare against JPL's SPICE
through the NAIF MICE toolkit and the kernels in `SPICE/` (`de440s.bsp`, `de421.bsp`,
`pck00011.tpc`), and one downloads the two EOP series into a scratch folder. They skip,
with the file and the `downloadData` call named, when MICE or their kernels are absent.
**MICE** is software, not data: setup detects it (`status.toolkit`) and never installs
it. Get it from <https://naif.jpl.nasa.gov/naif/toolkit_MATLAB.html> and add its
`src/mice` and `lib` folders to the path.

### 6.5 What changed in 9.0

| Before | Since 9.0 |
|---|---|
| `setupReferenceSystem` | `setup_referenceSystem`; `DataPool` is inspected only (not created, not stored); a dependency check that never fetches |
| `referenceSystemCiGate(Suite=...)`, suites `fast`, `realdata`, `speed` | `runTest_referenceSystem(tier, DataPool=..., Exit=...)`, tiers `"fast"` and `"deep"` (the fast tests plus `realdata` and `speed`); the path and `DATAPOOL` are put back |
| `downloadData()` resolved the pool | `DataPool=<absolute folder>` is required |
| `dataPool(path)`, `dataPool("reset")`, the shared preference as third rule, the root created on query | `dataPool(DataPool=path)` or `DATAPOOL`, nothing stored, nothing created |
| `readEop`, `readInterpolant`, `writeInterpolant` resolved a relative name against the current folder; `readImu1b` also searched the MATLAB path | refused, `referenceSystem:<function>:pathNotAbsolute` (also `readEphemeris`); since 9.1 a bare file name on the MATLAB path is read from the full path `which` names, a name with a folder part stays refused, and `writeInterpolant` stays absolute only |

`<pool>/Ephemeris/spice/` (kernels orbitintegration fetched before the convention) is not
read or reported since 5.0. Move any kernel still there into `SPICE/` by hand.
