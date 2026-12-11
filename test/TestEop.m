classdef TestEop < matlab.unittest.TestCase
%TESTEOP Layer L1 test suite — Earth orientation parameters.
%
%   Covers readEop (with downloadData and dataCatalogue for the EOP series),
%   interpolateEop and the two tidal corrections. The correction-sense
%   contract spans all three, so both
%   directions of it — acceptance of an additive correction and rejection of a
%   regularization one — are asserted here.
%
%   Fixtures are genuine IERS excerpts of about 200 rows, cut from the four
%   supplied series and deliberately spanning MJD 57654 to 57854, which
%   straddles the 2017-01-01 leap second. That span is not a convenience: the
%   leap-second interpolation test needs a real boundary in real data, and a
%   fixture that avoided one would make the most likely defect in this layer
%   untestable.
%
%   ONE FIXTURE SITS SOMEWHERE ELSE ON PURPOSE. eop20c04PreUtc.txt is 111 rows
%   of the same EOP 20 C04 product spanning MJD 41267 to 41377, straddling
%   1972-01-01 - the start of the modern UTC era rather than a leap second. It
%   is not in the fixtureName sweep, which enumerates FORMATS and would be
%   saying something different if a second entry of one format were added to
%   it. Issue #15 is why it exists: the series this toolbox ships begins in
%   1962, and the rows before 1972 have to be dropped rather than interpolated
%   through, because UT1 - UTC steps 0.107873 s across that date and the step
%   is not an integer.
%
%   The class lives outside +referenceSystem and calls referenceSystem.*
%   explicitly; it must never import the package.
%
% -------------------------------------------------------------------------
% referenceSystem v9.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-25 13:10 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    properties (Constant)
        % The 2017-01-01 leap second: MJD 57753 is 86401 s long, 57754 is the
        % first day of TAI - UTC = 37 s.
        LeapDayMjd = 57753
    end

    properties (TestParameter)
        % Every format the registry claims to support, so that a format added
        % without a fixture fails here rather than in a user's session.
        fixtureName = {'eop14c04.txt', 'eop20c04.txt', ...
            'eop20c04DPsiDEpsilon.txt', 'finals2000A.txt'}
    end

    methods (Test, TestTags = {'contract'})

        function downloadData_contract_rejectsAnUnknownSeriesWithoutTheNetwork(testCase)
            % A series the catalogue does not
            % hold is refused before the pool is resolved and before any
            % transfer, so offline and in microseconds; so is a Series given
            % without the product "EOP", and a product that is no pool folder.
            refuse = @(url, ~, ~) error('TestEop:unexpectedDownload', ...
                'A download of %s was attempted.', url);
            testCase.verifyError(@() referenceSystem.downloadData("EOP", ...
                Series = "EOP 21 C04", Downloader = refuse, Verbose = false), ...
                'referenceSystem:downloadData:unknownSeries');
            testCase.verifyError(@() referenceSystem.downloadData("SPICE", ...
                Series = "finals2000A", Downloader = refuse, Verbose = false), ...
                'referenceSystem:downloadData:seriesWithoutEop');
            testCase.verifyError(@() referenceSystem.downloadData("GRAVITY"), ...
                'MATLAB:validators:mustBeMember');
        end

        function readEop_contract_refusesAMissingFile(testCase)
            % 7.0.0: a missing file is refused with an identifier of readEop,
            % as readEphemeris, readImu1b and readInterpolant do, instead of
            % MATLAB:validators:mustBeFile. Fails on 6.x, which raised the
            % validator's identifier.
            absent = fullfile(tempname(), "absent_eop.txt");
            testCase.verifyError(@() referenceSystem.readEop(absent), ...
                'referenceSystem:readEop:fileNotFound');
        end

        function readEop_contract_refusesARelativePath(testCase)
            % 9.1, docs/DATA_POOL.md section 1 as amended 2026-12-11: a BARE
            % file name which() finds on the MATLAB path (here the current
            % folder, which holds the committed series) is read, from the
            % full path which() names, and gives what the absolute path
            % gives. A name with a folder part and a bare name nowhere on the
            % path are refused as relative (9.0).
            folder = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'data');
            name = "eopc04.1962-now";
            testCase.assertTrue(isfile(fullfile(folder, name)));
            previousFolder = pwd;
            restoreFolder = onCleanup(@() cd(previousFolder));
            cd(folder);
            testCase.verifyError(@() referenceSystem.readEop("./" + name), ...
                'referenceSystem:readEop:pathNotAbsolute');
            testCase.verifyError(@() referenceSystem.readEop("zz_no_such_eopc04"), ...
                'referenceSystem:readEop:pathNotAbsolute');
            eop = referenceSystem.readEop(fullfile(folder, name));
            testCase.verifyNotEmpty(eop.mjd, 'The same file by absolute path must be read.');
            bare = referenceSystem.readEop(name);
            testCase.verifyEqual(bare.mjd, eop.mjd, 'A bare name on the path reads the same file.');
        end

        function readEop_contract_refusesAnUnreadableFile(testCase)
            % 8.0.0: a file that exists but cannot be opened is refused with
            % unreadableFile, no longer with noData, which means "no data row
            % of the identified layout". The condition is built the way each
            % platform allows: on Windows another handle holds the file with
            % no sharing (fopen then fails with a sharing violation, whatever
            % the account); elsewhere the read permission is removed, which
            % an account that ignores permissions (root) still reads through,
            % so there the test is filtered, not passed.
            folder = tempname();
            mkdir(folder);
            locked = fullfile(folder, "locked_eop.txt");
            copyfile(testCase.fixture('eop20c04.txt'), locked);
            restore = onCleanup(@() TestEop.removeLockedFolder(folder, locked));
            if ispc
                holder = System.IO.File.Open(char(locked), ...
                    System.IO.FileMode.Open, System.IO.FileAccess.Read, ...
                    System.IO.FileShare.None);
                release = onCleanup(@() holder.Close());
            else
                [status, ~] = system("chmod a-r '" + locked + "'");
                testCase.assumeEqual(status, 0, ...
                    'Read permission cannot be revoked on this file system.');
            end
            probe = fopen(locked, 'r');
            if probe >= 0
                fclose(probe);
            end
            testCase.assumeLessThan(probe, 0, ...
                'This account can read a file without read permission.');

            testCase.verifyError(@() referenceSystem.readEop(locked), ...
                'referenceSystem:readEop:unreadableFile');
            % The handle must close before the folder is deleted, and MATLAB
            % does not promise an order in which locals are destroyed.
            clear release
        end

        function readEop_contract_returnsDocumentedFields(testCase, fixtureName)
            eop = referenceSystem.readEop(testCase.fixture(fixtureName));

            testCase.verifyClass(eop, 'struct');
            testCase.verifySize(eop, [1 1]);
            testCase.verifyEqual(sort(string(fieldnames(eop))), ...
                sort(["mjd"; "xp"; "yp"; "dut1"; "lod"; "dX"; "dY"; ...
                "sigma"; "meta"]));
            testCase.verifyEqual(sort(string(fieldnames(eop.sigma))), ...
                sort(["xp"; "yp"; "dut1"; "lod"; "dX"; "dY"]));
            testCase.verifyEqual(sort(string(fieldnames(eop.meta))), ...
                sort(["series"; "cipModel"; "cipModelSource"; ...
                "cipModelStatement"; "poleOffsetType"; "itrf"; "file"; ...
                "readTime"; "nRows"; "mjdRange"; "samplingHour"; "bulletin"; ...
                "lastObservedMjd"]));

            rowCount = numel(eop.mjd);
            testCase.verifyGreaterThan(rowCount, 150);
            for name = ["xp", "yp", "dut1", "lod", "dX", "dY"]
                testCase.verifySize(eop.(name), [rowCount 1], ...
                    "Field " + name + " is not a column of one value per row.");
            end
            testCase.verifyEqual(eop.meta.nRows, rowCount);
        end

        function readEop_contract_identifiesEveryFixtureFormat(testCase)
            % Auto-detection is the part of readEop most likely to rot when a new
            % series appears, so the mapping is asserted explicitly rather than
            % through a round trip.
            expected = ["eop14c04.txt",             "EOP 14 C04"
                        "eop20c04.txt",             "EOP 20 C04"
                        "eop20c04DPsiDEpsilon.txt", "EOP 20 C04 dPsiDEpsilon"
                        "finals2000A.txt",          "finals2000A"];

            for k = 1:size(expected, 1)
                eop = referenceSystem.readEop(testCase.fixture(expected(k,1)));
                testCase.verifyEqual(eop.meta.series, expected(k,2), ...
                    "Fixture " + expected(k,1) + " was identified wrongly.");
            end
        end

        function readEop_contract_rejectsUnidentifiableFile(testCase)
            % If the format cannot be identified, error. Never
            % default, because a wrong column map produces a plausible series.
            scratch = fullfile(tempdir, "referenceSystem_notAnEopFile.txt");
            cleanup = onCleanup(@() TestEop.deleteIfPresent(scratch));
            writelines(["this is not an EOP series"; "1 2 3"], scratch);

            testCase.verifyError(@() referenceSystem.readEop(scratch), ...
                'referenceSystem:readEop:unknownFormat');
        end

        function readEop_contract_reportsThroughInfoNeverByPrinting(testCase)
            % v1 printed unconditionally on every call. Library
            % code must not print, so the diagnostics leave through info and
            % the absence of output is asserted rather than assumed.
            % The captured names must not collide with a MATLAB function.
            % Written as "[eop, info] = ..." this test failed, not because
            % readEop printed anything, but because evalc warned that the
            % identifier "info" no longer referred to the built-in function of
            % that name -- a warning about the TEST, captured by the test, and
            % reported as though the function under test had printed it. The
            % names below are chosen to shadow nothing.
            fixtureFile = char(testCase.fixture('eop20c04.txt'));
            printed = evalc(['[eopSeries, readInfo] = ' ...
                'referenceSystem.readEop("' fixtureFile '");']);

            testCase.verifyEmpty(strtrim(printed), ...
                "readEop printed to the command window: " + printed);
            testCase.verifyEqual(sort(string(fieldnames(readInfo))), ...
                sort(["rowsRead"; "rowsKept"; "rowsIncomplete"; "gapCount"; ...
                "largestGap"; "duration"]));
            testCase.verifyEqual(readInfo.rowsKept, eopSeries.meta.nRows);
            testCase.verifyEqual(readInfo.gapCount, 0, ...
                'The C04 fixtures are contiguous and must report no gap.');
        end

        function readEop_contract_bulletinBIsFinalsOnly(testCase)
            testCase.verifyError(@() referenceSystem.readEop( ...
                testCase.fixture('eop20c04.txt'), 'Bulletin', "B"), ...
                'referenceSystem:readEop:unsupportedBulletin');

            % finals2000A does carry both, and they differ: Bulletin A is the
            % rapid solution, Bulletin B the final one.
            bulletinA = referenceSystem.readEop( ...
                testCase.fixture('finals2000A.txt'), 'Bulletin', "A");
            bulletinB = referenceSystem.readEop( ...
                testCase.fixture('finals2000A.txt'), 'Bulletin', "B");
            testCase.verifyEqual(bulletinA.meta.bulletin, "A");
            testCase.verifyEqual(bulletinB.meta.bulletin, "B");
            testCase.verifyNotEqual(bulletinA.xp, bulletinB.xp);
        end

        function readEop_contract_keepsWherePredictionsBegin(testCase)
            % 7.2.0. finals2000A flags each Bulletin A channel I
            % (IERS value) or P (prediction), at characters 17, 58 and 96;
            % the flags were dropped, so a prediction read as an observation.
            % Oracle: a copy of the fixture with the last 10 pole and UT1
            % rows and the last 20 nutation rows flagged P. Bulletin B and
            % C04 are observed to their last row.
            scratch = TestEop.finalsWithPredictions(10, 20);
            cleanup = onCleanup(@() TestEop.deleteIfPresent(scratch));

            eop = referenceSystem.readEop(scratch);
            testCase.verifyEqual(eop.meta.lastObservedMjd, ...
                struct('pole', 57844, 'dut1', 57844, 'nutation', 57834));

            final = referenceSystem.readEop(scratch, 'Bulletin', "B");
            testCase.verifyEqual(final.meta.lastObservedMjd, ...
                struct('pole', 57854, 'dut1', 57854, 'nutation', 57854));
            % Bulletin B came back empty until 7.2.0: the MJD was skipped
            % with the Bulletin A columns. Oracle: the last row of the file,
            % characters 135-165 (xp 0.011606", UT1-UTC 0.4554240 s).
            testCase.verifyEqual(final.meta.nRows, eop.meta.nRows);
            testCase.verifyEqual(final.mjd(end), 57854);
            testCase.verifyEqual(final.xp(end), 0.011606* ...
                referenceSystem.iersConstants().arcsecondsToRadians, 'RelTol', 1e-14);
            testCase.verifyEqual(final.dut1(end), 0.4554240, 'RelTol', 1e-14);
            c04 = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            testCase.verifyEqual(c04.meta.lastObservedMjd.pole, c04.mjd(end));
        end

        function interpolateEop_contract_rejectsNonUtcEpoch(testCase)
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            tt = referenceSystem.daySecondToEpoch([57700 0], "TT");

            testCase.verifyError( ...
                @() referenceSystem.interpolateEop(eop, tt), ...
                'referenceSystem:interpolateEop:wrongScale');
        end

        function interpolateEop_contract_rejectsSeriesWithoutMeta(testCase)
            % meta travels with the data, unbroken.
            % A series that has lost it cannot reach the rotation, so it is refused here
            % rather than silently interpolated into something unusable.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            stripped = rmfield(eop, 'meta');
            utc = referenceSystem.daySecondToEpoch([57700 0], "UTC");

            testCase.verifyError( ...
                @() referenceSystem.interpolateEop(stripped, utc), ...
                'referenceSystem:interpolateEop:missingMeta');
        end

        function interpolateEop_contract_extrapolationPolicies(testCase)
            % THIS TEST ASSERTS A WARNING, SO IT CONSUMES IT. The report lists
            % warnings nobody claimed, and an asserted warning is claimed.
            % Registered as a cleanup so it fires on pass, on failure and on a
            % filtered assumption alike. See WarningRecordingPlugin.
            consumeWarning = onCleanup(@() lastwarn('', ''));
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            outside = referenceSystem.daySecondToEpoch( ...
                [eop.mjd(end) + 5, 0], "UTC");

            testCase.verifyError( ...
                @() referenceSystem.interpolateEop(eop, outside), ...
                'referenceSystem:interpolateEop:outOfRange');

            held = testCase.verifyWarning( ...
                @() referenceSystem.interpolateEop(eop, outside, ...
                'ExtrapolationPolicy', "hold"), ...
                'referenceSystem:interpolateEop:extrapolatedEop');
            testCase.verifyEqual(held.xp, eop.xp(end), 'AbsTol', 0, ...
                'The hold policy must clamp to the edge value exactly.');
            testCase.verifyEqual(held.meta.nOutsideTable, 1);

            marked = referenceSystem.interpolateEop(eop, outside, ...
                'ExtrapolationPolicy', "nan");
            testCase.verifyTrue(isnan(marked.xp));
        end

        function interpolateEop_contract_ignoresPreUtcRowsAndSaysSo(testCase)
            % ISSUE #15. The series this toolbox ships begins in 1962 and the
            % leap-second machinery begins in 1972, so every row in between is
            % outside the model. Before this rule the whole call failed inside
            % leapSecondTable, naming rows a 2020 query never touched.
            %
            % THIS TEST ASSERTS A WARNING, SO IT CONSUMES IT.
            consumeWarning = onCleanup(@() lastwarn('', ''));
            eop = referenceSystem.readEop(testCase.fixture('eop20c04PreUtc.txt'));
            firstUtcDay = TestEop.firstUtcDay();

            % The fixture must actually straddle the boundary, or this test
            % passes while testing nothing. Derived from the table, not from a
            % literal, so an override moves both together.
            nBefore = sum(eop.mjd < firstUtcDay);
            testCase.assertGreaterThan(nBefore, 0, ...
                'The fixture no longer reaches back before the UTC epoch.');

            utc = referenceSystem.daySecondToEpoch([firstUtcDay + 10, 0], "UTC");
            sampled = testCase.verifyWarning( ...
                @() referenceSystem.interpolateEop(eop, utc), ...
                'referenceSystem:interpolateEop:preUtcRowsIgnored');

            testCase.verifyEqual(sampled.meta.nPreUtcRowsIgnored, nBefore, ...
                'The count in meta must be the number of rows actually dropped.');
            testCase.verifyTrue(all(isfinite([sampled.xp, sampled.yp, ...
                sampled.dut1, sampled.lod, sampled.dX, sampled.dY])), ...
                'A query inside the usable span returned a non-finite value.');
        end

        function interpolateEop_contract_refusesAQueryBeforeTheUtcEpoch(testCase)
            % The extrapolation policy governs epochs outside the TABLE, which
            % is a property of the file. This one is outside the MODEL, so no
            % policy relaxes it - asserted for all three rather than for the
            % default alone, because a policy that quietly returned NaN or the
            % 1972 edge value here would be a forbidden silent degradation.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04PreUtc.txt'));
            early = referenceSystem.daySecondToEpoch( ...
                [TestEop.firstUtcDay() - 5, 0], "UTC");

            for policy = ["error", "hold", "nan"]
                testCase.verifyError( ...
                    @() referenceSystem.interpolateEop(eop, early, ...
                    'ExtrapolationPolicy', policy), ...
                    'referenceSystem:interpolateEop:beforeUtcEpoch', ...
                    "Policy " + policy + " must not relax the UTC-era limit.");
            end
        end

        function interpolateEop_contract_refusesASeriesWithTooFewUsableRows(testCase)
            % Trimming makes a new state reachable: a series that keeps fewer
            % than the two rows an interpolation needs. Left to interp1 it
            % would surface as a MATLAB internal identifier naming a grid
            % vector, which says nothing about why the rows went away.
            consumeWarning = onCleanup(@() lastwarn('', ''));
            eop = referenceSystem.readEop(testCase.fixture('eop20c04PreUtc.txt'));
            firstUtcDay = TestEop.firstUtcDay();

            keep = eop.mjd < firstUtcDay;
            keep(find(eop.mjd >= firstUtcDay, 1)) = true;   % exactly one usable row
            cut = TestEop.selectRows(eop, keep);
            utc = referenceSystem.daySecondToEpoch([firstUtcDay, 0], "UTC");

            testCase.verifyError( ...
                @() referenceSystem.interpolateEop(cut, utc), ...
                'referenceSystem:interpolateEop:tooFewUsableRows');
        end

        function interpolateEop_contract_sigmaNeedsTheSigmaOfTheSeries(testCase)
            % 8.0.1: Sigma=true on a series without .sigma was a raw
            % "Unrecognized field name" deep in the function; it is now
            % refused by name before anything is computed.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            stripped = rmfield(eop, 'sigma');
            utc = referenceSystem.daySecondToEpoch([57700 3600], "UTC");

            testCase.verifyError(@() referenceSystem.interpolateEop( ...
                stripped, utc, 'Sigma', true), ...
                'referenceSystem:interpolateEop:noSigma');
            withoutSigma = referenceSystem.interpolateEop(stripped, utc);
            testCase.verifyFalse(isfield(withoutSigma, 'sigma'));
        end

        function interpolateEop_contract_sigmaIsOptional(testCase)
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch([57700 3600], "UTC");

            withoutSigma = referenceSystem.interpolateEop(eop, utc);
            withSigma = referenceSystem.interpolateEop(eop, utc, 'Sigma', true);

            testCase.verifyFalse(isfield(withoutSigma, 'sigma'));
            testCase.verifyTrue(isfield(withSigma, 'sigma'));
            testCase.verifyGreaterThan(withSigma.sigma.xp, 0);
        end

        function interpolateEop_contract_refusesAMissingFrameValue(testCase)
            % finals2000A leaves dX, dY and the length of day blank in its
            % predictions, and a blank read as NaN used to reach the rotation
            % as an all-NaN matrix with no error. A frame quantity missing in
            % the stencil of an epoch inside the table is refused by name, for
            % every method - the spline, which skips a NaN row rather than
            % propagating it, included. lod is not a frame quantity: it passes
            % through as NaN, and an epoch whose stencil is clear still works.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            gap = find(eop.mjd == 57700);
            eop.dX(gap) = NaN;
            eop.lod(gap) = NaN;
            inside = referenceSystem.daySecondToEpoch([57699 43200], "UTC");
            clear = referenceSystem.daySecondToEpoch([57720 43200], "UTC");

            for method = ["lagrange", "linear", "spline"]
                testCase.verifyError(@() referenceSystem.interpolateEop(eop, ...
                    inside, 'InterpolationMethod', method), ...
                    'referenceSystem:interpolateEop:missingValue', ...
                    "A missing dX was not refused under " + method + ".");
                away = referenceSystem.interpolateEop(eop, clear, 'InterpolationMethod', method);
                testCase.verifyTrue(isfinite(away.dX), ...
                    "An epoch clear of the gap lost its dX under " + method + ".");
            end

            eop.dX(gap) = eop.dX(gap - 1);
            passed = referenceSystem.interpolateEop(eop, inside);
            testCase.verifyTrue(isnan(passed.lod), ...
                'A missing lod must pass through as NaN, not be invented.');
        end

        function tidalCorrections_contract_carryTheirSense(testCase)
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            utc = referenceSystem.daySecondToEpoch([57700 0; 57700 3600], "UTC");
            tt = referenceSystem.convertTimeScale(utc, "TT");

            subdaily = referenceSystem.subdailyEopCorrection(utc);
            zonal = referenceSystem.zonalTideEopCorrection(tt);

            testCase.verifyEqual(subdaily.sense, "additive");
            testCase.verifyEqual(zonal.sense, "regularization");
            testCase.verifyEqual(sort(string(fieldnames(subdaily))), ...
                sort(["dxp"; "dyp"; "dUt1"; "sense"; "source"; "model"]));
            testCase.verifyEqual(sort(string(fieldnames(zonal))), ...
                sort(["dUt1"; "dlod"; "domega"; "sense"; "source"; "model"]));
            % No dlod on the sub-daily struct, because it would
            % be the libration part only and would look like the whole.
            testCase.verifyFalse(isfield(subdaily, 'dlod'));
        end

        function tidalCorrections_contract_refuseTheWrongScale(testCase)
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            utc = referenceSystem.daySecondToEpoch([57700 0], "UTC");
            tt = referenceSystem.convertTimeScale(utc, "TT");

            testCase.verifyError( ...
                @() referenceSystem.subdailyEopCorrection(tt), ...
                'referenceSystem:subdailyEopCorrection:wrongScale');
            testCase.verifyError( ...
                @() referenceSystem.zonalTideEopCorrection(utc), ...
                'referenceSystem:zonalTideEopCorrection:wrongScale');
        end

    end

    methods (Test, TestTags = {'reference'})

        function readEop_reference_matchesThePublishedRow(testCase)
            % Independently derived literals: the values are read off the
            % fixture files by eye and converted by hand, so this test checks
            % the column map and the unit conversion together. A shifted map
            % passes every structural test and fails here.
            as2r = referenceSystem.iersConstants().arcsecondsToRadians;

            % eopc04_20, first fixture row, MJD 57654.00:
            %   x = 0.236326"  y = 0.348944"  UT1-UTC = -0.2691148 s
            %   dX = 0.000052" dY = -0.000042"
            eop20 = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            testCase.verifyEqual(eop20.mjd(1), 57654);
            testCase.verifyEqual(eop20.xp(1), 0.236326*as2r, 'RelTol', 1e-14);
            testCase.verifyEqual(eop20.yp(1), 0.348944*as2r, 'RelTol', 1e-14);
            testCase.verifyEqual(eop20.dut1(1), -0.2691148, 'RelTol', 1e-14);
            testCase.verifyEqual(eop20.dX(1), 0.000052*as2r, 'RelTol', 1e-12);
            testCase.verifyEqual(eop20.dY(1), -0.000042*as2r, 'RelTol', 1e-12);

            % finals2000A, MJD 57654: Bulletin A dX and dY are in
            % MILLIarcseconds, and LOD is in MILLIseconds. Getting either unit
            % wrong is a factor of 1000 that no round trip would notice.
            finals = referenceSystem.readEop(testCase.fixture('finals2000A.txt'));
            row = find(finals.mjd == 57654, 1);
            testCase.assertNotEmpty(row, 'MJD 57654 is missing from the fixture.');
            testCase.verifyLessThan(abs(finals.dX(row)), 1e-3*as2r, ...
                'dX looks like arcseconds, not milliarcseconds.');
            testCase.verifyLessThan(abs(finals.lod(row)), 0.01, ...
                'LOD looks like milliseconds, not seconds.');
        end

        function readEop_reference_agreesAcrossSeries(testCase)
            % The four fixtures describe the same days of the same Earth, so
            % they must agree to the level analysis centres differ. This is a
            % genuinely independent check of the two column maps at once: it
            % cannot be satisfied by any self-consistent misreading.
            as2r = referenceSystem.iersConstants().arcsecondsToRadians;
            c04 = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            finals = referenceSystem.readEop(testCase.fixture('finals2000A.txt'));

            [common, inC04, inFinals] = intersect(c04.mjd, finals.mjd);
            testCase.assertGreaterThan(numel(common), 100);

            testCase.verifyLessThan( ...
                max(abs(c04.xp(inC04) - finals.xp(inFinals))), 0.001*as2r, ...
                'C04 and finals2000A disagree in xp beyond 1 mas.');
            testCase.verifyLessThan( ...
                max(abs(c04.dut1(inC04) - finals.dut1(inFinals))), 1e-3, ...
                'C04 and finals2000A disagree in UT1-UTC beyond 1 ms.');
        end

        function readEop_reference_recordsWhatTheFileSaysAboutTheCipModel(testCase)
            % No IERS file examined states IAU2006/2000A; both
            % 20 C04 products carry the identical line "IAU 2000", on the
            % CIO-based and on the equinox-based product of one solution, which
            % is why that line is recorded verbatim and is not read as a model
            % reference. The registry value is a stated decision and says so.
            eop20 = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            eopPsi = referenceSystem.readEop( ...
                testCase.fixture('eop20c04DPsiDEpsilon.txt'));
            eop14 = referenceSystem.readEop(testCase.fixture('eop14c04.txt'));

            testCase.verifyEqual(eop20.meta.cipModelStatement, "IAU 2000");
            testCase.verifyEqual(eopPsi.meta.cipModelStatement, "IAU 2000", ...
                ['The equinox-based product carries the same statement as ', ...
                'the CIO-based one; if that ever stops being true the line ', ...
                'may be readable as a model reference after all.']);
            testCase.verifyEqual(eop14.meta.cipModelStatement, "");

            for eop = [eop20, eopPsi, eop14]
                testCase.verifyEqual(eop.meta.cipModel, "IAU2006/2000A");
                testCase.verifyEqual(eop.meta.cipModelSource, "format registry");
            end

            overridden = referenceSystem.readEop( ...
                testCase.fixture('eop20c04.txt'), 'CipModel', "IAU2000A");
            testCase.verifyEqual(overridden.meta.cipModel, "IAU2000A");
            testCase.verifyEqual(overridden.meta.cipModelSource, "caller");
        end

        function zonalTideEopCorrection_reference_publishedTestCase(testCase)
            % RG_ZONT2.F published test case: T = 0.07995893223819302 centuries
            % of TT since J2000.0, which is TT MJD 54465.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            tt = referenceSystem.daySecondToEpoch([54465 0], "TT");

            correction = referenceSystem.zonalTideEopCorrection(tt);

            testCase.verifyEqual(correction.dUt1, 7.983287678576557467e-2, ...
                'AbsTol', 1e-15);
            testCase.verifyEqual(correction.dlod, 5.035331113978199288e-5, ...
                'AbsTol', 1e-18);
            testCase.verifyEqual(correction.domega, -4.249711616463017e-14, ...
                'AbsTol', 1e-27);
        end

        function subdailyEopCorrection_reference_matchesTheModelSum(testCase)
            % The three model outputs are published individually and are summed
            % here, so the sum is bracketed against the published literal of
            % the dominant component. ORTHO_EOP's own test case is at MJD
            % 47100; PMSDNUT2 and UTLIBR add at most about 30 uas and 3 us at
            % any epoch, so the total must sit inside those windows.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            as2r = referenceSystem.iersConstants().arcsecondsToRadians;
            utc = referenceSystem.daySecondToEpoch([47100 0], "UTC");

            correction = referenceSystem.subdailyEopCorrection(utc);

            testCase.verifyEqual(correction.dxp, -162.8386e-6*as2r, ...
                'AbsTol', 40e-6*as2r);
            testCase.verifyEqual(correction.dyp, 117.7908e-6*as2r, ...
                'AbsTol', 40e-6*as2r);
            testCase.verifyEqual(correction.dUt1, -23.3909e-6, 'AbsTol', 4e-6);
        end

    end

    methods (Test, TestTags = {'precision'})

        function interpolateEop_precision_stencilEpochPutsTheShouldersOnOneCubic(testCase)
            % 7.1.0. Around a table row each epoch normally reads its own
            % cubic, so the second difference (f(t+h) - 2f(t) + f(t-h))/h^2 at
            % 0h averages two slopes and depends on h: for xp at MJD 57791 it
            % is about twice as large at h = 100 s as at h = 200 s. With the
            % centre as StencilEpoch all three samples are on one cubic, whose
            % second difference is its exact second derivative for every h.
            % Tolerance 1e-24 rad/s^2: the rounding of three values near
            % 1e-6 rad over h^2 = 1e4 s^2 is below 1e-25.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            curvature = zeros(2, 1);
            for k = 1:2
                h = 100*k;
                sample = referenceSystem.daySecondToEpoch( ...
                    [57791 -h; 57791 0; 57791 h], "UTC");
                centre = referenceSystem.daySecondToEpoch(repmat([57791 0], 3, 1), "UTC");
                shared = referenceSystem.interpolateEop(eop, sample, ...
                    'StencilEpoch', centre);
                curvature(k) = (shared.xp(3) - 2*shared.xp(2) + shared.xp(1))/h^2;
                own = referenceSystem.interpolateEop(eop, sample);
                testCase.verifyEqual(shared.xp(2), own.xp(2), ...
                    'The centre value must not move.');
            end
            testCase.verifyEqual(curvature(1), curvature(2), 'AbsTol', 1e-24);

            testCase.verifyError(@() referenceSystem.interpolateEop(eop, sample, ...
                'StencilEpoch', referenceSystem.daySecondToEpoch([57791 0], "UTC")), ...
                'referenceSystem:interpolateEop:stencilEpochMismatch');
        end

        function interpolateEop_precision_leapSecondBoundary(testCase)
            % The single most likely defect in
            % this layer. UT1 - UTC steps by one second at 2017-01-01.
            % Interpolating it directly smears a fraction of that second into
            % UT1; interpolating UT1 - TAI does not. The tolerance bounds the
            % curvature of UT1 - TAI over one day, which is the algorithmic
            % quantity at stake, and is nowhere near one second.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            leapDay = TestEop.LeapDayMjd;

            second = (0:600:86400-600)';
            utc = referenceSystem.daySecondToEpoch( ...
                [[leapDay*ones(numel(second),1); (leapDay+1)*ones(numel(second),1)], ...
                 [second; second]], "UTC");

            interpolated = referenceSystem.interpolateEop(eop, utc);

            % UT1 - TAI is what must be smooth. Reconstruct it and check that
            % its second difference stays at the curvature level rather than
            % showing a one-second step.
            deltaAt = referenceSystem.leapSecondTable("deltaAt", utc);
            ut1MinusTai = interpolated.dut1 - deltaAt;
            step = diff(ut1MinusTai);

            testCase.verifyLessThan(max(abs(diff(step))), 1e-6, ...
                ['UT1 - TAI is not smooth across the leap second: the ', ...
                'interpolation is being done on UT1 - UTC somewhere.']);
            testCase.verifyGreaterThan(max(abs(diff(interpolated.dut1))), 0.5, ...
                ['UT1 - UTC shows no step across the leap second, which ', ...
                'means the leap second was not applied at all.']);
        end

        function interpolateEop_precision_ut1MinusUtcHoldsItsDayThroughTheLeapSecond(testCase)
            % THE STEP IN UT1 - UTC BELONGS AT 0h, AND IT ONCE CAME A
            % SECOND EARLY. The leap-second count was read at day + sec/86400,
            % which lands 23:59:60.x on the next day, and so do the last 0.3 us
            % before it, where an MJD double rounds up. There dut1 came back a
            % second high, UT1 = UTC + dut1 ran a second ahead, and the
            % rotation was off by 7.2e-5 rad. The test above could not see it:
            % its samples are 600 s apart and none lies in that second.
            %
            % THE TOLERANCE IS ONE MICROSECOND, and the error it separates from
            % the defect is the change UT1 - UTC itself makes within one second
            % of the leap: the day's excess length of day, about 1 ms per day,
            % moves it by about 1e-8 s per second. The defect is a whole second.
            % Both are logged.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            leapDay = TestEop.LeapDayMjd;
            label = [leapDay, 86399.5; leapDay, 86400 - 2e-7; leapDay, 86400.5; ...
                leapDay + 1, 0.5];
            utc = referenceSystem.daySecondToEpoch(label, "UTC");

            dut1 = referenceSystem.interpolateEop(eop, utc).dut1;

            sameDay = dut1(2:3) - dut1(1);
            testCase.log(1, sprintf(['dut1 minus its 23:59:59.5 value: %.3g s ', ...
                '0.2 us before 23:59:60, %.3g s at 23:59:60.5; step at 0h %.9f s'], ...
                sameDay(1), sameDay(2), dut1(4) - dut1(3)));
            testCase.verifyEqual(sameDay, [0; 0], 'AbsTol', 1e-6, ...
                ['UT1 - UTC changed convention before 0h: the leap-second count ', ...
                'is being read at day + sec/86400 rather than on the day.']);
            testCase.verifyEqual(dut1(4) - dut1(3), 1, 'AbsTol', 1e-6, ...
                'UT1 - UTC must step by the whole leap second at 0h.');
        end

        function interpolateEop_precision_theUtcTrimIsNeutral(testCase)
            % THE WHOLE CLAIM OF THE REPAIR, IN ONE ASSERTION: dropping the
            % pre-1972 rows inside the function gives exactly what the caller
            % would have got by dropping them beforehand - bitwise, on every
            % channel, under BOTH methods. Spline is the one that matters:
            % interp1's spline is a global not-a-knot fit rather than a local
            % stencil, so a trim done for one channel and not another, or done
            % at a different place, would move every coefficient.
            %
            % The second half asserts the other direction - that a series which
            % never reaches back is untouched - which is what makes the rule
            % free for every user who is not affected by it.
            %
            % AbsTol 0 IS NOT A VACUOUS DEMAND HERE. A cross-language mirror
            % measured what the defect would produce over this fixture: fifty
            % pre-1972 rows left in a spline fit move dut1 by 2.1e-4 s and xp
            % by 0.4 uas at every epoch, so the assertion has four orders of
            % headroom over the difference it is looking for. Under "linear"
            % the same rows are worth exactly zero away from the boundary,
            % which is why the spline leg is the one that carries this test.
            %
            % preUtcRowsIgnored is asserted by its own tests; here every
            % untrimmed call raises it as a by-product, so it is silenced as
            % well as consumed. Silencing does not hide it from lastwarn, so
            % the warning-free check below still sees a regression.
            warningState = warning('off', ...
                'referenceSystem:interpolateEop:preUtcRowsIgnored');
            restoreWarning = onCleanup(@() warning(warningState));
            consumeWarning = onCleanup(@() lastwarn('', ''));
            eop = referenceSystem.readEop(testCase.fixture('eop20c04PreUtc.txt'));
            firstUtcDay = TestEop.firstUtcDay();
            preTrimmed = TestEop.selectRows(eop, eop.mjd >= firstUtcDay);

            mjd = (firstUtcDay + 3 : 7 : eop.mjd(end) - 3)';
            utc = referenceSystem.daySecondToEpoch( ...
                [mjd, 3600*ones(numel(mjd), 1)], "UTC");

            for method = ["lagrange", "linear", "spline"]
                whole = referenceSystem.interpolateEop(eop, utc, 'InterpolationMethod', method);
                cut = referenceSystem.interpolateEop(preTrimmed, utc, ...
                    'InterpolationMethod', method);
                for name = ["xp", "yp", "dut1", "lod", "dX", "dY"]
                    testCase.verifyEqual(whole.(name), cut.(name), 'AbsTol', 0, ...
                        "The trim moved " + name + " under " + method + ".");
                end
            end

            % The untouched series announces nothing and counts nothing. The
            % reset happens immediately before the clean call, because the
            % loop above has just raised the warning on purpose.
            lastwarn('', '');
            untouched = referenceSystem.interpolateEop(preTrimmed, utc);
            [~, identifier] = lastwarn();
            testCase.verifyEqual(untouched.meta.nPreUtcRowsIgnored, 0);
            testCase.verifyEmpty(char(identifier), ...
                'A series that begins in the modern era must warn about nothing.');
        end

        function interpolateEop_precision_sigmaIsPropagatedThroughTheWeights(testCase)
            % 7.2.3: the row sigmas were interpolated like values, which is the limit
            % of fully correlated errors. They are now propagated, sqrt(sum(w_i^2 s_i^2)).
            % ORACLE 1: the weights are the function's own value path, read as impulse
            % responses (xp = e_i, rows within 15 days; the spline's weight 15 rows out is
            % (2 - sqrt(3))^15 = 3.8e-9). Linear and Lagrange to 1e-12 relative; the spline
            % to 1e-5, which bounds its 22-row window (Python replica: 8.4e-7 of a weight).
            % ORACLE 2: equal row sigmas at mid-interval give sqrt(sum(w_i^2)) times the row
            % sigma, 1/sqrt(2) linear and sqrt(164)/16 Lagrange, and the row sigma at a row.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch([57700 0.37*86400], "UTC");
            near = find(abs(eop.mjd - 57700.37) <= 15);
            tolerance = struct('linear', 1e-12, 'lagrange', 1e-12, 'spline', 1e-5);
            for method = ["linear", "lagrange", "spline"]
                weight = zeros(size(near));
                for k = 1:numel(near)
                    impulse = eop;
                    impulse.xp = zeros(size(eop.xp));
                    impulse.xp(near(k)) = 1;
                    out = referenceSystem.interpolateEop(impulse, utc, ...
                        'InterpolationMethod', method);
                    weight(k) = out.xp;
                end
                expected = sqrt(sum(weight.^2 .* eop.sigma.xp(near).^2));
                got = referenceSystem.interpolateEop(eop, utc, 'Sigma', true, ...
                    'InterpolationMethod', method);
                testCase.verifyEqual(got.sigma.xp, expected, ...
                    'RelTol', tolerance.(method), method);
            end

            equal = eop;
            equal.sigma.xp(:) = 1e-9;
            middle = referenceSystem.daySecondToEpoch([57700 43200], "UTC");
            atRow = referenceSystem.daySecondToEpoch([57700 0], "UTC");
            linear = referenceSystem.interpolateEop(equal, middle, 'Sigma', true, ...
                'InterpolationMethod', "linear");
            lagrange = referenceSystem.interpolateEop(equal, middle, 'Sigma', true);
            row = referenceSystem.interpolateEop(equal, atRow, 'Sigma', true);
            testCase.verifyEqual(linear.sigma.xp, 1e-9/sqrt(2), 'RelTol', 1e-14);
            testCase.verifyEqual(lagrange.sigma.xp, 1e-9*sqrt(164)/16, 'RelTol', 1e-14);
            testCase.verifyEqual(row.sigma.xp, 1e-9, 'RelTol', 1e-14);

            beyond = referenceSystem.daySecondToEpoch([57900 0], "UTC");
            marked = referenceSystem.interpolateEop(eop, beyond, 'Sigma', true, ...
                'ExtrapolationPolicy', "nan");
            testCase.verifyTrue(isnan(marked.sigma.xp), ...
                'An epoch marked NaN has no formal error either.');
        end

        function interpolateEop_precision_reproducesTableAtNodes(testCase, fixtureName)
            % At a tabulated epoch, interpolation must return the tabulated
            % value exactly. The tolerance bounds the interpolation arithmetic,
            % not the EOP: linear interpolation at a node is an exact identity
            % up to the rounding of the abscissa.
            eop = referenceSystem.readEop(testCase.fixture(fixtureName));
            node = (20:20:100)';
            mjd = eop.mjd(node);
            utc = referenceSystem.daySecondToEpoch( ...
                [floor(mjd), (mjd - floor(mjd))*86400], "UTC");

            interpolated = referenceSystem.interpolateEop(eop, utc);

            for name = ["xp", "yp", "lod", "dX", "dY"]
                testCase.verifyEqual(interpolated.(name), eop.(name)(node), ...
                    'AbsTol', 1e-18, ...
                    "Interpolation at a node changed " + name + ".");
            end
            testCase.verifyEqual(interpolated.dut1, eop.dut1(node), 'AbsTol', 1e-12);
        end

        function interpolateEop_precision_restoredZonalTidesAreReproducedExactly(testCase)
            % The restore claim, asserted where it can be exact: a series whose UT1
            % and length of day ARE the RG_ZONT2 zonal tide, and nothing else,
            % must come back as the tide at every epoch between the rows,
            % because "restore" removes the whole signal before any stencil
            % sees it. The tolerance is 5e-14 s on dut1, a few ulp of the
            % 36 s of TAI - UTC the arithmetic passes through; on lod the
            % regularised residual is identically zero, so 1e-20 s bounds the
            % single restoring addition.
            %
            % THE OTHER HALF MAKES IT A TEST. With ZonalTides "interpolate" the
            % same rows miss the tide by the curvature of a fortnightly signal
            % over a day, measured at 1.95 us for 4-point Lagrange over 2020;
            % more than 0.5 us is required, so a restore that silently did
            % nothing would fail here.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            rows = eop.mjd >= 57660 & eop.mjd <= 57745;
            eop = TestEop.selectRows(eop, rows);
            rowUtc = referenceSystem.daySecondToEpoch( ...
                [floor(eop.mjd), (eop.mjd - floor(eop.mjd))*86400], "UTC");
            rowTide = referenceSystem.zonalTideEopCorrection( ...
                referenceSystem.convertTimeScale(rowUtc, "TT"));
            eop.dut1 = rowTide.dUt1;
            eop.lod = rowTide.dlod;

            hour = (0:3600:86400*60-3600)';
            query = referenceSystem.daySecondToEpoch( ...
                [57670 + floor(hour/86400), mod(hour, 86400)], "UTC");
            truth = referenceSystem.zonalTideEopCorrection( ...
                referenceSystem.convertTimeScale(query, "TT"));

            restored = referenceSystem.interpolateEop(eop, query);
            interpolated = referenceSystem.interpolateEop(eop, query, ...
                'ZonalTides', "interpolate");

            missed = max(abs(interpolated.dut1 - truth.dUt1));
            testCase.log(1, sprintf(['zonal tide: restore misses by %.3g s ', ...
                '(dut1) and %.3g s (lod); interpolating it misses by %.3g s'], ...
                max(abs(restored.dut1 - truth.dUt1)), ...
                max(abs(restored.lod - truth.dlod)), missed));
            testCase.verifyEqual(restored.dut1, truth.dUt1, 'AbsTol', 5e-14);
            testCase.verifyEqual(restored.lod, truth.dlod, 'AbsTol', 1e-20);
            testCase.verifyGreaterThan(missed, 5e-7, ...
                'Interpolating the tide itself should miss it; the check is blind.');
        end

        function readEop_precision_dPsiDEpsilonConversionRoundTrips(testCase)
            % The equinox-based product
            % and the CIO-based product describe the same pole, so converting
            % the first must reproduce the second.
            %
            % WHAT THIS TEST MEASURES, and what it deliberately does not. The
            % two IERS products are sampled twelve hours apart, so any
            % comparison has to interpolate a daily series across half a day,
            % and that interpolation error is far larger than the conversion
            % error being tested. Written as a straight residual bound this
            % test failed at 64 uas -- and the conversion was correct all
            % along. Measured decomposition:
            %
            %   mean residual                        0.3 uas   (no bias)
            %   neglected second-order term          1.2 uas
            %   residual scatter, linear interp     10.4 uas rms, 64 uas peak
            %   residual scatter, spline interp      5.4 uas rms, 31 uas peak
            %
            % So the scatter is interpolation and the conversion is sound. The
            % assertion is therefore on the regression of converted against
            % published, where a conversion error appears as a slope or an
            % offset and interpolation noise does not. The failure modes this
            % separates are large and unmistakable:
            %
            %   correct                    slope  1.000
            %   sin(eps0) omitted          slope  2.514
            %   cos(eps0) used instead     slope  2.307
            %   sign error                 slope -1.000
            %
            % The scatter is still bounded, generously, so that a gross
            % regression cannot hide behind a fitted slope.
            as2r = referenceSystem.iersConstants().arcsecondsToRadians;
            fromPsi = referenceSystem.readEop( ...
                testCase.fixture('eop20c04DPsiDEpsilon.txt'));
            direct = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));

            testCase.verifyEqual(fromPsi.meta.poleOffsetType, ...
                "converted from dPsiDEpsilon");
            testCase.verifyEqual(direct.meta.poleOffsetType, "observed dXdY");

            inside = fromPsi.mjd > direct.mjd(1) & fromPsi.mjd < direct.mjd(end);
            mjd = fromPsi.mjd(inside);
            utc = referenceSystem.daySecondToEpoch( ...
                [floor(mjd), (mjd - floor(mjd))*86400], "UTC");
            reference = referenceSystem.interpolateEop(direct, utc, ...
                'InterpolationMethod', "spline");

            for name = ["dX", "dY"]
                converted = fromPsi.(name)(inside);
                published = reference.(name);
                fit = [published, ones(size(published))] \ converted;

                testCase.verifyEqual(fit(1), 1, 'AbsTol', 0.02, ...
                    "The " + name + " conversion has the wrong scale; " + ...
                    "check the obliquity and which trigonometric function " + ...
                    "is applied.");
                testCase.verifyLessThan(abs(fit(2)), 5e-6*as2r, ...
                    "The " + name + " conversion carries a constant offset.");
                testCase.verifyLessThan(max(abs(converted - published)), ...
                    100e-6*as2r, ...
                    "The " + name + " residual exceeds what half a day of " + ...
                    "interpolation can explain.");
            end
        end

        function subdailyEopCorrection_precision_isPeriodicNotSecular(testCase)
            % These are tidal terms with periods of a day or less, so over a
            % long arc their mean must be near zero and their amplitude
            % bounded. A secular drift would mean an argument is being formed
            % from the wrong epoch. Bounds the model output, not the EOP.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            as2r = referenceSystem.iersConstants().arcsecondsToRadians;
            day = 57700 + floor((0:2879)'/24);
            second = mod((0:2879)', 24) * 3600;
            utc = referenceSystem.daySecondToEpoch([day second], "UTC");

            correction = referenceSystem.subdailyEopCorrection(utc);

            testCase.verifyLessThan(abs(mean(correction.dxp)), 0.05e-3*as2r);
            testCase.verifyLessThan(abs(mean(correction.dUt1)), 5e-6);
            testCase.verifyLessThan(max(abs(correction.dxp)), 1e-3*as2r, ...
                'Sub-daily polar motion exceeds 1 mas, which it cannot.');
            testCase.verifyLessThan(max(abs(correction.dUt1)), 1e-4, ...
                'Sub-daily UT1 exceeds 100 us, which it cannot.');
        end

    end

    methods (Test, TestTags = {'vectorization'})

        function interpolateEop_vectorization_arcEqualsLoop(testCase)
            % AbsTol 0 is sound because interpolation is elementwise in the query epoch: each
            % result is one multiply and one add on its own bracketing pair, with no reduction
            % across queries.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            mjd = 57700 + (0:9)'/10;
            utc = referenceSystem.daySecondToEpoch( ...
                [floor(mjd), (mjd - floor(mjd))*86400], "UTC");

            wholeArc = referenceSystem.interpolateEop(eop, utc);

            for k = 1:numel(mjd)
                single = referenceSystem.interpolateEop(eop, ...
                    referenceSystem.daySecondToEpoch( ...
                    [floor(mjd(k)), (mjd(k) - floor(mjd(k)))*86400], "UTC"));
                for name = ["xp", "yp", "dut1", "lod", "dX", "dY"]
                    testCase.verifyEqual(wholeArc.(name)(k), single.(name), ...
                        'AbsTol', 0, ...
                        "Arc and single-epoch results differ in " + name + ".");
                end
            end
        end

        function subdailyEopCorrection_vectorization_arcEqualsLoop(testCase)
            % AbsTol 0 is sound because the tidal series is summed per epoch in C, in the same
            % order whatever the arc length, with no reduction across epochs.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            second = (0:3600:82800)';
            utc = referenceSystem.daySecondToEpoch( ...
                [57700*ones(numel(second),1) second], "UTC");

            wholeArc = referenceSystem.subdailyEopCorrection(utc);

            for k = 1:numel(second)
                single = referenceSystem.subdailyEopCorrection( ...
                    referenceSystem.daySecondToEpoch([57700 second(k)], "UTC"));
                testCase.verifyEqual(wholeArc.dxp(k), single.dxp, 'AbsTol', 0);
                testCase.verifyEqual(wholeArc.dUt1(k), single.dUt1, 'AbsTol', 0);
            end
        end

    end

    methods (Test, TestTags = {'diagnostics'})

        function interpolateEop_diagnostics_theUtcBoundaryFollowsAnOverride(testCase)
            % THE CLAIM THE HELP MAKES, TESTED ACROSS THE SEAM. interpolateEop
            % trims to leapSecondTable("validFromDay") rather than to 41317, so
            % installing an override with a later first row must move the trim
            % - and the way to prove the boundary is really being read, rather
            % than being read once and hardcoded, is that the SAME call which
            % succeeds before the load is refused after it.
            %
            % Without this test the two layers could agree by coincidence: the
            % SOFA table and the fixture both begin in the era the literal 41317
            % names, so a hardcoded boundary would pass every other test here.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            consumeWarning = onCleanup(@() lastwarn('', ''));
            restore = onCleanup(@() referenceSystem.leapSecondTable("reset"));

            eop = referenceSystem.readEop(testCase.fixture('eop20c04PreUtc.txt'));
            utc = referenceSystem.daySecondToEpoch([41320, 0], "UTC");

            % Before the override the epoch is inside the usable span.
            sampled = testCase.verifyWarning( ...
                @() referenceSystem.interpolateEop(eop, utc), ...
                'referenceSystem:interpolateEop:preUtcRowsIgnored');
            testCase.verifyTrue(isfinite(sampled.dut1));

            overrideFile = fullfile(tempdir, "referenceSystem_eopLeapOverride.txt");
            removeFile = onCleanup(@() TestEop.deleteIfPresent(overrideFile));
            % A fictitious table whose coverage begins at MJD 41500, well after
            % the fixture ends, so every row of the series falls before it.
            writematrix([41500 10; 58000 99], overrideFile, ...
                'FileType', 'text', 'Delimiter', ' ');
            referenceSystem.leapSecondTable("load", overrideFile);

            testCase.assertEqual( ...
                referenceSystem.leapSecondTable("validFromDay"), 41500, ...
                'The override did not move the published coverage start.');
            testCase.verifyError( ...
                @() referenceSystem.interpolateEop(eop, utc), ...
                'referenceSystem:interpolateEop:beforeUtcEpoch', ...
                'interpolateEop did not follow the override to the new boundary.');
        end

        function interpolateEop_diagnostics_predictedValuesWarnOnce(testCase)
            % 7.2.0. An epoch past the last observed row warns
            % predictedEop once per call and is counted in meta.nPredicted;
            % one on the observed side does neither. A hand-built struct
            % without lastObservedMjd is taken as observed throughout.
            scratch = TestEop.finalsWithPredictions(10, 20);
            cleanup = onCleanup(@() TestEop.deleteIfPresent(scratch));
            eop = referenceSystem.readEop(scratch);

            observed = referenceSystem.daySecondToEpoch([57820 0; 57830 0], "UTC");
            result = testCase.verifyWarningFree( ...
                @() referenceSystem.interpolateEop(eop, observed));
            testCase.verifyEqual(result.meta.nPredicted, 0);

            % Two epochs past the nutation boundary only, three past all.
            mixed = referenceSystem.daySecondToEpoch( ...
                [57830 0; 57836 0; 57840 0; 57846 0; 57848 0; 57850 0], "UTC");
            result = testCase.verifyWarning( ...
                @() referenceSystem.interpolateEop(eop, mixed), ...
                'referenceSystem:interpolateEop:predictedEop');
            testCase.verifyEqual(result.meta.nPredicted, 5);

            eop.meta = rmfield(eop.meta, 'lastObservedMjd');
            result = testCase.verifyWarningFree( ...
                @() referenceSystem.interpolateEop(eop, mixed));
            testCase.verifyEqual(result.meta.nPredicted, 0);
        end

        function interpolateEop_diagnostics_acceptsAdditiveCorrection(testCase)
            % Acceptance direction. An additive
            % correction is applied without ceremony and moves the values.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch( ...
                [57700*ones(4,1) (0:6*3600:18*3600)'], "UTC");
            subdaily = referenceSystem.subdailyEopCorrection(utc);

            plain = referenceSystem.interpolateEop(eop, utc);
            corrected = referenceSystem.interpolateEop(eop, utc, ...
                'Correction', subdaily);

            testCase.verifyEqual(corrected.xp, plain.xp + subdaily.dxp, ...
                'AbsTol', 0, ...
                'The additive correction was not added, or was scaled.');
            testCase.verifyEqual(corrected.dut1, plain.dut1 + subdaily.dUt1, ...
                'AbsTol', 0);
            testCase.verifyEqual(corrected.meta.corrections, ...
                "subdailyEopCorrection");
            testCase.verifyFalse(corrected.meta.regularized);
        end

        function interpolateEop_diagnostics_refusesRegularizationByDefault(testCase)
            % Rejection direction, and the reason the correction-sense
            % contract exists. Getting this backwards costs up to 168 ms of
            % UT1 and has no symptom.
            testCase.assumeTrue(referenceSystem.mexInfo().built, ...
                'The MEX gateway is not built.');
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch([57700 0], "UTC");
            tt = referenceSystem.convertTimeScale(utc, "TT");
            zonal = referenceSystem.zonalTideEopCorrection(tt);

            testCase.verifyError(@() referenceSystem.interpolateEop(eop, utc, ...
                'Correction', zonal), ...
                'referenceSystem:interpolateEop:wrongCorrectionSense');

            % With the flag it is accepted, and SUBTRACTED. The sign is the
            % whole hazard, so it is asserted rather than described.
            plain = referenceSystem.interpolateEop(eop, utc);
            regularized = referenceSystem.interpolateEop(eop, utc, ...
                'Correction', zonal, 'Regularize', true);

            testCase.verifyEqual(regularized.dut1, plain.dut1 - zonal.dUt1, ...
                'AbsTol', 0, ...
                'The regularization correction must be subtracted, not added.');
            testCase.verifyTrue(regularized.meta.regularized);
        end

        function interpolateEop_diagnostics_refusesUntaggedCorrection(testCase)
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch([57700 0], "UTC");
            untagged = struct('dUt1', 1e-6, 'source', "handmade");

            testCase.verifyError(@() referenceSystem.interpolateEop(eop, utc, ...
                'Correction', untagged), ...
                'referenceSystem:interpolateEop:wrongCorrectionSense');
        end

        function readEop_diagnostics_metaSurvivesInterpolation(testCase)
            % If meta is dropped anywhere in this
            % pipeline, the rotation cannot work, so the survival of every field is
            % asserted rather than spot-checked.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            utc = referenceSystem.daySecondToEpoch([57700 0], "UTC");

            interpolated = referenceSystem.interpolateEop(eop, utc);

            for name = string(fieldnames(eop.meta))'
                testCase.verifyTrue(isfield(interpolated.meta, name), ...
                    "meta." + name + " was lost by interpolateEop.");
                testCase.verifyEqual(interpolated.meta.(name), eop.meta.(name), ...
                    "meta." + name + " was altered by interpolateEop.");
            end
            testCase.verifyEqual(interpolated.meta.interpolationMethod, "lagrange");
            testCase.verifyEqual(interpolated.meta.zonalTides, "restore");
        end

        function readEop_diagnostics_wrongFormatIsRefused(testCase)
            % Forcing a real file to be read as the wrong series must be
            % refused by layout, before any value is interpreted. finals2000A
            % carries an I/P flag character where the C04 layout expects a
            % number, so the field count check fires first and names the
            % mismatch.
            %
            % The identifier is asserted rather than accepting any MException.
            % Written as ?MException this test PASSED in an early run while
            % readEop was broken in a completely unrelated way: it threw, the
            % assertion was satisfied, and the green result meant nothing. A
            % test that cannot tell why it passed is not a test.
            testCase.verifyError(@() referenceSystem.readEop( ...
                testCase.fixture('finals2000A.txt'), 'Format', "EOP 20 C04"), ...
                'referenceSystem:readEop:unknownFormat');
        end

        function readEop_diagnostics_implausibleValuesAreRefused(testCase)
            % The range gate proper, which is the last thing standing between a
            % column map that happens to fit and a plausible wrong answer. It
            % is exercised directly, with a file of the right shape and absurd
            % content, because relying on a real mis-read to reach it only
            % tests whichever check fires first.
            scratch = fullfile(tempdir, "referenceSystem_absurdEop.txt");
            cleanup = onCleanup(@() TestEop.deleteIfPresent(scratch));

            % A well-formed EOP 20 C04 row whose polar motion is 5 arcseconds:
            % correct layout, correct field count, physically impossible value.
            header = ["# EOP (IERS) 20 C04 TIME SERIES consistent with ITRF 2020"
                      "# Reference Precession-Nutation Model: IAU 2000"];
            row = "2016   9  23   0  57654.00    5.000000    0.348944  " + ...
                  "-0.2691148    0.000052   -0.000042   -0.000296    0.000920  " + ...
                  " 0.0011021    0.000030    0.000030   0.0000059    0.000064  " + ...
                  " 0.000064    0.000043    0.000043   0.0000101";
            writelines([header; row], scratch);

            testCase.verifyError(@() referenceSystem.readEop(scratch), ...
                'referenceSystem:readEop:implausibleValue');
        end

    end

    methods (Access = private)

        function path = fixture(testCase, name)
            %FIXTURE Absolute path of a named fixture file.
            path = string(fullfile(testCase.toolboxRoot(), 'test', 'fixtures', name));
        end

        function root = toolboxRoot(~)
            %TOOLBOXROOT Absolute path of the distribution folder.
            root = fileparts(fileparts(mfilename('fullpath')));
        end

        function folder = packageFolder(testCase)
            %PACKAGEFOLDER Absolute path of the +referenceSystem folder.
            folder = fullfile(testCase.toolboxRoot(), '+referenceSystem');
        end

    end

    methods (Static, Access = private)

        function day = firstUtcDay()
            %FIRSTUTCDAY First day the leap-second table covers, as an MJD.
            %   Read from the authority rather than written as 41317, so that a
            %   session override installed with leapSecondTable("load", file)
            %   moves the tests and the function it tests together. This asks
            %   for the bound by name, which is the same call the function
            %   under test makes - so the test would not catch that call being
            %   swapped for a different one, and the contract test on the
            %   command itself is what covers that.
            day = referenceSystem.leapSecondTable("validFromDay");
        end

        function eop = selectRows(eop, keep)
            %SELECTROWS Cut an eop series to a logical row mask, meta intact.
            %   Every channel and every sigma is cut with the SAME mask, which
            %   is the property the function under test must also have.
            for name = ["mjd", "xp", "yp", "dut1", "lod", "dX", "dY"]
                eop.(name) = eop.(name)(keep);
            end
            if isfield(eop, 'sigma')
                for name = string(fieldnames(eop.sigma))'
                    eop.sigma.(name) = eop.sigma.(name)(keep);
                end
            end
        end

        function scratch = finalsWithPredictions(nPole, nNutation)
            %FINALSWITHPREDICTIONS The finals fixture with its last rows P.
            %   The last nPole rows are flagged P in the pole and UT1 channels,
            %   the last nNutation rows in the nutation channel.
            root = fileparts(fileparts(mfilename('fullpath')));
            lineText = readlines(fullfile(root, 'test', 'fixtures', ...
                'finals2000A.txt'));
            lineText = lineText(strlength(lineText) >= 134);
            last = numel(lineText);
            for k = last - nPole + 1:last
                lineText(k) = replaceBetween(lineText(k), 17, 17, "P");
                lineText(k) = replaceBetween(lineText(k), 58, 58, "P");
            end
            for k = last - nNutation + 1:last
                lineText(k) = replaceBetween(lineText(k), 96, 96, "P");
            end
            scratch = string(tempname) + "_finals2000A.txt";
            writelines(lineText, scratch);
        end

        function deleteIfPresent(file)
            %DELETEIFPRESENT Remove a scratch file, tolerating its absence.
            if isfile(file)
                delete(file);
            end
        end

    end


    methods (Test, TestTags = {'contract'})

        function subdailyEopCorrection_contract_refusesANonUtcEpoch(testCase)
            % The sub-daily models are driven with UTC and the
            % zonal model with TT, each refusing the other, because each
            % routine's own header says so. Supplying TT here would be wrong by
            % TT - UTC, about 69 s, which at a 12-hour tidal period is 0.6
            % degrees of tidal phase.
            tt = referenceSystem.daySecondToEpoch([57660 43200], "TT");

            testCase.verifyError(@() referenceSystem.subdailyEopCorrection(tt), ...
                'referenceSystem:subdailyEopCorrection:wrongScale');
        end

        function downloadData_contract_eopSeriesAreFetchedOnceAndRefreshedWhenOld(testCase)
            % The EOP series go to <pool>/EOP through the injected
            % Downloader, under the catalogue's names; a second call keeps a
            % copy younger than MaxAge (the Downloader would raise), and
            % MaxAge = 0 fetches again, because the IERS rewrites the series
            % daily and no digest can be recorded for them.
            pool = string(tempname);
            cleanupPool = onCleanup(@() rmdir(pool, 's'));
            mkdir(pool);
            write = @(url, target, ~) writelines(string(url), target);
            refuse = @(url, ~, ~) error('TestEop:unexpectedDownload', ...
                'A download of %s was attempted.', url);

            first = referenceSystem.downloadData("EOP", DataPool = pool, ...
                Downloader = write, Verbose = false);
            testCase.verifyEqual(first.Series, ["EOP 20 C04"; "finals2000A"]);
            testCase.verifyEqual(first.State, ["fetched"; "fetched"]);
            testCase.verifyEqual(first.Path, ...
                string(fullfile(pool, "EOP", ["eopc04.1962-now"; "finals2000A.all"])));
            testCase.verifyEqual(strtrim(string(fileread(first.Path(2)))), first.Url(2));
            testCase.verifyEqual(strlength(first.Sha256OnDisk), [64; 64]);

            again = referenceSystem.downloadData("EOP", DataPool = pool, ...
                Downloader = refuse, Verbose = false);
            testCase.verifyEqual(again.State, ["present"; "present"]);

            stale = referenceSystem.downloadData("EOP", DataPool = pool, ...
                Series = "finals2000A", MaxAge = days(0), Downloader = write, ...
                Verbose = false);
            testCase.verifyEqual(stale.State, "fetched");

            testCase.verifyError(@() referenceSystem.downloadData("EOP", ...
                DataPool = pool, Downloader = 42), ...
                'referenceSystem:downloadData:badDownloader');
        end

        function dataCatalogue_contract_offersExactlyTheSeriesReadEopCanRead(testCase)
            % A SEAM, NOT A FORMALITY. downloadData fetches the series the
            % catalogue names and readEop must be able to read each; if the
            % two sets ever diverge, the toolbox downloads a file it cannot
            % open and the user finds out after the transfer. readEop's set is
            % read from its source, the catalogue's from the catalogue, so
            % this test cannot be satisfied by editing the test.
            catalogue = referenceSystem.dataCatalogue();
            offered = catalogue.Series(catalogue.Product == "EOP");
            readSource = fileread(fullfile(testCase.packageFolder(), 'readEop.m'));
            readable = TestEop.quotedSeriesNames(readSource);

            testCase.assertNotEmpty(offered, 'The catalogue holds no EOP series.');
            unreadable = setdiff(offered, readable);

            % THE DIAGNOSTIC IS BUILT FROM A GUARDED LIST. join of an empty
            % string array returns <missing>, and verifyEmpty evaluates its
            % message eagerly - so the passing case ERRORED on its own
            % diagnostic in an early run.
            if isempty(unreadable)
                offence = "none";
            else
                offence = join(unreadable, ", ");
            end
            testCase.verifyEmpty(unreadable, ...
                "The catalogue offers a series readEop cannot read: " + offence);
        end

    end

    methods (Test, TestTags = {'reference'})

        function interpolateEop_reference_matchesAnIndependentLagrangeInterpolation(testCase)
            % The expected values were computed in Python with exact rational
            % arithmetic from the fixture rows for MJD 57659 to 57662, the
            % 4-point Lagrange weights at MJD 57660.25 being -7/128, 105/128,
            % 35/128 and -5/128, with the arcsecond-to-radian factor applied
            % afterwards. Nothing from this toolbox took part. The epoch lies a
            % quarter of the way into the interval, where Lagrange and linear
            % interpolation differ (xp by 1.2e-10 rad).
            %
            % Tolerances as in the linear reference above: a few ulp of the
            % quantity, and of the 37 s intermediate for UT1.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            epoch = referenceSystem.daySecondToEpoch([57660 21600], "UTC");

            atEpoch = referenceSystem.interpolateEop(eop, epoch, ...
                'ZonalTides', "interpolate");

            testCase.verifyEqual(atEpoch.meta.interpolationMethod, "lagrange", ...
                'Four-point Lagrange is the default method.');
            testCase.verifyEqual(atEpoch.xp, 1.1344456060268596e-06, ...
                'AbsTol', 1e-20, 'The interpolated xp differs from the independent one.');
            testCase.verifyEqual(atEpoch.yp, 1.6193759454284125e-06, ...
                'AbsTol', 1e-20, 'The interpolated yp differs from the independent one.');
            testCase.verifyEqual(atEpoch.dut1, -0.2765482375, ...
                'AbsTol', 1e-14, 'The interpolated UT1-UTC differs from the independent one.');
            testCase.verifyEqual(atEpoch.dX, 8.489542069054015e-10, ...
                'AbsTol', 1e-24, 'The interpolated dX differs from the independent one.');
            testCase.verifyEqual(atEpoch.lod, 0.00138080625, ...
                'AbsTol', 1e-18, 'The interpolated LOD differs from the independent one.');
        end

        function interpolateEop_reference_matchesAnIndependentLinearInterpolation(testCase)
            % The expected values were computed in Python directly from the
            % fixture rows for MJD 57660 and 57661, as a + 0.25 (b - a), with the
            % published arcsecond-to-radian factor applied afterwards. Nothing
            % from this toolbox took part.
            %
            % The epoch is a QUARTER of the way between two nodes, not a half:
            % at a half, a linear interpolation and any symmetric alternative
            % agree, so the test would not distinguish them.
            eop = referenceSystem.readEop(testCase.fixture('eop20c04.txt'));
            epoch = referenceSystem.daySecondToEpoch([57660 21600], "UTC");

            atEpoch = referenceSystem.interpolateEop(eop, epoch, ...
                'InterpolationMethod', "linear", 'ZonalTides', "interpolate");

            % 1e-20 rad on polar motion and 1e-16 s on UT1 are a few ulp of the
            % interpolated quantities themselves - 1.1e-06 rad and 0.28 s - so
            % they bound the arithmetic of one multiply and one add. THEY ARE
            % NOT EOP-LEVEL BOUNDS: the formal error of the series is 3e-4
            % arcseconds, eleven orders larger, and asserting at that level
            % would pass any interpolation whatsoever.
            testCase.verifyEqual(atEpoch.xp, 1.13432705393140089e-06, ...
                'AbsTol', 1e-20, 'The interpolated xp differs from the independent one.');
            testCase.verifyEqual(atEpoch.yp, 1.61958918769596311e-06, ...
                'AbsTol', 1e-20, 'The interpolated yp differs from the independent one.');
            % 1e-14 s, NOT the 1e-16 the value's own magnitude would suggest.
            % interpolateEop is leap-second safe: it converts UT1-UTC to
            % UT1-TAI, interpolates that, and converts back, so the arithmetic
            % passes through a quantity of order 37 s whose eps is 7.1e-15.
            % The bound is a few ulp OF THE INTERMEDIATE, which is what
            % dominates - the first attempt bounded the ulp of the answer and
            % was measuring a quantity the computation never held.
            testCase.verifyEqual(atEpoch.dut1, -2.76550424999999989e-01, ...
                'AbsTol', 1e-14, 'The interpolated UT1-UTC differs from the independent one.');
            testCase.verifyEqual(atEpoch.dX, 8.44787839333366386e-10, ...
                'AbsTol', 1e-24, 'The interpolated dX differs from the independent one.');
            testCase.verifyEqual(atEpoch.lod, 1.37752500000000010e-03, ...
                'AbsTol', 1e-18, 'The interpolated LOD differs from the independent one.');
        end

    end

    methods (Test, TestTags = {'precision'})

        function zonalTideEopCorrection_precision_lodIsTheRateOfTheUt1Term(testCase)
            % AN INTERNAL RELATION OF THE MODEL, NOT A ROUND TRIP. RG_ZONT2
            % returns the zonal tide effect on UT1 and on the excess length of
            % day, and the second is minus the time derivative of the first:
            % a day that is dLOD longer is a day in which UT1 falls behind by
            % that much. The two come from separately summed series, so the
            % relation is a real check on both.
            %
            % THE STEP IS A TENTH OF A DAY, NOT A DAY, and the difference is
            % rescaled to per-day afterwards. At h = 1 day, which is the unit
            % dLOD is expressed in and therefore the obvious choice, the
            % truncation is about one per cent: the series carries terms with
            % periods down to about five days, and (h^2/6) f''' for an
            % amplitude of 1e-4 s at that period is 3e-5 s/day. Measured
            % against the compiled Fortran port: the ratio -rate/dlod is 0.99
            % at h = 1 day and 1.0000 +- 4e-4 at h = 0.1 day, so the relation
            % is exact and the first attempt was measuring its own step.
            day = (55000:20:56000)';
            centre = referenceSystem.daySecondToEpoch([day, ...
                zeros(size(day)) + 43200], "TT");
            before = referenceSystem.daySecondToEpoch([day, ...
                zeros(size(day)) + 43200 - 4320], "TT");
            after = referenceSystem.daySecondToEpoch([day, ...
                zeros(size(day)) + 43200 + 4320], "TT");

            atCentre = referenceSystem.zonalTideEopCorrection(centre);
            rate = (referenceSystem.zonalTideEopCorrection(after).dUt1 - ...
                referenceSystem.zonalTideEopCorrection(before).dUt1) / 0.1;

            % 1e-7 s/day bounds the SECOND-ORDER TRUNCATION at h = 0.1 day,
            % measured at 2.4e-08 s/day against the compiled Fortran over this
            % span. It is a truncation bound, proportional to h^2, and must be
            % re-derived rather than relaxed if the step or the model changes.
            testCase.verifyLessThan(max(abs(-rate - atCentre.dlod)), 1e-7, ...
                'The zonal LOD term is not the rate of the zonal UT1 term.');
        end

    end

    methods (Static, Access = private)

        function removeLockedFolder(folder, locked)
            %REMOVELOCKEDFOLDER Give read permission back, then delete the folder.
            if ~ispc
                [~, ~] = system("chmod u+r '" + locked + "'");
            end
            [~] = rmdir(folder, 's');
        end

        function name = quotedSeriesNames(sourceText)
            %QUOTEDSERIESNAMES The IERS product names a source file mentions.
            %   Matched on the published product names themselves rather than on
            %   the shape of an arguments block, so the check survives a
            %   refactoring of either file.
            candidate = ["EOP 14 C04", "EOP 20 C04", ...
                "EOP 20 C04 dPsiDEpsilon", "finals2000A"];
            name = candidate(arrayfun(@(c) contains(string(sourceText), c), ...
                candidate));
            name = name(:);
        end

    end

end
