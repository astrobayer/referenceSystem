classdef TimeProbes < matlab.unittest.TestCase
%TIMEPROBES Numerics-review probes, group TIME SYSTEMS. Not part of the repo.
%   Run with runtests('TimeProbes') on a path holding the toolbox (after
%   setupReferenceSystem). Each method prints one line 'PROBE <name>: ...'.
%   Probes for suspected defects FAIL while the defect exists.

    methods (Test)

        function N_time_glonassToUtcOnLeapEve(testCase)
            % Oracle: GLONASS = UTC + 3 h as clock labels (GLONASS ICD; the
            % toolbox help: "GLONASS is UTC advanced by three hours"). UTC
            % 2016-12-31T22:13:20 (MJD 57753, 80000 s) is GLONASS
            % 2017-01-01T01:13:20 (MJD 57754, 4400 s); the round trip
            % UTC -> GLONASS -> UTC must be the identity. Tolerance 1e-9 s:
            % the arithmetic is integer seconds, the claim is "exact".
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            utc = referenceSystem.daySecondToEpoch( ...
                [57753 75600; 57753 80000; 57753 86399.5], "UTC");
            glo = referenceSystem.convertTimeScale(utc, "GLONASS");
            back = referenceSystem.convertTimeScale(glo, "UTC");
            err = (back.day - utc.day)*86400 + (back.sec - utc.sec);
            fprintf('PROBE N_time_glonassToUtcOnLeapEve: GLONASS(1)=[%d %.3f] (expect [57754 0]), round-trip errors = [%s] s\n', ...
                glo.day(1), glo.sec(1), sprintf('%+.3f ', err));
            testCase.verifyEqual([glo.day glo.sec], [57754 0; 57754 4400; 57754 10799.5]);
            testCase.verifyEqual(err, zeros(3,1), 'AbsTol', 1e-9);
        end

        function N_time_secondsBetweenFromInsideLeapSecond(testCase)
            % Oracle: elapsed time from 2016-12-31T23:59:60.5 UTC to
            % 2017-01-01T00:00:00.5 UTC is 1.0 s by definition of the leap
            % second (and the TAI difference of the two converted epochs).
            % Accepts either the correct value (1e-9 s) or the documented
            % refusal; a silent other number fails.
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            a = referenceSystem.daySecondToEpoch([57753 86400.5], "UTC");
            b = referenceSystem.daySecondToEpoch([57754 0.5], "UTC");
            ta = referenceSystem.convertTimeScale(a, "TAI");
            tb = referenceSystem.convertTimeScale(b, "TAI");
            oracle = referenceSystem.secondsBetween(ta, tb);
            try
                interval = referenceSystem.secondsBetween(a, b);
                reverse = referenceSystem.secondsBetween(b, a);
                fprintf('PROBE N_time_secondsBetweenFromInsideLeapSecond: secondsBetween = %.6f s, reverse = %.6f s, TAI oracle = %.6f s\n', ...
                    interval, reverse, oracle);
                testCase.verifyEqual(interval, 1.0, 'AbsTol', 1e-9);
                testCase.verifyEqual(reverse, -1.0, 'AbsTol', 1e-9);
            catch cause
                fprintf('PROBE N_time_secondsBetweenFromInsideLeapSecond: refused with %s, TAI oracle = %.6f s\n', ...
                    cause.identifier, oracle);
                testCase.verifyEqual(cause.identifier, ...
                    'referenceSystem:secondsBetween:leapSecondCrossed');
            end
        end

        function N_time_taiToUtcBeyondCoverageWarns(testCase)
            % Oracle: leapSecondTable help and doc/referenceSystem_accuracy.html
            % ("Every epoch from 2029 onward raises a dubious-year warning").
            % TAI 2030-01-01 (MJD 62502) converted to UTC must raise
            % referenceSystem:leapSecondTable:dubiousYear, as UTC -> TAI does.
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            id = 'referenceSystem:leapSecondTable:dubiousYear';
            previous = warning('off', id);
            restore = onCleanup(@() warning(previous));
            clearLast = onCleanup(@() lastwarn('', ''));
            tai = referenceSystem.daySecondToEpoch([62502 43200], "TAI");
            lastwarn('', '');
            utc = referenceSystem.convertTimeScale(tai, "UTC");
            [~, idTaiToUtc] = lastwarn();
            lastwarn('', '');
            referenceSystem.convertTimeScale(utc, "TAI");
            [~, idUtcToTai] = lastwarn();
            fprintf('PROBE N_time_taiToUtcBeyondCoverageWarns: TAI->UTC warned=%d, UTC->TAI warned=%d\n', ...
                strcmp(idTaiToUtc, id), strcmp(idUtcToTai, id));
            testCase.verifyEqual(idTaiToUtc, id);
        end

        function N_time_uniformCarryStaysBelow86400(testCase)
            % Oracle: normalizeEpoch help, ".sec ... [0, 86400)" on a uniform
            % scale. A tiny negative second (here -5.55e-17 s, what
            % 0.3 - (0.1+0.2) gives) must give day-1 and sec < 86400, or day
            % and sec 0. Also epochTo(...,"datetime") must not call a TT epoch
            % a leap second. MEX not needed.
            raw = struct('day', 60000, 'sec', 0.3 - (0.1 + 0.2), 'scale', "TT");
            epoch = referenceSystem.normalizeEpoch(raw);
            twice = referenceSystem.normalizeEpoch(epoch);
            tt = referenceSystem.daySecondToEpoch([60000 32.184 - eps(32.184)], "TT");
            tai = referenceSystem.convertTimeScale(tt, "TAI");
            fprintf('PROBE N_time_uniformCarryStaysBelow86400: normalizeEpoch -> [%d %.17g], again -> [%d %.17g], TT->TAI sec = %.17g s\n', ...
                epoch.day, epoch.sec, twice.day, twice.sec, tai.sec);
            testCase.verifyLessThan(epoch.sec, 86400);
            testCase.verifyGreaterThanOrEqual(epoch.sec, 0);
            testCase.verifyEqual([twice.day twice.sec], [epoch.day epoch.sec]);
            testCase.verifyLessThan(tai.sec, 86400);
            try
                referenceSystem.epochTo(raw, "datetime");
                datetimeId = 'none';
            catch cause
                datetimeId = cause.identifier;
            end
            fprintf('PROBE N_time_uniformCarryStaysBelow86400: epochTo(TT, "datetime") error = %s\n', datetimeId);
            testCase.verifyEqual(datetimeId, 'none');
        end

        function N_time_datetimeToEpochResolution(testCase)
            % Oracle: the second of day of a datetime one fraction of a second
            % after a whole-day datetime, taken from the SHORT difference
            % (t - datetime(2024,1,1)), whose double-millisecond duration is
            % exact to ~1e-17 s; and the exact value 0.123456789 s used to
            % build it. Claim (datetimeToEpoch and epochTo help): datetime
            % resolves about 1 ns -> tolerance 1e-9 s.
            fraction = 0.123456789;
            t = datetime(2024, 1, 1) + seconds(fraction);
            shortOracle = seconds(t - datetime(2024, 1, 1));
            epoch = referenceSystem.datetimeToEpoch(t, "TT");
            back = referenceSystem.datetimeToEpoch(referenceSystem.epochTo( ...
                referenceSystem.daySecondToEpoch([60310 fraction], "TT"), "datetime"), "TT");
            fprintf('PROBE N_time_datetimeToEpochResolution: day %d, sec - exact = %.3e s, sec - shortOracle = %.3e s, daySecond->datetime->epoch error = %.3e s\n', ...
                epoch.day, epoch.sec - fraction, epoch.sec - shortOracle, back.sec - fraction);
            testCase.verifyEqual(epoch.day, 60310);
            testCase.verifyEqual(epoch.sec, fraction, 'AbsTol', 1e-9);
            testCase.verifyEqual(back.sec, fraction, 'AbsTol', 1e-9);
        end

        function CLAIM_time_leapSecondUtcToTaiIsExact(testCase)
            % Oracle: IERS Bulletin C 52: TAI - UTC = 36 s until
            % 2016-12-31T23:59:60, 37 s from 2017-01-01T00:00:00. Hence
            % UTC 23:59:60.5 = TAI (57754, 36.5) and UTC (57754, 0.5) = TAI
            % (57754, 37.5). Exact (integer-second arithmetic).
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            utc = referenceSystem.daySecondToEpoch([57753 86399.5; 57753 86400.5; 57754 0.5], "UTC");
            tai = referenceSystem.convertTimeScale(utc, "TAI");
            fprintf('PROBE CLAIM_time_leapSecondUtcToTaiIsExact: TAI = [%s] s of days [%s]\n', ...
                sprintf('%.3f ', tai.sec), sprintf('%d ', tai.day));
            testCase.verifyEqual([tai.day tai.sec], [57754 35.5; 57754 36.5; 57754 37.5], 'AbsTol', 0);
        end

        function CLAIM_time_tdbInversionWithObserver(testCase)
            % Oracle: round trip TT -> TDB -> TT is the identity. Claim
            % (convertTimeScale ACCURACY/METHOD): the one-step inversion error
            % stays under 1e-10 s. Station on the equator, where the
            % topocentric term is largest. C oracle (gcc, SOFA iauDtdb) gave
            % 4.8e-13 s worst over 2000-2050.
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            sec = (0:3600:82800)' + 0.25;
            tt = referenceSystem.daySecondToEpoch([repmat(60310, numel(sec), 1) sec], "TT");
            observer = [6378137; 0; 0];
            tdb = referenceSystem.convertTimeScale(tt, "TDB", 'Observer', observer);
            back = referenceSystem.convertTimeScale(tdb, "TT", 'Observer', observer);
            residual = (back.day - tt.day)*86400 + (back.sec - tt.sec);
            fprintf('PROBE CLAIM_time_tdbInversionWithObserver: max |TT->TDB->TT| = %.3e s over %d epochs\n', ...
                max(abs(residual)), numel(sec));
            testCase.verifyLessThan(max(abs(residual)), 1e-10);
        end

        function CLAIM_time_tdbTopocentricAmplitude(testCase)
            % Oracle: claim in convertTimeScale ACCURACY: over one day at MJD
            % 60000 an equator station departs from the geocentric TDB by
            % -1.990e-6 to +1.992e-6 s. Reproduced independently in C (SOFA
            % iauDtdb, UT1 = TT - 69.184 s): [-1.990e-6, +1.992e-6] s.
            % Tolerance 1e-8 s (the 10-minute sampling here vs 10 s in C).
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            sec = (0:600:86000)';
            tt = referenceSystem.daySecondToEpoch([repmat(60000, numel(sec), 1) sec], "TT");
            geo = referenceSystem.convertTimeScale(tt, "TDB");
            topo = referenceSystem.convertTimeScale(tt, "TDB", 'Observer', [6378137; 0; 0], 'Dut1', 0);
            d = (topo.day - geo.day)*86400 + (topo.sec - geo.sec);
            fprintf('PROBE CLAIM_time_tdbTopocentricAmplitude: topo - geo in [%.4e, %.4e] s\n', min(d), max(d));
            testCase.verifyEqual([min(d) max(d)], [-1.990e-6 1.992e-6], 'AbsTol', 1e-8);
        end

        function CLAIM_time_eraRateMatchesDefinition(testCase)
            % Oracle: IAU 2000 defining expression, rate 2*pi*1.00273781191135448
            % /86400 rad/s (iersConstants().eraRatePerUt1Second). Claim: 6.8e-19
            % rad/s difference, test holds it to 1e-17. gcc/SOFA gives -6.78e-19.
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            rate = referenceSystem.earthRotationAngleRate();
            exact = referenceSystem.iersConstants().eraRatePerUt1Second;
            fprintf('PROBE CLAIM_time_eraRateMatchesDefinition: rate - exact = %.3e rad/s\n', rate - exact);
            testCase.verifyLessThan(abs(rate - exact), 1e-17);
        end

        function CLAIM_time_tcbAgainstSofaFormula(testCase)
            % Oracle: IAU 2006 B3 evaluated independently in the order SOFA
            % iauTdbtcb uses, from the published constants (not iersConstants):
            % TCB - TDB = L_B/(1-L_B)*(TDB - T0) - TDB0/(1-L_B), T0 = MJD 43144
            % + 32.184 s, L_B = 1.550519768e-8, TDB0 = -6.55e-5 s. Tolerance
            % 3e-11 s = two resolution units of the seconds field near 86400.
            testCase.assumeTrue(referenceSystem.mexInfo().built, 'MEX not built');
            tdb = referenceSystem.daySecondToEpoch([51544 0.5; 60310 43200.25; 69807 86399.75], "TDB");
            tcb = referenceSystem.convertTimeScale(tdb, "TCB");
            lb = 1.550519768e-8; tdb0 = -6.55e-5;
            elapsed = (tdb.day - 43144)*86400 + (tdb.sec - 32.184);
            expected = lb/(1 - lb)*elapsed - tdb0/(1 - lb);
            got = (tcb.day - tdb.day)*86400 + (tcb.sec - tdb.sec);
            fprintf('PROBE CLAIM_time_tcbAgainstSofaFormula: max |TCB-TDB - formula| = %.3e s\n', max(abs(got - expected)));
            testCase.verifyLessThan(max(abs(got - expected)), 3e-11);
        end

    end
end
