# referenceSystem 7.0.0: numerics review

Read-only review of numerical correctness, robustness, reliability and speed.
Method: matlab-numerics-review skill. Commit under review: `ae98da5` (main, 7.0.0).
Probes, the fault-injection engine and this report live on the review branch
`claude/beautiful-edison-tzl465` under `review/numerics/`. They ran on the local
runner through [PR #54](https://github.com/astrobayer/referenceSystem/pull/54),
which is not meant to be merged. No product file was changed: `git diff main --stat`
touches only `review/` and `.github/workflows/numerics-review.yml`.

## 1. Summary

- **Mode and depth:** full scope at standard depth. Deep-only steps were not done: there was no
  independent refutation and no second machine.
- **MATLAB:** available, R2026a Update 5 (26.1.0.3346908) on runner A8: Windows, AMD Family 25
  Model 117, 8 cores, `maxNumCompThreads` 8, MEX OpenMP 16 threads.
- **Baseline:** 684 tests; 681 passed, 2 failed and 1 filtered. Both failures are in
  TestDispatch (build/namespace contracts, not numerics), and so is the filter, which is filtered
  by design. MATLAB line coverage is 80.7 %. The C core is covered only by the standalone C
  suites, which are not instrumented here.
- **Correctness:** the core chains are sound. ITRS↔GCRS composition, the time-scale hub, Vermeille,
  Helmert/ITRF, Molodensky, the integrators and the BCRS transform are confirmed against independent
  oracles. Inverse problems and edge cases are not sound. There are 8 silent wrong results inside
  the documented domain, all with rare triggers, plus one with an always-on trigger (N-005).
- **Robustness:** errors are mostly clear. The exceptions:
  - 0x0 input gives MATLAB-internal errors in 17 of the swept functions.
  - Complex output comes back silently from an ellipsoid struct that is not validated.
  - One misleading refusal at grid edges given in radians.
- **Reliability:** results are bit-identical across repeat calls and across `maxNumCompThreads` 1
  versus 8. Fault injection left 6 of 35 injected faults undetected. Several accuracy claims are
  guarded by no test, or by a test tolerance far above the claim.
- **Speed:** no finding. Scaling is linear. 85 % of the time in the Earth-rotation chain is MEX
  self time. Python-level overhead is below 5 %.
- **Most important findings:**
  - **N-005:** `datetimeToEpoch` loses 0.24 µs on every call; the claim is about 1 ns.
  - **N-001:** GLONASS→UTC is 1 s late for 3 h before each leap second.
  - **N-008:** Rddot spikes at every EOP table row (see section 7a).

## 2. Scope, context and baseline

**Files reviewed.**
- All 124 `.m` files under `+referenceSystem` (including `private`). These are numerically
  graded by the risk map in section 3.
- The C core paths in `mex/rsCore.c`, `mex/rsCheb.c` and `mex/mexGateway.c` that the MATLAB
  kernels dispatch to.
- Out of scope as product code: `mex/sofa` and `mex/iers`, which are vendored and were used as
  oracles; `doc/examples`. Tests were assessed in checklist L only.

**Context.**

| Item | Value | Source |
|---|---|---|
| What it computes | Time scales, EOP, ITRS↔GCRS chain with derivatives and partials, terrestrial datums and projections, rotation algebra, attitude propagation, navigation and orbit frames, BCRS/GCRS, ephemerides | README, help |
| Domain modules applied | Time systems; Rotations and frames; Least squares (only as it applies to Helmert); ODE integration (attitude); Interpolation (EOP, quaternions, Chebyshev panels) | review |
| Claimed accuracy | `doc/referenceSystem_accuracy.html` and every function's ACCURACY block; collected in the accuracy table (section 6) | repo |
| Required accuracy | **Not stated.** The help gives budgets for Rdot/Rddot only: 1 nm/s and 1e-10 m/s² at 7000 km. Everything else is judged against the claims | repo |
| Conventions | Epoch struct `.day` (integer MJD) + `.sec` (double, [0,86400) or [0,86401) on a leap day), any scale; angles in rad unless `AngleUnit`; SI units; R maps ITRS→GCRS | help, handover B.3 |
| Input domain | GRACE-type arcs: 86400 epochs/day at 1 s; surface and LEO points. Sizes chosen for the measurements: 1e3, 1e4 and 1e5 epochs/points | inferred: tests, help |
| Minimum release / toolboxes | R2026a was used; the declared minimum release was not checked; no toolbox needed (`vpa` probe skipped: Symbolic Math Toolbox absent) | runner |
| Oracles | SOFA C (vendored, unmodified), SOFA cookbook values in tests, ported IERS Fortran routines, analytic cases (coning, constant rate), exact rational constructions, quad-precision and exact rational arithmetic in Python | review |

**Sources.**

| Source | Status |
|---|---|
| IAU SOFA C sources (vendored) | read |
| IERS Conventions 2010, ch. 5, 8 and 11 | not available: the host is not in the session's network policy. Formulas were checked by derivation and against SOFA |
| IERS `interp.f`, ORTHO_EOP, PMSDNUT2, RG_ZONT2, UTLIBR (vendored Fortran) | read |
| Karney 2011 (Krüger series) | not available. Coefficients were re-derived to n^6 and checked by quadrature |
| IGN ITRF2020 transformation table | not available. Checked from recollection; marked "source not checked" in the accuracy table |
| WGCCRE 2015, Soffel 2003, Shepperd, GRACE-FO L1 handbook | not available |

**Baseline**, run 47136836801 on A8:

| | |
|---|---|
| Tests | 684 |
| Passed | 681 |
| Failed | 2: `TestDispatch/buildMex_contract_theCompilerLogIsCapturedNotPrinted` and `TestDispatch/namespace_contract_siblingCallsAreQualified` |
| Incomplete | 1: `setupReferenceSystem_contract_removesThePackageFolderFromPath`, filtered by assumption |
| Time | 61–62 s |
| Repeatability | The same two failures appear in the owner's dispatch run 47085669410 on the merged head, so the baseline is reproducible |

Both failures are outside numerics and are not repaired here.

Line coverage per file is in the risk map. Notable low coverage: `iersConstants` 12 %,
`readEphemeris` 53 %, `rotationGcrsToTrueOfDate` 53 %, `private/bodyState` 58 %,
`earthRotationAngleRate` 61 %, `rotationItrsToEnu/Ned` 63 %, `fundamentalArguments` 69 %,
`leapSecondTable` 70 %. `bodyFrameFromPck` and `requireFurnished` are at 0 %; they need
SPICE kernels.

## 3. Risk map

Scores 0–2 per factor:
- **Sens:** numerical sensitivity.
- **Patt:** pre-pass pattern hits.
- **Cplx:** max McCabe complexity per file, from `checkcode -cyc` on A8.
- **CovGap:** line coverage below 90 % scores 1; below 50 % scores 2.
- **Reach:** callers inside the package.

@@RISKMAP@@

## 4. Findings

The evidence class names where the number comes from:
- **measured:** a MATLAB probe on A8, R2026a.
- **derived:** a line-by-line argument.

Probe names refer to the classes in `review/numerics/*.m`.

| ID | Sev | Evidence | Fix | file:line | What is wrong | Effect size | Trigger | Probe | Proposed fix |
|---|---|---|---|---|---|---|---|---|---|
| N-001 | Critical | measured | N | `convertTimeScale.m:273`, `private/carryEpoch.m:163-168` | GLONASS→TAI goes through `localShift(...,"UTC")`, so the UTC carry adds the leap second when GLONASS 00:00–03:00 is mapped to the previous UTC day. The forward path TAI→GLONASS (`:319`) uses a uniform carry. | +1.000 s on every conversion out of GLONASS. The round trip TAI→GLONASS→TAI is off by +1.000 s (measured at 3 epochs). | GLONASS epochs 00:00–03:00 on the day after each of the 27 leap seconds; historic GNSS data | `TimeProbes/N_time_glonassToUtcOnLeapEve` | For GLONASS use `[d,s] = carryEpoch(day, sec-10800, false)`, relabel to UTC, then apply `localUtcToTai`. Add the probe as a test over all step days. |
| N-002 | Critical | measured | N (or G) | `secondsBetween.m:100,117`; `private/rejectLeapCrossing.m:71-72` | The interval is formed from labels. The leap-crossing check computes the anchor day as `day + floor(sec/86400)`, which for `sec ≥ 86400` is already the step day, so the step is never inside (low, high]. | (57753, 86400.5)→(57754, 0.5) returns 0 s; the TAI oracle gives 1 s. The reverse returns 0; the oracle gives −1 s. | an endpoint inside a leap second (UTC) | `TimeProbes/N_time_secondsBetweenFromInsideLeapSecond` | Difference UTC epochs via TAI. Or, as a guard, refuse when either endpoint has `sec ≥ 86400` and the days differ (`referenceSystem:secondsBetween:leapSecondCrossed`). |
| N-005 | Critical | measured | N | `datetimeToEpoch.m:95,100` | `instant - origin` is a `duration` of about 5.2e12 ms in one double, whose spacing is 2^-10 ms ≈ 0.98 µs. The help (`:44`) claims about 1 ns. | 2.42e-7 s on 2024-01-01 00:00:00.123456789. The same error appears in the daySecond→datetime→epoch round trip. | **every call**, error up to about 0.5 µs | `TimeProbes/N_time_datetimeToEpochResolution` | `day = floor(days(instant - origin)); sec = seconds(instant - (origin + days(day)))`: subtract the whole days as datetime before forming the duration. Tighten `TestTime` (1 µs tolerance, dyadic inputs) to 1 ns with a non-dyadic fraction. |
| N-003 | Critical | measured | N | `cartesianToSpherical.m:95` | `asin(z/r)` near the polar axis: the rounding of `z/r` near 1 is magnified by 1/√(1−x²). The help (`:49`) claims machine precision. | At 0.05 m from the axis (z = 6.4e6 m): latitude error 7.81e-9 rad, round trip loses the full 5.0 cm. At 1 m: 2.2e-4 m. At 10 m: 5.1e-4 m. At 100 m: 1.7e-5 m. | points within about 100 m of the polar axis; rare | `ProbesCoord/N_coord_sphericalLatitudeNearAxis` | `latitude = atan2(z, hypot(x, y))`. NaN at the origin is unchanged. |
| N-004 | Critical | measured | N | `enuToAzimuthElevation.m:102` | Same `asin` pattern near the zenith. The help (`:50,62`) says "elevation stays exact". | 5.0e-9 rad at 5 mm off zenith at 1e6 m slant range (round trip 5.0 mm). Worst over 1e-9…1e-3 rad off zenith: 1.35e-8 rad (1.35 cm at 1000 km). | targets within about 1e-3 rad of the zenith (station overpasses) | `ProbesCoord/N_coord_elevationNearZenith` | `elevation = atan2(u, hypot(e, n))`. |
| N-006 | Critical | measured | G or N | `rotationGcrsToOrbitFrame.m:198,210-211` | States are accepted down to sin(r,v) = 1e-12. The triad's rounding error grows as eps/sine. The help (`:94-96`) claims machine-precision orthonormality. | ‖RRᵀ−I‖ = 6.9e-7 at sine 1e-10 | nearly radial (rectilinear) states; very rare | `RotReviewProbes/N_rot_orbitFrameNearRadialOrthogonality` | Gram–Schmidt the cross-track axis against the radial axis and renormalise, or raise the threshold to about 1e-8 and document an accuracy of eps/sine. |
| N-007 | Critical | measured | N | `wanderAzimuthRotation.m:287,372` | At latitude exactly ±90° with an east velocity, `wanderAngleRate` comes out as −2.55e11 rad/s without any notice. The help says it is "free of the polar singularity" and that "nothing diverges". | −2.552e11 rad/s at vE = 100 m/s | exactly at the pole; rare | `ProbesCoord/N_coord_wanderAngleRateAtPole` | Evaluate the rate in the singularity-free form (tan φ · vE / (R+h) is the singular term; use the wander-frame formulation) or return NaN with a warning. Add the pole case to `TestNavigation` for this output. |
| N-009 | High | measured | N | `eulerSequenceFromRotation.m:248-261,269-283`; warning text `:202-207`; `rollPitchYawFromRotation.m:59` | The lock branch fires for c ≤ LockTolerance, not only at c = 0. It sets a3 = 0 and a1 from the c = 0 formula, but keeps the true a2. The warning says the rebuilt matrix "is still exact". | Rebuild error 1.87e-7 at c = 9.9e-8 (default LockTolerance 1e-7), versus 2.2e-16 on the generic branch at c = 2e-7. RPY near vertical: 2.96e-8 rad. Model result: 2c in general, so about 3e-4 rad at LockTolerance 1e-3. | second angle within LockTolerance of singular but not exactly on it; a warning is raised, but it misstates the accuracy | `RotReviewProbes/N_rot_eulerLockBranchRebuild`, `N_rot_rollPitchYawNearVertical` | Keep the generic formulas (they rebuild to 2e-16 even at c = 0) and use the lock assignment only when c ≤ a few eps. Or correct the warning to state an error of 2c. Add a test at c = 0.5 and 0.99 × tolerance with 1e-14. |
| N-010 | High | measured | N | `private/carryEpoch.m:116-117` | For sec in (−7.3e-12, 0), `floor` gives −1 and `sec + 86400` rounds to exactly 86400. | `normalizeEpoch` returns (59999, 86400), outside the documented [0, 86400), and a second call gives (60000, 0), so it is not idempotent. TT `32.184−eps`→TAI gives sec = 86400. `epochTo(...,"datetime")` on a TT epoch then raises `epochTo:unrepresentableLeapSecond`. The instant itself is off by ≤ 7.3e-12 s. | tiny negative seconds from arithmetic such as `0.3-(0.1+0.2)`; uncommon | `TimeProbes/N_time_uniformCarryStaysBelow86400` | After line 117: `wrap = sec >= secondsPerDay; sec(wrap) = sec(wrap) - secondsPerDay; day(wrap) = day(wrap) + 1;` |
| R-011 | High | measured | G | `graceFoImuIncrements.m:398,435` | `MaximumGap` is checked only on the common grid, which is gyro 1's tags. A gap in gyro 2 or 3 is bridged by pchip silently. The help promises `gapTooLarge`. | A 5.25 s gyro-2 gap is interpolated silently; `info.largestGap` reports 0.128 s. | L1B dropouts in a single gyro | `RotReviewProbes/R_rot_imuGapInOneGyro` | Check each source gyro's tag spacing over the grid span against `MaximumGap`, raising `referenceSystem:graceFoImuIncrements:gapTooLarge`. |
| N-012 | High (refuted claim; effect negligible) | measured | I | `cartesianToGeodetic.m:72-79` | The round-trip figures in the help (latitude 1.1e-16 rad, height 4.1e-10 m; 1e-9 m at −6000 km) are not reachable. | max \|dφ\| = \|dλ\| = 4.44e-16 rad; max \|dh\| = 2.24e-8 m; at −6000 km 3.7e-9 m. The algorithm itself is within 3.1e-16 rad of a quad-precision oracle (replica). | documentation only | `ProbesCoord/CLAIM_coord_vermeilleRoundTrip` | State the measured figures. Tighten `TestCoordinates` (1e-6 m, 1e-12 deg) to about 5e-8 m and 1e-15 rad. |
| N-013 | High (refuted claim; effect 0.1 mm) | measured | I + T | `geodeticToUtm.m`/`utmToGeodetic.m` help; accuracy page row 14; `TestCoordinates.m:50,52,287` | The UTM truncation figures were measured against fixtures labelled GRS80 that are in fact WGS84 (EPSG:32632) values. | Inverse-only ground error 7.12e-4 m (claim 5.9e-4). Central-meridian northing 6.2e-5 m (claim 1.71e-4). The fixtures match the WGS84 truth to 1e-9 m and are off the GRS80 truth by 1.2e-4 m. | documentation and test oracle | `ProbesCoord/CLAIM_coord_utmInverseTruncation`, `CLAIM_coord_utmProjFixtureEllipsoid` | Regenerate `StationUtmProj` and `StationUtmZone32Proj` for GRS80 (or pass `Ellipsoid="WGS84"`), then re-measure and restate the figures. The test tolerance 5e-4 m can then drop to about 1e-4 m. |
| R-014 | Medium | measured | G | `enuToAzimuthElevation.m:101` | `mod(atan2(e,n), 2*pi)` returns exactly 2π for a tiny negative east component, outside the documented [0, 2π). | azimuth 6.2831853071795862 rad, i.e. 360° | tiny negative east component | `ProbesCoord/R_coord_azimuthRangeUpperBound` | `az(az >= 2*pi) = 0` after the `mod`. |
| R-015 | Medium | measured | G | `geoidUndulation.m:172-205` | Radian input exactly on a regional grid edge is refused with `outsideGrid`, because `(180/pi)*((pi/180)*48)` is 48.000000000000007. | 2 of 3 edge queries refused. Affected edges: 3, 6, 12, 24, 29, 48, 57, 58 and 59°. | radian input on a grid edge | `ProbesCoord/R_coord_geoidRadianBoundaryRefused` | Compare with a tolerance of a few ulp of the bound, or snap to the edge. |
| R-016 | Medium | measured | G | `private/resolveEllipsoid.m` | A custom ellipsoid struct is checked for field presence only. `e2 = 1.2` returns complex coordinates silently. | output `[0−2.67e6i, 0, 0+3.09e6i]` | user-supplied ellipsoid struct | `ProbesCoord/R_coord_ellipsoidStructNotValidated` | Validate `a > 0`, `0 ≤ e2 < 1` and finiteness in `resolveEllipsoid` (`referenceSystem:resolveEllipsoid:invalidEllipsoid`). |
| R-017 | Medium | measured | G | `convertTimeScale.m:454-496` (`localTaiToUtc`); `leapSecondTable.m:323-337` | TAI, TT, GPS etc.→UTC/UT1/GLONASS beyond the end of the leap-second table (2028-12-31) raises no `dubiousYear` warning; UTC→TAI does. The accuracy page says "every epoch from 2029 onward raises a dubious-year warning". | No warning at MJD 62502 for TAI→UTC; a warning for UTC→TAI. | every epoch after 2028 converted to UTC | `TimeProbes/N_time_taiToUtcBeyondCoverageWarns` | In `localTaiToUtc`, compare the candidate day with `leapSecondTable("validThroughDay")` and raise the same aggregated warning. |
| R-018 | Medium | measured | G | 17 public coordinate functions (see section 8) | A 0x0 `[]` input gives a MATLAB-internal error (`badsubscript`, `innerdim`, `sizeDimensionsMustMatch`) instead of the function's own `wrongPointSize`. 0xN is handled correctly. | misleading error | `[]` as "no points" | `ProbesCoord/R_coord_robustnessSweep` | Treat `isempty(x)` as 0x3, or extend the size check to 0x0. |
@@EOPFINDINGS@@
| L-020 | Medium | measured (fault injection) | T | `applyHelmert7.m:225-228` | The `"itrf"` unit path is guarded only by "differs from datum by more than 1 m" (`TestFrames.m:292-302`). Changing ppb→ppm (×1000) is undetected. @@H6B@@ | 1 of 1 unit fault undetected | — | fault H6 | Add a value test of `ParameterUnits="itrf"` against the IGN example (mm, mas, ppb) at 1e-10 m. |
| L-021 | Medium | measured (fault injection) | T | `applyHelmert7.m:227` | `rotationScale` changed by 1e-6 relative is undetected. With ITRF rotations of mas size the effect is about 3e-11 m, below every claim, so this is not a finding on its own; it is listed because together with L-020 the itrf path has no value test. | — | — | fault H2 | covered by the L-020 test |
| L-022 | Medium | derived + measured | T | `TestTime.m:1020-1023, 1121-1141, 667-687, 1746, 1254` | The tests do not reach N-001, N-002, N-005, N-010 or R-017: dyadic datetime fractions with a 1 µs tolerance against a 1 ns claim, one mid-day epoch for the every-scale round trip, no leap-second endpoint, idempotence at mid-day only, `dubiousYear` only through `deltaAt`. | — | — | the five `TimeProbes/N_*` | Adopt the probes as tests. |
| L-023 | Medium | measured | T | `TestNavigation.m:238-286`; `TestOrbit.m` | The order claims (integrateAttitude O(dt²), increments O(dt³), SLERP O(h²), SQUAD O(h³)) are not tested as orders. The coning test uses one dt with a 36 % margin. Fault A2 (coning term ×(1+1e-6)) is undetected. | — | — | `RotReviewProbes/CLAIM_rot_integrateAttitudeOrder`, `CLAIM_rot_interpolationOrder` (both pass) | Adopt the two probes as tests. |
| N-024 | Low | measured | I | `interpolateQuaternions.m:255-273` | SQUAD is second order in the first and last interval: s₁ = q₁ and s_N = q_N. | First interval 8.85e-4 / 2.17e-4 / 5.39e-5 rad, against interior 2.09e-4 / 2.53e-5 / 3.14e-6 rad, at h = 0.5 / 0.25 / 0.125 s. | the end intervals of every arc | `CLAIM_rot_interpolationOrder` | Document it, or use one-sided control points at the ends. |
| L-025 | Low | derived | T | `TestRotationAlgebra.m` (15 calls), `TestNavigation.m` (6), `TestOrbit.m` (2) | `rng(seed)` is called without saving and restoring the global stream. | — | — | — | `oldRng = rng(seed); c = onCleanup(@() rng(oldRng));` |
| N-026 | Low | derived | N | `orbitSunGeometry.m:259` | β = `asin(h·s)` loses accuracy near \|β\| = 90°. | about 2e-8 rad worst case (replica), below the 5.5e-8 rad Sun-model term | \|β\| near 90° | — | `atan2(h·s, norm(cross(h,s)))` |

Low findings are listed in full; there are only three.

## 5. Suspected findings

| ID | Sev | Fix | file:line | What is suspected | Probe that would settle it | Why not run |
|---|---|---|---|---|---|---|
@@SUSPECTED@@

## 6. Accuracy table

| Quantity / claim | Where | Claimed | Required | Guarded by | Probe | Measured | Verdict |
|---|---|---|---|---|---|---|---|
| UTC→TAI across a leap second | handover C-3 | exact | n.s. | TestTime | `CLAIM_time_leapSecondUtcToTaiIsExact` | TAI 35.5/36.5/37.5 s, exact | confirmed |
| TT→TDB→TT with observer | convertTimeScale help | < 1e-10 s | n.s. | — | `CLAIM_time_tdbInversionWithObserver` | 0 s over 24 epochs | confirmed |
| Topocentric TDB term | convertTimeScale help | ±1.99e-6 s | n.s. | **none** | `CLAIM_time_tdbTopocentricAmplitude` | [−1.9899e-6, 1.9914e-6] s | confirmed, untested in the suite |
| ERA rate | earthRotationAngleRate help | 6.8e-19 rad/s from definition | n.s. | TestTime | `CLAIM_time_eraRateMatchesDefinition` | −6.776e-19 rad/s | confirmed |
| TCB−TDB per IAU 2006 B3 | convertTimeScale help | hub ~1.5e-11 s | n.s. | TestTime | `CLAIM_time_tcbAgainstSofaFormula` | 6.7e-12 s | confirmed |
| GLONASS = UTC + 3 h | convertTimeScale help | exact | n.s. | TestTime (mid-day only) | `N_time_glonassToUtcOnLeapEve` | +1.000 s near leaps | **refuted** (N-001) |
| secondsBetween exact | secondsBetween help; handover l.253 | exact | n.s. | TestTime | `N_time_secondsBetweenFromInsideLeapSecond` | 1 s error | **refuted** (N-002) |
| datetime resolution | datetimeToEpoch:44 | ~1 ns | n.s. | TestTime, 1 µs | `N_time_datetimeToEpochResolution` | 2.42e-7 s | **refuted** (N-005) |
| sec in [0,86400) | normalizeEpoch help | always | n.s. | TestTime | `N_time_uniformCarryStaysBelow86400` | 86400 returned | **refuted** (N-010) |
| Warning from 2029 | accuracy page L0 | every epoch | — | TestTime (deltaAt only) | `N_time_taiToUtcBeyondCoverageWarns` | not raised TAI→UTC | **refuted** (R-017) |
| Vermeille round trip | cartesianToGeodetic:72-79 | 1.1e-16 rad / 4.1e-10 m | n.s. | TestCoordinates, 1e-6 m and 1e-12 deg | `CLAIM_coord_vermeilleRoundTrip` | 4.4e-16 rad / 2.24e-8 m | **refuted** (N-012), negligible |
| Spherical round trip | cartesianToSpherical:49 | machine precision | n.s. | TestCoordinates | `N_coord_sphericalLatitudeNearAxis` | 5 cm near the axis | **refuted** (N-003) |
| Elevation exact | enuToAzimuthElevation:50,62 | exact | n.s. | TestCoordinates | `N_coord_elevationNearZenith` | 1.35e-8 rad | **refuted** (N-004) |
| ENU round trip | cartesianToEnu help | 3.7e-10 m at 100 km; 1.9e-9 m at 10000 km | n.s. | TestCoordinates | `CLAIM_coord_enuRoundTrip` | 0 / 1.04e-9 m | confirmed |
| UTM CM northing | accuracy row 14 | 1.71e-4 m | n.s. | TestCoordinates, 5e-4 m (WGS84 fixture) | `CLAIM_coord_utmCentralMeridianArc` | 6.2e-5 m | confirmed as a bound; figure wrong (N-013) |
| UTM inverse | accuracy row 14 | 5.9e-4 m | n.s. | same | `CLAIM_coord_utmInverseTruncation` | 7.12e-4 m | **refuted** (N-013) |
| UTM round trip | accuracy row 14 | 7.4e-4 m | n.s. | TestCoordinates | `CLAIM_coord_utmRoundTrip` | 7.45e-4 m | confirmed |
| Molodensky standard vs exact | accuracy rows 10 | 16/15/8 mm | n.s. | TestFrames | `CLAIM_coord_molodenskyStandard` | 16.1/15.1/7.7 mm | confirmed |
| Helmert conventions and solved inverse | accuracy 8, 9 | 4.7e-10 m | n.s. | TestFrames | `CLAIM_coord_helmertConventionAndInverse` | 4.66e-10 m | confirmed |
| ITRF2020 chain vs IGN | accuracy L3 | 1e-9 m | n.s. | TestFrames (Python reference) | `CLAIM_coord_itrfIgnTable` | 0 m vs transcription, round trip 9.3e-10 m | confirmed against the transcription; **IGN table source not checked** |
| ITRF velocity = dX/dt | convertItrf help | — | n.s. | TestFrames | `CLAIM_coord_itrfVelocityDerivative` | 1.4e-9 m/yr | confirmed |
| Ellipsoid constants | ellipsoidParameters | GRS80/WGS84 | n.s. | TestTime | `CLAIM_coord_ellipsoidConstants` | b difference 1.048e-4 m | confirmed |
| Orbit frame orthonormal | rotationGcrsToOrbitFrame:94 | machine precision | n.s. | TestOrbit | `N_rot_orbitFrameNearRadialOrthogonality` | 6.9e-7 at sine 1e-10 | **refuted** (N-006) |
| Euler lock rebuild exact | eulerSequenceFromRotation:88,207 | exact | n.s. | TestRotationAlgebra (c = 0 only) | `N_rot_eulerLockBranchRebuild` | 1.87e-7 | **refuted** (N-009) |
| integrateAttitude order and table | integrateAttitude:153 | 2.00; 3.54e-5…5.53e-7 | n.s. | TestNavigation (one dt) | `CLAIM_rot_integrateAttitudeOrder` | order 2.00; increments order 3.00; RK4 = RV to 2.5e-15 | confirmed |
| SLERP / SQUAD order | interpolateQuaternions help | O(h²) / O(h³) | n.s. | **none** | `CLAIM_rot_interpolationOrder` | 2 / 3 interior, 2 at the ends | confirmed, ends weaker (N-024) |
| Shepperd near 180° | quaternionFromRotation help | 4.4e-16 | n.s. | TestRotationAlgebra | `CLAIM_rot_quaternionAndAxisAngleNear180` | 9.4e-16 R→q→R | confirmed |
| BCRS↔GCRS scale and round trip | accuracy L5e | < 1 mm; round trip 9.3e-10 m | n.s. | TestEphemeris | `CLAIM_rot_bcrsScaleSignAndRoundTrip` | scale sign correct; round trip 0 m | confirmed (IERS ch. 11 not read) |
@@EOPACCURACY@@

## 7. End-to-end result

@@E2E@@

## 8. Robustness results

`ProbesCoord/R_coord_robustnessSweep` swept 26 public coordinate functions × 14 inputs: empty
0xN, empty 0x0, scalar, row, column, NaN, Inf, single, int32, complex, logical, a point on the
pole or axis, the origin, and complex with zero imaginary part. Correct results and the
functions' own clear errors are omitted below.

| Function | Input | Observed |
|---|---|---|
| geodeticToCartesian, cartesianToGeodetic, cartesianToSpherical, sphericalToCartesian, enuToNed, nedToEnu, enuToAzimuthElevation, azimuthElevationToEnu, utmToGeodetic, applyMolodensky, convertCoordinates | `[]` (0x0) | misleading error `MATLAB:badsubscript` (R-018) |
| cartesianToEnu, convertItrf | `[]` | misleading error `MATLAB:sizeDimensionsMustMatch` (R-018) |
| enuToCartesian, applyHelmert7 | `[]` | misleading error `MATLAB:innerdim` (R-018) |
| enuToNed, nedToEnu, ellipsoidalToOrthometric, orthometricToEllipsoidal | NaN / Inf | NaN / Inf passed through without notice, while the other coordinate functions refuse them with `mustBeFinite`: inconsistent policy (Low, outside numbers) |
| cartesianToSpherical, enuToAzimuthElevation | origin | NaN latitude/elevation without notice. The help documents NaN at the origin, so this is correct |
| geodeticToUtm | the 0x0, scalar, column, NaN, Inf, complex and pole rows | clear errors, except the row "pole/axis", which returns a value for latitude 90° (UTM is defined only to 84°N; documented as UPS territory? not checked) |
| any function with an ellipsoid argument | struct with e2 = 1.2 | complex output, silent (R-016) |

The other robustness probes are in the findings: N-007 (pole), R-011 (gap), R-014 (2π), R-015
(grid edge).

## 9. Reproducibility

| Output | Repeat in session | maxNumCompThreads 1 vs 8 | OpenMP threads | Fresh session | Other folder | Other machine |
|---|---|---|---|---|---|---|
| rotationItrsToGcrs R, Rdot, Rddot (1e4 epochs) | bit-identical | bit-identical (max diff 0) | **not run**: `OMP_NUM_THREADS=1` plus `clear mex` did not take effect (mexInfo reported 16 before and after), because the OpenMP runtime was already initialised in the MATLAB process | identical timings and results in runs 2–3 (same build) | not run | not run (one runner) |

From the code: every OpenMP loop in rsCore.c is `schedule(static)` over independent epochs with
no reductions, so thread count cannot change rounding. This is derived only; a fresh MATLAB
process started with `OMP_NUM_THREADS=1` would settle it.

## 10. Speed measurements

A8, R2026a, 8 cores. Median of 5 runs after warm-up; spread is max−min. Speed baseline:
`review/numerics/speedBaseline.json`.

| Call | n = 1e3 | n = 1e4 | n = 1e5 | Empirical order (1e4→1e5) |
|---|---|---|---|---|
| rotationItrsToGcrs, R | 18.1 ms ± 3.7 | 94.3 ms ± 2.2 | 861 ms ± 9 | 0.96 |
| rotationItrsToGcrs, R, Rdot, Rddot | 34.3 ms ± 1.3 | 263 ms ± 11 | 2575 ms ± 16 | 0.99 |
| convertTimeScale UTC→TT | 0.62 ms | 0.57 ms | 2.06 ms | sub-linear (fixed overhead) |
| convertTimeScale UTC→TDB | 1.23 ms | 6.77 ms | 61.6 ms | 0.96 |
| interpolateEop | 6.6 ms | 14.1 ms | 88.6 ms | 0.80 |
| cartesianToGeodetic | 0.38 ms | 0.91 ms | 5.9 ms | 0.81 |

Profile: `rotationItrsToGcrs` with 86400 GPS epochs and 3 outputs takes 2.39 s in total. Of that,
2.04 s (85.4 %) is `mexGateway` self time. No MATLAB-level function reaches 1 % self time. There is
therefore no MATLAB hot spot that passes the 5 % threshold, and no proposal is made.

The cost of Rdot/Rddot is 3.0× the cost of R alone, consistent with the 3-sample central
differences (5 SOFA evaluations instead of 1 for Q and W). Whether an analytic Q̇ would pay was not
measured. Peak memory was not measured: `memory` is Windows-only and was not called, and
`profile -memory` was not used.

Runs 2 and 3 on the same machine agree within the stated spread, so there is no slowdown.

## 11. Test assessment

**Fault injection** was run on a temporary copy, MATLAB kernels only, one change at a time, with
the test classes that reach the kernel. The C core was not injected at MATLAB level; the EOP group
injected rsCore.c against the standalone C suites (see L-019).

@@FITABLE@@

**Oracle and tolerance problems**:
- UTM fixtures are on the wrong ellipsoid (N-013).
- The datetime test tolerance is 1000× the claim and uses dyadic inputs (L-022).
- Vermeille test tolerances are about 2400× and 160× looser than the help's figures (N-012).
- The equinox-versus-CIO cross-check compares a quantity with itself; see the EOP part.

**Coverage gaps**:
- MATLAB: the files listed in section 2.
- C: Rddot has no numeric test in the MATLAB suite (EOP part).

## 12. Apply order

1. **T (pin down current behaviour first):**
   - L-022 and L-023 (adopt the TimeProbes and the RotReviewProbes order probes).
   - L-020.
   - N-013 (fixture regeneration).
   - The EOP group's T items.
   - L-025.
2. **G:**
   - N-002 guard variant.
   - R-011, R-017.
   - R-014, R-015, R-016, R-018.
   - N-006 guard variant.
3. **B:** none.
4. **N:**
   - Critical first: N-001, N-005, N-003, N-004, N-007, N-002 (TAI route), N-006 (Gram–Schmidt).
   - Then N-009, N-010.
   - Then N-024, N-026.
   - Each changes results only in the affected cases. Size and direction are given in the
     findings table; stored reference values in the tests are not affected, except the UTM
     fixtures (N-013).
5. **I:**
   - Documentation corrections N-012, N-013, the EOP group's documented figures, and the
     warning text of N-009.

## 13. Withdrawn during verification

- **SLERP long-arc sign flip:** prevented by the cumulative sign pass (model and code).
- **acos precision in SLERP for small angles:** model error ≤ 4.6e-16 rad at 2e-6.
- **Coning term sign:** verified on the closed-form case (probe passes).
- **`floor(sec/86400)` off-by-one near k·86400:** none in 2e5 neighbours and 2e6 random
  magnitudes (emulated).
- **TCG/TCB elapsed time carried in one double:** ≤ 4e-15 s.
- **Fault results:**
  - **H2, A2:** 1e-6 relative constant faults whose effect (about 3e-11 m and 1e-11 rad) is
    below every claim. They are listed in the fault table, not as findings.
  - **S2:** a threshold change with no output effect: dead change, not a finding.
  - **T5:** dropping the n⁴/64 term of the rectifying radius changes the northing by about
    1.2e-6 m (derived: 1.24e-13 · a · k₀ · ξ), below the 1.7e-4 m claim. Not a finding.
- **Sanity row F00:** with the copy unchanged, `TestTime/fundamentalArguments_contract_fieldCountMatchesTheCEnum`
  failed only because the first copy lacked `mex/`. This was corrected in the second run, and the
  test is discounted in the first-run detection counts.

## 14. Checks run

| Check | Status |
|---|---|
| Baseline test suite plus Cobertura coverage | run (A8, twice) |
| `checkcode -cyc -id` on all 124 files | run |
| Pre-pass pattern scan (20 patterns, 1006 hits) and constant list (237 literals) | run (Python on the sources) |
| Call graph (callers per function) | run (regex, package-internal only) |
| Reading of all kernels by four parallel readers, merged and spot-verified by the lead (N-001, N-003 re-derived) | run |
| Probes | run: 4 classes, 51 methods, on A8 |
| Edge-input sweep (coordinates) | run |
| Edge-input sweep (time, rotation, EOP public functions) | **not run** beyond the targeted probes |
| Perturbation probes | not run |
| Scaling | run (3 sizes, 6 calls) |
| Repeat / threads | run (MATLAB threads); OpenMP not run (see section 9) |
| Monte Carlo for uncertainty outputs | not run. `interpolateEop` `Sigma` interpolates σ linearly in place of propagation; not assessed |
| End-to-end closed loop | @@E2ESTATUS@@ |
| Fault injection, MATLAB kernels | run: 12 kernels, 35 faults |
| Fault injection, C core | run by the EOP reader against the standalone C suites only |
| Speed profile, timeit, scaling | run. Peak memory not run |
| Independent refutation (deep) | not run (standard depth) |

## 15. Not reviewed and open questions

**Not reviewed:**
- Ephemeris tiers that need SPICE kernels (`readEphemeris`, `bodyFrameFromPck`, the DE440 path
  of `bodyState`); the runner's pool was deliberately empty.
- `convertCoordinates` beyond dispatch.
- `rsApi.c` (the C API).
- Peak memory.
- A second machine.
- The edge-input sweep for the time and rotation functions.
- Monte Carlo of the EOP sigma output.

**Open questions:**
- **Required accuracy:** none is stated. If GRACE-FO-class products are the target, N-005
  (0.24 µs ≈ 1.8 mm along-track at 7.5 km/s) matters on every call.
- **Time scale of ORTHO_EOP and PMSDNUT2:** the intended scale needs TN36 or the IERS
  Conventions ch. 8 to settle (see the EOP part).
- **dX/dY model reference of finals2000A:** source needed.
- **Sources still needed:** IGN ITRF2020 table, Karney 2011, IERS 2010 ch. 11, WGCCRE 2015,
  GRACE-FO handbook tables 23/24.
- **geodeticToUtm at the pole:** it returns a value for latitude 90°. Is that intended
  (UPS territory)?

## 16. Outside this review

For the readability review.

- `readEop.m:104,184` gives the CIP model difference as −125 / −137 µas at 2025; the accuracy
  page gives 121 / 135 µas. Measured at 2025.0 (C): −121.3 / −134.8 µas.
- `test/fixtures/eop20c04.txt`: the header labels the rate columns `xrt(")` instead of `("/day)`.
- `readEop.m:158` calls `pi/648000` an "exact factor"; in double it is only correctly rounded.
- `graceFoImuAlignment` help: the claim is "cond(G) at most 2.0004"; satellite D gives 2.000487.
- `eulerSequenceFromQuaternion` help: "nothing is lost" holds only away from the lock.
- `interpolateQuaternions` `info.largestNodeAngle` uses `acos` and reads 0 below about 2e-8 rad.
- The ellipsoid handling of NaN/Inf differs between the coordinate functions (section 8).
