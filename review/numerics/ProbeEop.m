classdef ProbeEop < matlab.unittest.TestCase
%PROBEEOP Numerics-review probes, group EOP / ITRS<->GCRS chain.
%   Each method is self-contained, deterministic and prints one line that
%   starts with 'PROBE <name>:'. Probes named N_/R_/L_ target a suspected
%   defect and FAIL while the defect exists; CLAIM_ probes check a documented
%   accuracy claim (some of them are expected to fail, see report.md).
%   Run with the repo on the path: runtests('ProbeEop').

    methods (Test)

        function N_eop_rddotSpikeAtTableRow(testCase)
            % Oracle: invariance of Rddot under the difference step. The help of
            % rotationItrsToGcrs states that every DifferenceStep from 1 s to
            % 1800 s meets a 1e-10 m/s^2 acceleration budget. Rddot formed from
            % EOP that are piecewise-cubic (4-point Lagrange, C0 at the table
            % rows) picks up eraSlope*jump/h within h of a row. Derived from
            % data/eopc04.1962-now: the UT1R-TAI slope jump at the MJD 58963
            % row is 6.9e-10 s/s, so |Rddot(h=100)-Rddot(h=200)| at 0h is
            % predicted near 1.8e-9 m/s^2 at 7000 km, against about 1e-12 at
            % noon. Tolerance: the 1e-10 m/s^2 budget of the help.
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'data', 'eopc04.1962-now'));
            state = warning('off', 'referenceSystem:interpolateEop:preUtcRowsIgnored');
            restore = onCleanup(@() warning(state));
            radius = 7.0e6;   % m
            at = @(sec, h) localRddot(eop, [58963 sec], h);
            midnight = max(abs(at(0, 100) - at(0, 200)), [], 'all') * radius;
            noon = max(abs(at(43200, 100) - at(43200, 200)), [], 'all') * radius;
            fprintf(['PROBE N_eop_rddotSpikeAtTableRow: |Rddot(h=100)-Rddot(h=200)| ', ...
                'x 7000 km at MJD 58963 0h = %.3e m/s^2, at 12h = %.3e m/s^2 ', ...
                '(budget 1e-10 m/s^2)\n'], midnight, noon);
            testCase.verifyLessThan(midnight, 1e-10, ...
                'Rddot depends on DifferenceStep at an EOP table row beyond the budget.');
        end

        function CLAIM_eop_rddotIsSecondDerivativeOfR(testCase)
            % Oracle: 7-point (6th-order) central second difference of R itself,
            % d = 300 s, at 12h UTC so that no sample comes within 1100 s of a
            % table row. Truncation omega^8 d^6/560 ~ 1e-21 1/s^2, roundoff of
            % R (ERA ~1.6e-14 rad) x 1088/(180 d^2) ~ 1e-18 1/s^2. Claim
            % (help, accuracy page): Rddot is the second derivative of the R
            % returned; budget 1e-10 m/s^2 at 7000 km = 1.43e-17 1/s^2. No test
            % in the suite checks Rddot numerically (fault injection: dropping
            % Qddot or Wddot in rsCore.c passes every C test).
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'data', 'eopc04.1962-now'));
            state = warning('off', 'referenceSystem:interpolateEop:preUtcRowsIgnored');
            restore = onCleanup(@() warning(state));
            d = 300;
            offset = (-3:3)' * d;
            utc = referenceSystem.daySecondToEpoch([repmat(58963, 7, 1), 43200 + offset], "UTC");
            R = referenceSystem.rotationItrsToGcrs(utc, 'Eop', eop, 'Derivatives', 0);
            weight = reshape([2 -27 270 -490 270 -27 2] / (180 * d^2), 1, 1, 7);
            reference = sum(R .* weight, 3);
            utc0 = referenceSystem.daySecondToEpoch([58963 43200], "UTC");
            [~, ~, Rddot] = referenceSystem.rotationItrsToGcrs(utc0, 'Eop', eop, 'Derivatives', 2);
            err = max(abs(Rddot - reference), [], 'all');
            fprintf(['PROBE CLAIM_eop_rddotIsSecondDerivativeOfR: max|Rddot-ref| = ', ...
                '%.3e 1/s^2 = %.3e m/s^2 at 7000 km (h = 200 s; budget 1e-10 m/s^2)\n'], ...
                err, err * 7.0e6);
            testCase.verifyLessThan(err, 1e-10 / 7.0e6);
        end

        function CLAIM_eop_rddotSmallStepMeetsBudget(testCase)
            % Claim (rotationItrsToGcrs help ACCURACY and badDifferenceStep
            % message, accuracy page item 16): every step from 1 s to 1800 s
            % meets 1 nm/s and 1e-10 m/s^2. The help's own table gives 1.6e-9
            % m/s^2 at h = 1 s; the C core measured 1.46e-9 m/s^2 (synthetic
            % EOP). Oracle as in CLAIM_eop_rddotIsSecondDerivativeOfR.
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'data', 'eopc04.1962-now'));
            state = warning('off', 'referenceSystem:interpolateEop:preUtcRowsIgnored');
            restore = onCleanup(@() warning(state));
            d = 300;
            offset = (-3:3)' * d;
            utc = referenceSystem.daySecondToEpoch([repmat(58963, 7, 1), 43200 + offset], "UTC");
            R = referenceSystem.rotationItrsToGcrs(utc, 'Eop', eop, 'Derivatives', 0);
            weight = reshape([2 -27 270 -490 270 -27 2] / (180 * d^2), 1, 1, 7);
            reference = sum(R .* weight, 3);
            utc0 = referenceSystem.daySecondToEpoch([58963 43200], "UTC");
            err = zeros(1, 2);
            stepList = [1 5];
            for k = 1:2
                [~, ~, Rddot] = referenceSystem.rotationItrsToGcrs(utc0, 'Eop', eop, ...
                    'Derivatives', 2, 'DifferenceStep', stepList(k));
                err(k) = max(abs(Rddot - reference), [], 'all') * 7.0e6;
            end
            fprintf(['PROBE CLAIM_eop_rddotSmallStepMeetsBudget: Rddot error at 7000 km ', ...
                'h=1 s %.3e m/s^2, h=5 s %.3e m/s^2 (claimed <= 1e-10 for 1..1800 s)\n'], err);
            testCase.verifyLessThan(err, [1e-10 1e-10]);
        end

        function CLAIM_eop_subdailyUtcVersusTtBelow01uas(testCase)
            % Claim (subdailyEopCorrection ACCURACY; accuracy page item 12):
            % driving the models with UTC instead of TT/UT1 displaces the
            % argument by at most ~70 s and costs < 0.1 uas. Oracle: the same
            % function at the argument shifted by TT-UTC = 69.184 s.
            % C measurement (rsSubdailyEopCorrection, same window): 5.3 uas xp,
            % 3.5 uas yp, 0.36 us UT1.
            k = (0:3*1440-1)';
            day = 60300 + floor(k / 1440);
            sec = mod(k, 1440) * 60;
            a = referenceSystem.subdailyEopCorrection( ...
                referenceSystem.daySecondToEpoch([day sec], "UTC"));
            b = referenceSystem.subdailyEopCorrection( ...
                referenceSystem.daySecondToEpoch([day sec + 69.184], "UTC"));
            uas = 1e6 * 648000 / pi;
            dPole = max(abs([b.dxp - a.dxp; b.dyp - a.dyp])) * uas;
            dUt1 = max(abs(b.dut1 - a.dut1)) * 1e6;
            fprintf(['PROBE CLAIM_eop_subdailyUtcVersusTtBelow01uas: 69.184 s shift, ', ...
                'MJD 60300-60302: max pole change %.3f uas, max UT1 change %.4f us ', ...
                '(claimed < 0.1 uas)\n'], dPole, dUt1);
            testCase.verifyLessThan(dPole, 0.1);
            testCase.verifyLessThan(dUt1 * 15.041, 0.1);   % us of UT1 as uas of rotation
        end

        function CLAIM_eop_subdailyAmplitude(testCase)
            % Claim (subdailyEopCorrection ACCURACY, accuracy page item 5): up to
            % about 0.5 mas in polar motion and 50 us in UT1. Oracle: the
            % function's own output, peak over three days; 20 % slack on the
            % claim. C measurement 2000-2030: 0.99 mas pole, 88 us UT1;
            % MJD 60300-60302: 732 uas, 64 us.
            k = (0:3*1440-1)';
            utc = referenceSystem.daySecondToEpoch( ...
                [60300 + floor(k / 1440), mod(k, 1440) * 60], "UTC");
            c = referenceSystem.subdailyEopCorrection(utc);
            uas = 1e6 * 648000 / pi;
            pole = max(hypot(c.dxp, c.dyp)) * uas;
            ut1 = max(abs(c.dut1)) * 1e6;
            fprintf(['PROBE CLAIM_eop_subdailyAmplitude: peak |pole| %.1f uas, ', ...
                'peak |dut1| %.2f us over MJD 60300-60302 (claimed ~500 uas, ~50 us)\n'], ...
                pole, ut1);
            testCase.verifyLessThan(pole, 600);
            testCase.verifyLessThan(ut1, 60);
        end

        function CLAIM_eop_lagrangeEdgeStencil(testCase)
            % Oracle: exact rational 4-point Lagrange (Python fractions) from
            % the fixture rows, stencil shifted inwards at the first and last
            % interval as interp.f and the help state; radians applied last.
            % First: MJD 57654.25 from rows 57654..57657. Last: MJD 57853.75
            % from rows 57851..57854. Linear differs by 7e-11 rad at the last.
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'test', 'fixtures', 'eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch([57654 21600; 57853 64800], "UTC");
            e = referenceSystem.interpolateEop(eop, utc);
            xpRef = [1.14508567553232281e-06; 5.56941078995230430e-08];
            ypRef = [1.68938031390367333e-06; 1.90571273840630526e-06];
            err = max(abs([e.xp - xpRef; e.yp - ypRef]));
            fprintf('PROBE CLAIM_eop_lagrangeEdgeStencil: max |xp,yp - exact| = %.3e rad at both table ends\n', err);
            testCase.verifyEqual(e.xp, xpRef, 'AbsTol', 1e-19);
            testCase.verifyEqual(e.yp, ypRef, 'AbsTol', 1e-19);
        end

        function CLAIM_eop_zonalTideInterpolationError(testCase)
            % Claim (interpolateEop ACCURACY, accuracy page item 3): on the
            % RG_ZONT2 UT1 signal, daily rows -> hourly, linear 35.7 us,
            % 4-point Lagrange 1.95 us (2020), zero with ZonalTides "restore".
            % Oracle: a series whose UT1-TAI IS the RG_ZONT2 signal, compared
            % with zonalTideEopCorrection at the hourly epochs. Over this span
            % (MJD 57656-57850) the C reimplementation gives 23.5 and 1.18 us.
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'test', 'fixtures', 'eop20c04.txt'));
            rowUtc = referenceSystem.daySecondToEpoch([eop.mjd, zeros(size(eop.mjd))], "UTC");
            rowTide = referenceSystem.zonalTideEopCorrection( ...
                referenceSystem.convertTimeScale(rowUtc, "TT"));
            eop.dut1 = rowTide.dut1 + referenceSystem.leapSecondTable("deltaAt", rowUtc);
            day = repelem((57656:57850)', 23, 1);
            sec = repmat((1:23)' * 3600, 195, 1);
            utc = referenceSystem.daySecondToEpoch([day sec], "UTC");
            queryTide = referenceSystem.zonalTideEopCorrection( ...
                referenceSystem.convertTimeScale(utc, "TT"));
            truth = queryTide.dut1;
            deltaAt = referenceSystem.leapSecondTable("deltaAt", utc);
            err = @(e) max(abs((e.dut1 - deltaAt) - truth));
            linear = err(referenceSystem.interpolateEop(eop, utc, ...
                'InterpolationMethod', "linear", 'ZonalTides', "interpolate"));
            lagrange = err(referenceSystem.interpolateEop(eop, utc, 'ZonalTides', "interpolate"));
            restored = err(referenceSystem.interpolateEop(eop, utc));
            fprintf(['PROBE CLAIM_eop_zonalTideInterpolationError: linear %.3f us, ', ...
                'Lagrange %.3f us, restore %.3e us (claimed 35.7, 1.95, 0)\n'], ...
                linear * 1e6, lagrange * 1e6, restored * 1e6);
            testCase.verifyLessThan(linear, 35.7e-6);
            testCase.verifyLessThan(lagrange, 1.95e-6);
            testCase.verifyLessThan(restored, 1e-12);
        end

        function R_eop_interpolantFrom12hSeries(testCase)
            % Suspected robustness defect: the 12h-sampled EOP 20 C04
            % dPsiDEpsilon series (a supported format) puts the C0 kink of the
            % Lagrange-interpolated EOP at noon, INSIDE every one-day panel. A
            % Python reimplementation with the repo's rsCheb gave midpoint
            % residuals of median 0.43-0.55 uas and max 2.1-4.0 uas against the
            % 0.5 uas default tolerance, so the build is expected to raise
            % toleranceNotMet, whose advice (raise Degree, shorten PanelSpan)
            % cannot help. Oracle: the documented contract that a supported
            % series yields an interpolant with the defaults.
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'test', 'fixtures', ...
                'eop20c04DPsiDEpsilon.txt'));
            span = referenceSystem.daySecondToEpoch([57660 0; 57670 0], "UTC");
            message = "built";
            worst = NaN;
            try
                ip = referenceSystem.earthOrientationInterpolant(span, 'Eop', eop);
                worst = max(ip.meta.residual);
            catch cause
                message = string(cause.identifier) + ": " + string(cause.message);
            end
            fprintf('PROBE R_eop_interpolantFrom12hSeries: %s (worst residual %.3g)\n', ...
                message, worst);
            testCase.verifyEqual(message, "built");
        end

        function L_eop_finalsColumnMapByValue(testCase)
            % Oracle: values sliced by hand (Python, 1-based columns of the
            % IERS readme) from the first row of test/fixtures/finals2000A.txt,
            % MJD 57654; units arcsec, s, ms (LOD), mas (dX, dY, both bulletins).
            % The suite checks Bulletin A dX/LOD only by magnitude and Bulletin
            % B not by value.
            root = fileparts(which('setupReferenceSystem'));
            file = fullfile(root, 'test', 'fixtures', 'finals2000A.txt');
            as2r = pi / 648000;
            mas2r = as2r * 1e-3;
            a = referenceSystem.readEop(file);
            b = referenceSystem.readEop(file, 'Bulletin', "B");
            ia = find(a.mjd == 57654, 1);
            ib = find(b.mjd == 57654, 1);
            gotA = [a.xp(ia), a.yp(ia), a.dut1(ia), a.lod(ia), a.dX(ia), a.dY(ia), ...
                a.sigma.xp(ia), a.sigma.yp(ia), a.sigma.dut1(ia), a.sigma.lod(ia), ...
                a.sigma.dX(ia), a.sigma.dY(ia)];
            wantA = [0.236297*as2r, 0.348965*as2r, -0.2691085, 1.1021e-3, ...
                0.077*mas2r, -0.049*mas2r, 0.000018*as2r, 0.000017*as2r, ...
                0.0000042, 0.0034e-3, 0.074*mas2r, 0.027*mas2r];
            gotB = [b.xp(ib), b.yp(ib), b.dut1(ib), b.dX(ib), b.dY(ib)];
            wantB = [0.236354*as2r, 0.348962*as2r, -0.2691070, -0.061*mas2r, -0.049*mas2r];
            relA = max(abs(gotA - wantA) ./ abs(wantA));
            relB = max(abs(gotB - wantB) ./ abs(wantB));
            fprintf(['PROBE L_eop_finalsColumnMapByValue: worst relative error ', ...
                'Bulletin A %.3e (12 fields), Bulletin B %.3e (5 fields), B lod isnan=%d\n'], ...
                relA, relB, isnan(b.lod(ib)));
            testCase.verifyEqual(gotA, wantA, 'RelTol', 1e-12);
            testCase.verifyEqual(gotB, wantB, 'RelTol', 1e-12);
            testCase.verifyTrue(isnan(b.lod(ib)));
        end

        function L_eop_equinoxCrossCheckIsCircular(testCase)
            % Claim under test (rotationGcrsToTrueOfDate METHOD, TestRotation
            % rotationItrsToGcrs_precision_equinoxRouteAgrees): the equinox
            % route "shares almost no arithmetic with the CIO route". SOFA
            % iauXys06a takes X, Y from the iauPnm06a matrix (iauBpn2xy) and
            % iauGst06a takes the equation of the origins from the same matrix,
            % so the two routes are the same numbers. Oracle: an independent
            % route must differ at least in rounding; SOFA's series iauXy06
            % differs from the matrix X, Y by 0.84 / 1.05 uas (C, 1990-2050).
            % FAILS while the cross-check is circular (difference exactly 0).
            day = (47892:1826:47892 + 11 * 1826)';
            tt = referenceSystem.daySecondToEpoch([day, repmat(43200, numel(day), 1)], "TT");
            [X, Y] = referenceSystem.cipCoordinates(tt);
            npb = referenceSystem.rotationGcrsToTrueOfDate(tt);
            difference = max(abs([X - squeeze(npb(3, 1, :)); Y - squeeze(npb(3, 2, :))]));
            fprintf(['PROBE L_eop_equinoxCrossCheckIsCircular: max |X,Y(cipCoordinates) - ', ...
                'npb(3,1:2)| = %.3e rad over 12 epochs (0 means identical arithmetic)\n'], difference);
            testCase.verifyGreaterThan(difference, 0);
        end

        function R_eop_finalsPredictionsUnflagged(testCase)
            % Suspected design gap: readEop discards the I/P (observed vs
            % predicted) flags of finals2000A, and interpolateEop returns
            % Bulletin A predictions without any notice. data/finals2000A.all:
            % last observed pole row MJD 61251, dX to 61332, UT1 to 61624.
            % Oracle: the help's statement that no extrapolation is performed
            % under any policy; a prediction is the IERS's extrapolation. FAILS
            % while no warning is raised.
            root = fileparts(which('setupReferenceSystem'));
            eop = referenceSystem.readEop(fullfile(root, 'data', 'finals2000A.all'));
            utc = referenceSystem.daySecondToEpoch([61300 0], "UTC");
            lastwarn('');
            e = referenceSystem.interpolateEop(eop, utc);
            [~, id] = lastwarn();
            fprintf(['PROBE R_eop_finalsPredictionsUnflagged: MJD 61300 (49 d into ', ...
                'predictions) dut1 = %.7f s, sigma.dut1 row = %.3g s, warning id "%s"\n'], ...
                e.dut1, eop.sigma.dut1(find(eop.mjd == 61300, 1)), id);
            testCase.verifyNotEmpty(id, 'Predicted EOP were returned with no notice.');
        end

    end
end

function A = localRddot(eop, daySecond, h)
%LOCALRDDOT Rddot of rotationItrsToGcrs at one UTC epoch with step h.
    utc = referenceSystem.daySecondToEpoch(daySecond, "UTC");
    [~, ~, A] = referenceSystem.rotationItrsToGcrs(utc, 'Eop', eop, ...
        'Derivatives', 2, 'DifferenceStep', h);
end
