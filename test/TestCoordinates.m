classdef TestCoordinates < matlab.unittest.TestCase
%TESTCOORDINATES Layer L4 test suite — coordinate representations.
%
%   Populated by P12 (geodetic, Cartesian, local level, spherical) and P13
%   (UTM and heights).
%
%   The literals were produced by an independent Python implementation and,
%   where an authority exists, by PROJ 9.5.1 through pyproj 3.7.2. The PROJ
%   figures are carried as separate constants with their own looser tolerances,
%   so that a test failure says which of the two it disagrees with: an exact
%   match against the Python literal with a 0.05 mm gap to PROJ is the
%   documented Krueger truncation, while a gap to both is a defect.
%
%   The class lives outside +referenceSystem and calls referenceSystem.*
%   explicitly; it must never import the package (handover section C.5 rule 4).
%
% -------------------------------------------------------------------------
% referenceSystem v8.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 12:20 (CEST, UTC+02:00)
% Populated: 2026-07-26 08:40 (CEST, UTC+02:00) by prompts P12 and P13
% -------------------------------------------------------------------------

    properties (Constant)
        % Reference station, GRS80. Degrees and metres.
        StationGeodetic = [49.144969, 12.877940, 665.0]
        StationCartesian = [4075532.4772346476, 931770.21864193969, ...
            4801623.4209741941]

        % A target 105 km away, and the same point in three representations.
        TargetGeodetic = [50.0, 13.5, 1200.0]
        TargetEnu = [44606.558644962417, 95294.772193809113, ...
            -333.11224214075196]
        TargetAzimuthElevation = [0.4377955650340723, ...
            -0.0031659123092131242, 105218.58032392524]

        % Spherical form of the station's Cartesian position, radians and metres.
        StationSpherical = [0.85441692986665685, 0.22476245387427854, ...
            6366611.9867783962]

        % UTM, GRS80. This implementation, then the reference for the same
        % point: the n^6 Krueger series on GRS80 (Karney 2011, eq. 35),
        % evaluated in numpy for 7.1.0. The two *Proj literals before it were
        % PROJ EPSG:32632 values, i.e. WGS84 (the n^6 series on WGS84
        % reproduces them to 1e-9 m) and 1.2e-4 m off GRS80 in northing;
        % SydneyUtmProj was PROJ on GRS80 and agrees with the series to 1e-9 m,
        % so it is kept. The station is at 12.877940 E, so its STANDARD zone is 33,
        % whose central meridian is 15 E: floor((12.87794 + 180)/6) + 1 = 33,
        % and the zone 32/33 boundary in Germany is at 12 E. The S4 run caught
        % this as a wrong expectation in this file - the code had it right -
        % and the zone 32 literals are kept below rather than deleted, because
        % forcing a survey into a neighbouring zone across a boundary is the
        % documented reason 'Zone' exists and now has a reference case.
        StationUtm = [345243.20330925041, 5445739.60351230484]
        StationUtmProj = [345243.20331079961, 5445739.60356100462]
        StationUtmZone32 = [782787.18745360733, 5450815.02634494845]
        StationUtmZone32Proj = [782787.18745073839, 5450815.02639479097]
        SydneyGeodetic = [-33.858611, 151.214167]
        SydneyUtm = [334799.23347988032, 6252086.1000222228]
        SydneyUtmProj = [334799.23347572226, 6252086.0999992164]
    end

    methods (Test, TestTags = {'contract'})

        function coordinateFunctions_contract_emptyBracketsMeanNoPoints(testCase)
            % R-018 (7.2.0): [] (0x0) is "no points", as 0x3 is. Until then
            % fourteen functions failed on it with a MATLAB-internal error
            % (badsubscript, innerdim, sizeDimensionsMustMatch) instead of
            % returning an empty result. Each must return 0 rows.
            helmert = struct('translation', [1 2 3], 'rotation', [0.1 0.2 0.3], ...
                'scale', 1);
            molodensky = struct('translation', [89.5 93.8 123.1], ...
                'deltaSemiMajorAxis', -251.0, 'deltaFlattening', -1.41927022558e-05);
            call = { ...
                @(x) referenceSystem.geodeticToCartesian(x), ...
                @(x) referenceSystem.cartesianToGeodetic(x), ...
                @(x) referenceSystem.cartesianToSpherical(x), ...
                @(x) referenceSystem.sphericalToCartesian(x), ...
                @(x) referenceSystem.cartesianToEnu(x, [0.8 0.2 100]), ...
                @(x) referenceSystem.enuToCartesian(x, [0.8 0.2 100]), ...
                @(x) referenceSystem.enuToNed(x), ...
                @(x) referenceSystem.nedToEnu(x), ...
                @(x) referenceSystem.enuToAzimuthElevation(x), ...
                @(x) referenceSystem.azimuthElevationToEnu(x), ...
                @(x) referenceSystem.utmToGeodetic(x, 33, 1), ...
                @(x) referenceSystem.applyHelmert7(x, helmert, ...
                    'HelmertConvention', "positionVector", 'ParameterUnits', "itrf"), ...
                @(x) referenceSystem.applyMolodensky(x, molodensky, ...
                    'SourceEllipsoid', "Hayford1924"), ...
                @(x) referenceSystem.convertItrf(x, "ITRF2014", "ITRF2020", 2020.0), ...
                @(x) referenceSystem.convertCoordinates(x, "ITRS", "GEODETIC")};
            for k = 1:numel(call)
                result = call{k}([]);
                testCase.verifyEqual(size(result, 1), 0, ...
                    sprintf('Call %d did not return zero rows for [].', k));
            end
        end

        function coordinateFunctions_contract_emptyBracketsInNx2OrNx3Inputs(testCase)
            % 8.0.0: the functions that take Nx2 or Nx3 points refused []
            % with wrongPointSize/wrongOriginSize while the Nx3 functions
            % above accepted it. [] now means "no points" everywhere.
            grid = TestCoordinates.regionalGrid();
            testCase.verifySize(referenceSystem.rotationItrsToEnu([]), [3 3 0]);
            testCase.verifySize(referenceSystem.rotationItrsToNed([]), [3 3 0]);
            [eastingNorthing, zone, hemisphere, band] = ...
                referenceSystem.geodeticToUtm([]);
            testCase.verifySize(eastingNorthing, [0 2]);
            testCase.verifyEmpty(zone);
            testCase.verifyEmpty(hemisphere);
            testCase.verifyEmpty(band);
            testCase.verifyEqual(size(referenceSystem.geoidUndulation([], grid), 1), 0);
            % A wrong width is still refused.
            testCase.verifyError(@() referenceSystem.rotationItrsToEnu(zeros(2, 4)), ...
                'referenceSystem:rotationItrsToEnu:wrongOriginSize');
            testCase.verifyError(@() referenceSystem.geodeticToUtm(zeros(2, 1)), ...
                'referenceSystem:geodeticToUtm:wrongPointSize');
        end

        function geodeticToCartesian_contract_latitudeMessageGivesDegrees(testCase)
            % The latitudeOutOfRange message states the offending value in
            % radians AND degrees, so a caller who passed degrees recognises it.
            try
                referenceSystem.geodeticToCartesian([95 0 0], 'AngleUnit', "deg");
                testCase.verifyFail('A latitude of 95 degrees was accepted.');
            catch caught
                testCase.verifyEqual(string(caught.identifier), ...
                    "referenceSystem:geodeticToCartesian:latitudeOutOfRange");
                testCase.verifySubstring(caught.message, '(95 deg)');
            end
        end

        function ellipsoid_contract_refusesAStructThatIsNoEllipsoid(testCase)
            % R-016 (7.2.0): a custom ellipsoid struct was checked for its
            % field names only, and e2 = 1.2 gave complex coordinates without
            % a word. Values are now checked too.
            testCase.verifyError(@() referenceSystem.geodeticToCartesian( ...
                [1.4 0 0], 'Ellipsoid', struct('a', 6378137, 'e2', 1.2)), ...
                'referenceSystem:geodeticToCartesian:invalidEllipsoid');
            testCase.verifyError(@() referenceSystem.geodeticToCartesian( ...
                [1.4 0 0], 'Ellipsoid', struct('a', -6378137, 'e2', 0.0066)), ...
                'referenceSystem:geodeticToCartesian:invalidEllipsoid');
            testCase.verifyError(@() referenceSystem.cartesianToGeodetic( ...
                [4e6 1e6 4.8e6], 'Ellipsoid', struct('a', 6378137, 'b', NaN, ...
                'e2', 0.0066, 'ep2', 0.0067)), ...
                'referenceSystem:cartesianToGeodetic:invalidEllipsoid');
            % A sphere is an ellipsoid: e2 = 0 is admitted.
            sphere = referenceSystem.geodeticToCartesian([0 0 0], 'Ellipsoid', ...
                struct('a', 6371000, 'e2', 0));
            testCase.verifyEqual(sphere, [6371000 0 0], 'AbsTol', 1e-9);
        end

        function enuToAzimuthElevation_contract_azimuthStaysBelowTwoPi(testCase)
            % R-014 (7.2.0): 1e-12 m west of due North gives atan2 = -1e-18,
            % and mod(-1e-18, 2*pi) rounds to exactly 2*pi, outside the
            % documented [0, 2*pi). That direction is North: 0.
            aer = referenceSystem.enuToAzimuthElevation([-1e-12 1e6 0]);
            aerDeg = referenceSystem.enuToAzimuthElevation([-1e-12 1e6 0], ...
                'AngleUnit', "deg");
            testCase.verifyEqual(aer(1), 0);
            testCase.verifyEqual(aerDeg(1), 0);
            % A direction clearly west of North keeps its azimuth.
            aer = referenceSystem.enuToAzimuthElevation([-1 1e3 0]);
            testCase.verifyEqual(aer(1), 2*pi - atan2(1, 1e3), 'AbsTol', 1e-15);
        end

        function geoidUndulation_contract_aRadianQueryOnTheGridEdgeIsInside(testCase)
            % R-015 (7.2.0): rad2deg(deg2rad(48)) is 48.000000000000007, and a
            % radian query on the edge of a regional grid was refused as
            % outsideGrid (2 of 3 edge points). Oracle: a planar field, which
            % bilinear interpolation reproduces exactly.
            latitude = 44:0.5:48;
            longitude = 8:0.5:12;
            [lonGrid, latGrid] = meshgrid(longitude, latitude);
            grid = struct('latitude', latitude, 'longitude', longitude, ...
                'undulation', 40 + 0.5*(latGrid - 44) + 0.25*(lonGrid - 8));
            query = deg2rad([48 10; 46 12; 44 8]);
            undulation = referenceSystem.geoidUndulation(query, grid);
            testCase.verifyEqual(undulation, [42.5; 42.0; 40.0], 'AbsTol', 1e-10);
            % A query a metre outside stays refused.
            testCase.verifyError(@() referenceSystem.geoidUndulation( ...
                deg2rad([48 + 1e-5, 10]), grid), ...
                'referenceSystem:geoidUndulation:outsideGrid');
        end

        function geodeticToCartesian_contract_rejectsATransposedArray(testCase)
            % Nx3, one point per row. A 3xN array of three points is a common
            % mistake at the L2 boundary, where the layout is the other way up.
            testCase.verifyError(@() ...
                referenceSystem.geodeticToCartesian(zeros(3, 7)), ...
                'referenceSystem:geodeticToCartesian:wrongPointSize');
        end

        function geodeticToCartesian_contract_squareArrayIsThreePoints(testCase)
            % The documented resolution of the ambiguity: a 3x3 input is three
            % points, never one transposed triple, and it must not error.
            xyz = referenceSystem.geodeticToCartesian(zeros(3, 3));

            testCase.verifySize(xyz, [3 3]);
        end

        function geodeticToCartesian_contract_rejectsALatitudeOutOfRange(testCase)
            % A Cartesian triple passed in as geodetic looks exactly like this,
            % which is the reason the guard exists.
            testCase.verifyError(@() referenceSystem.geodeticToCartesian( ...
                TestCoordinates.StationCartesian), ...
                'referenceSystem:geodeticToCartesian:latitudeOutOfRange');
        end

        function cartesianToGeodetic_contract_refusesTheGeocentricRegion(testCase)
            testCase.verifyError(@() ...
                referenceSystem.cartesianToGeodetic([0 0 0]), ...
                'referenceSystem:cartesianToGeodetic:nearGeocentre');
        end

        function cartesianToEnu_contract_refusesAnOriginCountMismatch(testCase)
            testCase.verifyError(@() referenceSystem.cartesianToEnu( ...
                zeros(5, 3), zeros(2, 3)), ...
                'referenceSystem:cartesianToEnu:originCountMismatch');
        end

        function cartesianToEnu_contract_cartesianOriginUnderTheGeodeticDefault(testCase)
            % The default 'OriginFormat' is "geodetic" and a Cartesian origin
            % supplied under it must fail loudly on the latitude guard rather
            % than produce a plausibly tilted frame.
            testCase.verifyError(@() referenceSystem.cartesianToEnu( ...
                TestCoordinates.StationCartesian, ...
                TestCoordinates.StationCartesian), ...
                'referenceSystem:geodeticToCartesian:latitudeOutOfRange');
        end

        function enuToNed_contract_rejectsAWrongWidth(testCase)
            testCase.verifyError(@() referenceSystem.enuToNed(zeros(4, 2)), ...
                'referenceSystem:enuToNed:wrongPointSize');
        end

        function geodeticToUtm_contract_rejectsAZoneOutOfRange(testCase)
            testCase.verifyError(@() referenceSystem.geodeticToUtm( ...
                TestCoordinates.StationGeodetic(1:2), 'AngleUnit', "deg", ...
                'Zone', 61), 'referenceSystem:geodeticToUtm:zoneOutOfRange');
        end

        function geodeticToUtm_contract_wrapsOnlyAnOutOfRangeLongitude(testCase)
            % 8.0.1: a longitude in [-180, 180) is used as given (the old
            % mod-based wrap rounded every one of them); one outside is
            % wrapped onto the same interval, so 180 is still -180 and 190 is
            % -170, in the same zone as before.
            atWrap = referenceSystem.geodeticToUtm([10 180; 10 -180], ...
                'AngleUnit', "deg");
            testCase.verifyEqual(atWrap(1, :), atWrap(2, :));
            beyond = referenceSystem.geodeticToUtm([10 190; 10 -170], ...
                'AngleUnit', "deg");
            testCase.verifyEqual(beyond(1, :), beyond(2, :), 'AbsTol', 1e-6);
        end

        function utmToGeodetic_contract_requiresAValidHemisphere(testCase)
            testCase.verifyError(@() referenceSystem.utmToGeodetic( ...
                TestCoordinates.StationUtm, 32, 0), ...
                'referenceSystem:utmToGeodetic:invalidHemisphere');
        end

        function geoidUndulation_contract_refusesAPointOutsideTheGrid(testCase)
            grid = TestCoordinates.regionalGrid();

            testCase.verifyError(@() referenceSystem.geoidUndulation( ...
                [30 12], grid, 'AngleUnit', "deg"), ...
                'referenceSystem:geoidUndulation:outsideGrid');
        end

        function geoidUndulation_contract_refusesAMalformedGrid(testCase)
            grid = TestCoordinates.regionalGrid();
            grid = rmfield(grid, 'undulation');

            testCase.verifyError(@() referenceSystem.geoidUndulation( ...
                [49 12], grid, 'AngleUnit', "deg"), ...
                'referenceSystem:geoidUndulation:malformedGrid');
        end

        function ellipsoidalToOrthometric_contract_refusesImplicitExpansion(testCase)
            % A column of heights against a row of undulations would expand to a
            % matrix of every combination without a word.
            testCase.verifyError(@() ...
                referenceSystem.ellipsoidalToOrthometric(zeros(5, 1), ...
                zeros(1, 5)), ...
                'referenceSystem:ellipsoidalToOrthometric:sizeMismatch');
        end

    end

    methods (Test, TestTags = {'reference'})

        function geodeticToCartesian_reference_matchesProj(testCase)
            xyz = referenceSystem.geodeticToCartesian( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            % PROJ agrees bit for bit here; both evaluate the same closed form.
            testCase.verifyEqual(xyz, TestCoordinates.StationCartesian, ...
                'AbsTol', 1e-8);
        end

        function cartesianToGeodetic_reference_matchesTheStation(testCase)
            % 1e-12 degrees is 1.1e-07 m at the surface and bounds the convergence of the
            % iterative inverse against its own stopping criterion; 1e-8 m on the height is
            % 1.6e-15 relative on a 6.4e6 m radius, a few ulp of the ellipsoidal normal.
            llh = referenceSystem.cartesianToGeodetic( ...
                TestCoordinates.StationCartesian, 'AngleUnit', "deg");

            testCase.verifyEqual(llh(1:2), ...
                TestCoordinates.StationGeodetic(1:2), 'AbsTol', 1e-12);
            testCase.verifyEqual(llh(3), TestCoordinates.StationGeodetic(3), ...
                'AbsTol', 1e-8);
        end

        function cartesianToEnu_reference_matchesPython(testCase)
            % 1e-8 m is about 1e-15 relative on the 6.4e6 m origin radius the difference is
            % formed against: it bounds two evaluations of the same subtraction and rotation
            % in different languages, not any geodetic quantity.
            target = referenceSystem.geodeticToCartesian( ...
                TestCoordinates.TargetGeodetic, 'AngleUnit', "deg");
            enu = referenceSystem.cartesianToEnu(target, ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            testCase.verifyEqual(enu, TestCoordinates.TargetEnu, 'AbsTol', 1e-8);
        end

        function enuToAzimuthElevation_reference_matchesPython(testCase)
            % 1e-14 rad is a few ulp of an atan2 of quantities of order unity; 1e-7 m is 1e-12
            % relative on the 1.05e5 m slant range and bounds the square root of a sum of
            % three squares.
            ael = referenceSystem.enuToAzimuthElevation( ...
                TestCoordinates.TargetEnu);

            testCase.verifyEqual(ael(1:2), ...
                TestCoordinates.TargetAzimuthElevation(1:2), 'AbsTol', 1e-14);
            testCase.verifyEqual(ael(3), ...
                TestCoordinates.TargetAzimuthElevation(3), 'AbsTol', 1e-7);
        end

        function enuToAzimuthElevation_reference_cardinalDirectionsByHand(testCase)
            % The one assertion that pins the clockwise-from-North convention.
            % atan2(n, e) instead of atan2(e, n) would put East at 0 and North
            % at pi/2, still in range and still smooth.
            ael = referenceSystem.enuToAzimuthElevation( ...
                [0 1 0; 1 0 0; 0 -1 0; -1 0 0], 'AngleUnit', "deg");

            testCase.verifyEqual(ael(:, 1), [0; 90; 180; 270], 'AbsTol', 1e-12, ...
                'North 0, East 90, South 180, West 270.');
        end

        function cartesianToSpherical_reference_matchesPython(testCase)
            % 1e-14 rad is a few ulp of an atan2 of quantities of order unity; 1e-7 m is 1.6e-14
            % relative on the 6.4e6 m geocentric radius and bounds the square root of a sum of
            % three squares.
            spherical = referenceSystem.cartesianToSpherical( ...
                TestCoordinates.StationCartesian);

            testCase.verifyEqual(spherical(1:2), ...
                TestCoordinates.StationSpherical(1:2), 'AbsTol', 1e-14);
            testCase.verifyEqual(spherical(3), ...
                TestCoordinates.StationSpherical(3), 'AbsTol', 1e-7);
        end

        function cartesianToSpherical_reference_geocentricIsNotGeodetic(testCase)
            % The two differ by up to 11.5 arcminutes and this asserts that the
            % difference is present, so that a silent swap of the two would
            % fail here rather than 21 km downstream.
            geocentric = referenceSystem.cartesianToSpherical( ...
                TestCoordinates.StationCartesian, 'AngleUnit', "deg");
            geodetic = referenceSystem.cartesianToGeodetic( ...
                TestCoordinates.StationCartesian, 'AngleUnit', "deg");

            difference = abs(geodetic(1) - geocentric(1))*60;
            testCase.verifyGreaterThan(difference, 10.0, ...
                'At 49 degrees the two latitudes differ by about 11 arcminutes.');
            testCase.verifyEqual(geocentric(2), geodetic(2), 'AbsTol', 1e-12, ...
                'The longitude is identical in the two systems.');
        end

        function rotationItrsToEnu_reference_matchesTheExplicitMatrix(testCase)
            % The composed form against the trigonometric one written out. The
            % explicit matrix is the reference here precisely because the
            % implementation deliberately does not contain it.
            latitude = deg2rad(TestCoordinates.StationGeodetic(1));
            longitude = deg2rad(TestCoordinates.StationGeodetic(2));
            expected = [ ...
                -sin(longitude), cos(longitude), 0; ...
                -sin(latitude)*cos(longitude), -sin(latitude)*sin(longitude), ...
                cos(latitude); ...
                cos(latitude)*cos(longitude), cos(latitude)*sin(longitude), ...
                sin(latitude)];

            R = referenceSystem.rotationItrsToEnu( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            testCase.verifyEqual(R, expected, 'AbsTol', 1e-15);
        end

        function geodeticToUtm_reference_matchesPythonAndProj(testCase)
            [en, zone, hemisphere] = referenceSystem.geodeticToUtm( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            testCase.verifyEqual(zone, 33, ...
                '12.878 E is east of the 12 E boundary, so zone 33.');
            testCase.verifyEqual(hemisphere, 1);
            testCase.verifyEqual(en, TestCoordinates.StationUtm, 'AbsTol', 1e-6, ...
                'Against the independent Python implementation of the series.');
            % The gap to the n^6 series is the documented n^3 truncation, not
            % a defect: 1.5e-06 m in easting and 4.9e-05 m in northing, the
            % northing term being the meridian arc series and independent of
            % the offset from the central meridian. 1e-4 m is twice that; it
            % was 5e-4 m while the reference was a WGS84 value.
            testCase.verifyEqual(en, TestCoordinates.StationUtmProj, ...
                'AbsTol', 1e-4, 'Against the n^6 series on GRS80.');
        end

        function geodeticToUtm_reference_forcedZoneCrossesTheBoundary(testCase)
            % The station forced into zone 32, its western neighbour. This is
            % what 'Zone' is for, and the easting of 782787 m - 283 km east of
            % the 9 E central meridian - is the visible cost of it.
            en = referenceSystem.geodeticToUtm( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg", ...
                'Zone', 32);

            testCase.verifyEqual(en, TestCoordinates.StationUtmZone32, ...
                'AbsTol', 1e-6);
            testCase.verifyEqual(en, TestCoordinates.StationUtmZone32Proj, ...
                'AbsTol', 1e-4, 'The n^6 series on GRS80 for the same point.');
        end

        function geodeticToUtm_reference_southernHemisphere(testCase)
            % 1e-6 m bounds the arithmetic against this toolbox's own recorded value, which is
            % a few ulp of a 6.3e6 m northing. The 1e-4 m against PROJ bounds the n^3 KRUEGER
            % TRUNCATION, measured at 6.3e-05 m near the central meridian and 1.1e-04 m at 20
            % degrees off it - a truncation bound, to be re-derived and not relaxed.
            [en, zone, hemisphere] = referenceSystem.geodeticToUtm( ...
                TestCoordinates.SydneyGeodetic, 'AngleUnit', "deg");

            testCase.verifyEqual(zone, 56);
            testCase.verifyEqual(hemisphere, -1);
            testCase.verifyEqual(en, TestCoordinates.SydneyUtm, 'AbsTol', 1e-6);
            testCase.verifyEqual(en, TestCoordinates.SydneyUtmProj, ...
                'AbsTol', 1e-4);
        end

        function geodeticToUtm_reference_zoneExceptionsAreOptional(testCase)
            % Southern Norway: zone 31 by the plain rule, zone 32 with the
            % widening. Both are correct answers to different questions, which
            % is why the exception must be asked for.
            point = [61.0, 5.0];

            [~, plain] = referenceSystem.geodeticToUtm(point, ...
                'AngleUnit', "deg");
            [~, widened] = referenceSystem.geodeticToUtm(point, ...
                'AngleUnit', "deg", 'ZoneException', "norway");

            testCase.verifyEqual(plain, 31);
            testCase.verifyEqual(widened, 32);
        end

        function geodeticToUtm_reference_latitudeBands(testCase)
            [~, ~, ~, band] = referenceSystem.geodeticToUtm( ...
                [0.5 0; 49.14 12; -33.86 151; 83 20; 88 20], ...
                'AngleUnit', "deg");

            testCase.verifyEqual(band, ["N"; "U"; "H"; "X"; ""], ...
                'Bands omit I and O; X spans 12 degrees; outside is empty.');
        end

        function geodeticToUtm_reference_thePoleIsTheScaledQuadrant(testCase)
            % Outside -80 to 84 degrees the projection is still computed (S-003, 7.2.2). At a
            % pole atanh(sin(lat)) is Inf and atan2/asinh take the limit, so every zone maps it
            % to the central meridian at k0 times the GRS80 meridian quadrant, 10001965.7293 m
            % (Moritz 1980). 1e-4 m bounds the n^3 Krueger truncation, measured at 7.0e-05 m.
            quadrant = 10001965.7293;
            [en, ~, hemisphere, band] = referenceSystem.geodeticToUtm( ...
                [90 0; 90 179; -90 3; -90 -177], 'AngleUnit', "deg");

            testCase.verifyTrue(all(isfinite(en), 'all'));
            testCase.verifyEqual(en(:, 1), 500000*ones(4, 1), 'AbsTol', 1e-9);
            testCase.verifyEqual(en(:, 2), ...
                [0.9996*quadrant*[1; 1]; 1e7 - 0.9996*quadrant*[1; 1]], 'AbsTol', 1e-4);
            testCase.verifyEqual(hemisphere, [1; 1; -1; -1]);
            testCase.verifyEqual(band, ["" ; ""; ""; ""]);
        end

        function ellipsoidalToOrthometric_reference_isTheDefinition(testCase)
            % H = h - N is one subtraction of numbers of order 1e2 m, so 1e-12 m is a few ulp.
            % What the test is really about is the SIGN of N, which is 100 m of height.
            H = referenceSystem.ellipsoidalToOrthometric(665.0, 46.5);
            testCase.verifyEqual(H, 618.5, 'AbsTol', 1e-12);
        end

    end

    methods (Test, TestTags = {'precision'})

        function enuToAzimuthElevation_precision_roundTripIsMachinePrecision(testCase)
            % The ACCURACY figure of enuToAzimuthElevation: the local vector
            % comes back to 1e-15 relative (8.2e-16 the largest found), at
            % every elevation up to 0.1 deg from the poles and from 1 m to
            % 40 000 km. Until 8.0.1 the help said 3.7e-10, a figure that
            % belongs to cartesianToEnu in metres.
            [azimuthDeg, elevationDeg, slantRange] = ndgrid(0:5:355, ...
                linspace(-89.9, 89.9, 361), [1 1e3 1e6 4e7]);
            aer = [deg2rad(azimuthDeg(:)), deg2rad(elevationDeg(:)), ...
                slantRange(:)];
            enu = referenceSystem.azimuthElevationToEnu(aer);
            back = referenceSystem.azimuthElevationToEnu( ...
                referenceSystem.enuToAzimuthElevation(enu));
            relative = vecnorm(back - enu, 2, 2) ./ vecnorm(enu, 2, 2);
            testCase.verifyLessThanOrEqual(max(relative), 2e-15, ...
                sprintf('Round trip reached %.2e relative.', max(relative)));
        end

        function cartesianToGeodetic_precision_roundTripOverTheGlobe(testCase)
            latitude = linspace(-90, 90, 181).';
            longitude = repmat(-179.0, 181, 1);
            worstHeight = 0;
            worstLatitude = 0;

            for height = [-10000, 0, 1e5, 4e7]
                llh = [latitude, longitude, repmat(height, 181, 1)];
                xyz = referenceSystem.geodeticToCartesian(llh, ...
                    'AngleUnit', "deg");
                back = referenceSystem.cartesianToGeodetic(xyz, ...
                    'AngleUnit', "deg");

                worstLatitude = max(worstLatitude, ...
                    max(abs(back(:, 1) - llh(:, 1))));
                worstHeight = max(worstHeight, max(abs(back(:, 3) - llh(:, 3))));
            end

            % Measured on A8: 4.4e-16 rad (2.5e-14 deg) and 2.24e-8 m, the
            % height at 4e7 m (about 0.5 ulp of the radius). 1e-13 deg adds
            % the degree conversion's own ulp (1.4e-14 deg at 90 deg); 5e-8 m
            % is about one ulp of 4.6e7 m. Until 7.1.0: 1e-12 deg and 1e-6 m,
            % which would have hidden a defect of a thousand ulp.
            testCase.verifyLessThan(worstLatitude, 1e-13, sprintf( ...
                'Worst latitude round trip: %.3e deg', worstLatitude));
            testCase.verifyLessThan(worstHeight, 5e-8, sprintf( ...
                'Worst height round trip: %.3e m', worstHeight));
        end

        function cartesianToGeodetic_precision_exactlyAtThePole(testCase)
            % Longitude is undefined on the axis and is returned as exactly 0
            % by the documented convention; latitude and height stay exact.
            ellipsoid = referenceSystem.ellipsoidParameters("GRS80");
            llh = referenceSystem.cartesianToGeodetic([0 0 ellipsoid.b + 100]);

            testCase.verifyEqual(llh(1), pi/2, 'AbsTol', 1e-15);
            testCase.verifyEqual(llh(2), 0);
            testCase.verifyEqual(llh(3), 100, 'AbsTol', 1e-8);
        end

        function geodeticToCartesian_precision_grs80AgainstWgs84IsVisible(testCase)
            % The default changed from WGS84 in v1 to GRS80 here, and the
            % difference is above this toolbox's own accuracy target, so it is
            % asserted rather than described.
            grs80 = referenceSystem.geodeticToCartesian([90 0 0], ...
                'AngleUnit', "deg");
            wgs84 = referenceSystem.geodeticToCartesian([90 0 0], ...
                'AngleUnit', "deg", 'Ellipsoid', "WGS84");

            difference = abs(grs80(3) - wgs84(3));
            testCase.verifyGreaterThan(difference, 1e-5);
            testCase.verifyLessThan(difference, 1e-3, sprintf( ...
                'Polar radius difference GRS80 to WGS84: %.3e m', difference));
        end

        function cartesianToEnu_precision_roundTripAtTenThousandKilometres(testCase)
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(71);
            enu = (rand(200, 3) - 0.5)*2e7;
            xyz = referenceSystem.enuToCartesian(enu, ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");
            back = referenceSystem.cartesianToEnu(xyz, ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            worst = max(abs(back - enu), [], 'all');
            testCase.verifyLessThan(worst, 1e-6, sprintf( ...
                'Differencing two 1e7 m coordinates costs this: %.3e m', worst));
        end

        function cartesianToEnu_precision_originFormatsAgree(testCase)
            % The M-7 fix: position and orientation come from ONE argument, so
            % the two ways of naming the same origin must agree exactly.
            target = referenceSystem.geodeticToCartesian( ...
                TestCoordinates.TargetGeodetic, 'AngleUnit', "deg");
            originCartesian = referenceSystem.geodeticToCartesian( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            fromGeodetic = referenceSystem.cartesianToEnu(target, ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");
            fromCartesian = referenceSystem.cartesianToEnu(target, ...
                originCartesian, 'OriginFormat', "cartesian");

            testCase.verifyEqual(fromCartesian, fromGeodetic, 'AbsTol', 1e-8);
        end

        function rotationItrsToNed_precision_isAProperRotation(testCase)
            % A determinant is a sum of six triple products of sines and cosines of order
            % unity, so 1e-14 is a few ulp of that sum. PROPER is the claim: an improper
            % rotation is a reflection and would still be orthogonal.
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(73);
            origin = [(rand(1, 50) - 0.5)*180; (rand(1, 50) - 0.5)*360].';
            R = referenceSystem.rotationItrsToNed(origin, 'AngleUnit', "deg");

            residual = max(abs(pagemtimes(R, 'transpose', R, 'none') - ...
                eye(3)), [], 'all');
            determinant = zeros(1, 50);
            for k = 1:50
                determinant(k) = det(R(:, :, k));
            end

            testCase.verifyLessThan(residual, 1e-14);
            testCase.verifyEqual(determinant, ones(1, 50), 'AbsTol', 1e-14, ...
                'The axis exchange and the sign flip each contribute -1.');
        end

        function enuToNed_precision_agreesWithTheRotationPair(testCase)
            % Two independent routes to the same local frame: exchange the
            % components, or build the NED rotation directly.
            target = referenceSystem.geodeticToCartesian( ...
                TestCoordinates.TargetGeodetic, 'AngleUnit', "deg");
            origin = referenceSystem.geodeticToCartesian( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");

            enu = referenceSystem.cartesianToEnu(target, ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");
            viaExchange = referenceSystem.enuToNed(enu);

            R = referenceSystem.rotationItrsToNed( ...
                TestCoordinates.StationGeodetic, 'AngleUnit', "deg");
            direct = (target - origin)*R.';

            testCase.verifyEqual(viaExchange, direct, 'AbsTol', 1e-8);
        end

        function enuToNed_precision_roundTripIsBitIdentical(testCase)
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(77);
            enu = (rand(50, 3) - 0.5)*1e5;
            back = referenceSystem.nedToEnu(referenceSystem.enuToNed(enu));

            testCase.verifyTrue(isequal(back, enu), ...
                'Indexing and a sign change only; no arithmetic.');
        end

        function utmToGeodetic_precision_roundTripInsideTheZone(testCase)
            latitude = linspace(-79, 83, 60).';
            longitude = 9.0 + linspace(-3, 3, 60).';
            llh = [latitude, longitude];

            [en, zone, hemisphere] = referenceSystem.geodeticToUtm(llh, ...
                'AngleUnit', "deg");
            back = referenceSystem.utmToGeodetic(en, zone, hemisphere, ...
                'AngleUnit', "deg");

            worst = max(abs(back - llh), [], 'all')*111320;

            % MEASURED, not assumed: 7.4e-04 m, worst near +-55 degrees, and
            % reproduced to the same digits by the independent Python
            % implementation - so it is the METHOD, not this code. The forward
            % and inverse n^3 series are inverse to O(n^3) only; they are not
            % exact inverses of each other, and the residual decomposes as
            % 6.2e-05 m from the forward meridian arc and 7.1e-04 m from the
            % inverse conformal-latitude series (re-measured against the n^6
            % series on GRS80 for 7.1.0; 1.7e-04 and 5.9e-04 m before). The original 1e-9 deg bound
            % was a guess at machine precision and was wrong by four orders;
            % see handover section A.3 #14, corrected in revision 1.53.
            testCase.verifyLessThan(worst, 1.5e-3, sprintf( ...
                'Worst UTM round trip: %.3e m of ground distance', worst));
        end

        function azimuthElevationToEnu_precision_roundTrip(testCase)
            % 1e-12 rad bounds an angle recovered through an atan2 after two trigonometric
            % products; the relative 1e-14 on the range bounds a square root of a sum of three
            % squares. Both are floating-point bounds and neither is a pointing accuracy.
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(83);
            ael = [rand(100, 1)*2*pi, (rand(100, 1) - 0.5)*pi*0.98, ...
                rand(100, 1)*1e6];
            back = referenceSystem.enuToAzimuthElevation( ...
                referenceSystem.azimuthElevationToEnu(ael));

            testCase.verifyEqual(back(:, 1), ael(:, 1), 'AbsTol', 1e-12);
            testCase.verifyEqual(back(:, 2), ael(:, 2), 'AbsTol', 1e-12);
            testCase.verifyEqual(back(:, 3), ael(:, 3), 'RelTol', 1e-14);
        end

        function orthometricToEllipsoidal_precision_isTheExactInverse(testCase)
            % The pair is one addition and one subtraction, so 1e-11 m is a few ulp of heights
            % of order 1e3 m. There is no model error here to bound.
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(89);
            h = (rand(100, 1) - 0.2)*3000;
            N = (rand(100, 1) - 0.5)*100;

            back = referenceSystem.orthometricToEllipsoidal( ...
                referenceSystem.ellipsoidalToOrthometric(h, N), N);

            testCase.verifyEqual(back, h, 'AbsTol', 1e-11);
        end

        function geoidUndulation_precision_reproducesAPlanarField(testCase)
            % A field that is exactly linear in latitude and longitude is
            % reproduced exactly by bilinear interpolation, so any error here
            % is an indexing error and not an interpolation error.
            grid = TestCoordinates.regionalGrid();
            query = [49.13, 12.37; 48.5, 11.0; 50.9, 13.9];
            expected = 40.0 + 0.5*(query(:, 1) - 48.0) + ...
                0.25*(query(:, 2) - 10.0);

            undulation = referenceSystem.geoidUndulation(query, grid, ...
                'AngleUnit', "deg");

            testCase.verifyEqual(undulation, expected, 'AbsTol', 1e-10);
        end


        function cartesianToSpherical_precision_latitudeHoldsNextToThePolarAxis(testCase)
            % Points d from the polar axis at z = 6.4e6 m, d from 0.01 m to
            % 10 km. Oracle: the colatitude atan(d/z) by its series
            % c - c^3/3 + c^5/5 (c = d/z <= 1.6e-3; the next term is below
            % 1e-23 rad), built without atan2. 7.0.1 used asin(z/r), which
            % rounds z/r to 1 next to the axis: 7.81e-9 rad at d = 0.05 m and
            % the round trip lost the whole 5 cm. AbsTol 4 ulp of pi/2 on the
            % latitude; 1e-8 m on the round trip (r*eps(pi/2) is 1.4e-9 m).
            z = 6.4e6;
            d = logspace(-2, 4, 61).';
            c = d/z;
            oracle = pi/2 - (c - c.^3/3 + c.^5/5);
            points = [d, zeros(size(d)), repmat(z, size(d))];
            spherical = referenceSystem.cartesianToSpherical(points);
            testCase.verifyEqual(spherical(:, 1), oracle, 'AbsTol', 4*eps(pi/2));

            back = referenceSystem.sphericalToCartesian(spherical);
            testCase.verifyLessThan(max(vecnorm(back - points, 2, 2)), 1e-8);

            south = referenceSystem.cartesianToSpherical([0.05 0 -z]);
            testCase.verifyEqual(south(1), -pi/2 + 0.05/z, 'AbsTol', 4*eps(pi/2));
        end

        function enuToAzimuthElevation_precision_elevationHoldsNextToTheZenith(testCase)
            % Targets 1e-9 to 1e-3 rad off the zenith at 1000 km, plus the
            % 5 mm offset at which 7.0.1 lost 5.0e-9 rad (asin(u/r) with u/r
            % rounded to 1; worst 1.35e-8 rad over this span). Oracle: the
            % zenith distance atan(h/u) by its series, built without atan2;
            % AbsTol 4 ulp of pi/2.
            u = 1e6;
            h = [0.005; u*logspace(-9, -3, 61).'];
            c = h/u;
            oracle = pi/2 - (c - c.^3/3 + c.^5/5);
            enu = [zeros(size(h)), h, repmat(u, size(h))];
            ael = referenceSystem.enuToAzimuthElevation(enu);
            testCase.verifyEqual(ael(:, 2), oracle, 'AbsTol', 4*eps(pi/2));

            back = referenceSystem.azimuthElevationToEnu(ael);
            testCase.verifyLessThan(max(vecnorm(back - enu, 2, 2)), 3.7e-10*u);
        end
    end

    methods (Test, TestTags = {'diagnostics'})

        function enuToAzimuthElevation_diagnostics_zeroRangeGivesNaNElevation(testCase)
            % Section C.6 rule 5: undefined but valid, so NaN and not an error.
            % The range, which carries the information, stays exactly zero.
            ael = referenceSystem.enuToAzimuthElevation([0 0 0]);

            testCase.verifyEqual(ael(1), 0);
            testCase.verifyTrue(isnan(ael(2)));
            testCase.verifyEqual(ael(3), 0);
        end

        function cartesianToSpherical_diagnostics_geocentreGivesNaNLatitude(testCase)
            spherical = referenceSystem.cartesianToSpherical([0 0 0]);

            testCase.verifyTrue(isnan(spherical(1)));
            testCase.verifyEqual(spherical(3), 0);
        end

        function geoidUndulation_diagnostics_longitudeWrapsIntoTheGrid(testCase)
            % A grid on 0 to 360 and a query at a negative longitude must meet.
            grid = TestCoordinates.regionalGrid();
            grid.longitude = grid.longitude + 350;      % now 360 to 366

            positive = referenceSystem.geoidUndulation([49.0, 362.0], grid, ...
                'AngleUnit', "deg");
            wrapped = referenceSystem.geoidUndulation([49.0, 2.0], grid, ...
                'AngleUnit', "deg");

            testCase.verifyEqual(wrapped, positive, 'AbsTol', 1e-12);
        end

    end

    methods (Test, TestTags = {'vectorization'})

        function geodeticToCartesian_vectorization_arrayEqualsLoop(testCase)
            % AbsTol 0 IS SOUND HERE because the map is elementwise: no matrix product and no
            % reduction stands between a row and its result, so the batch and the single call
            % execute identical arithmetic on identical numbers (obligation O13).
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(97);
            llh = [(rand(30, 1) - 0.5)*180, (rand(30, 1) - 0.5)*360, ...
                rand(30, 1)*1e4];
            batch = referenceSystem.geodeticToCartesian(llh, 'AngleUnit', "deg");

            for k = 1:size(llh, 1)
                single = referenceSystem.geodeticToCartesian(llh(k, :), ...
                    'AngleUnit', "deg");
                testCase.verifyEqual(batch(k, :), single, 'AbsTol', 0, ...
                    sprintf('Row %d must be bit identical to the scalar call.', ...
                    k));
            end
        end

        function cartesianToGeodetic_vectorization_arrayEqualsLoop(testCase)
            % AbsTol 0 is sound because the iteration is elementwise per row: no reduction
            % crosses rows, so batch and single execute identical arithmetic (obligation O13).
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(101);
            llh = [(rand(30, 1) - 0.5)*180, (rand(30, 1) - 0.5)*360, ...
                rand(30, 1)*1e4];
            xyz = referenceSystem.geodeticToCartesian(llh, 'AngleUnit', "deg");
            batch = referenceSystem.cartesianToGeodetic(xyz);

            for k = 1:size(xyz, 1)
                single = referenceSystem.cartesianToGeodetic(xyz(k, :));
                testCase.verifyEqual(batch(k, :), single, 'AbsTol', 0);
            end
        end

        function cartesianToEnu_vectorization_perPointOriginsEqualTheLoop(testCase)
            % 1e-9 m RATHER THAN ZERO because this leg passes through a 3x3 by 3xN product,
            % where BLAS may block the larger operand differently (obligation O13). 1e-9 m is
            % about one ulp of the 6.4e6 m origin radius.
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(103);
            origin = [(rand(20, 1) - 0.5)*160, (rand(20, 1) - 0.5)*360, ...
                rand(20, 1)*100];
            target = referenceSystem.geodeticToCartesian(origin + ...
                [0.01, 0.01, 50], 'AngleUnit', "deg");

            batch = referenceSystem.cartesianToEnu(target, origin, ...
                'AngleUnit', "deg");

            for k = 1:20
                single = referenceSystem.cartesianToEnu(target(k, :), ...
                    origin(k, :), 'AngleUnit', "deg");
                testCase.verifyEqual(batch(k, :), single, 'AbsTol', 1e-9);
            end
        end

        function geodeticToUtm_vectorization_arrayEqualsLoop(testCase)
            % AbsTol 0 is sound because the Krueger series is evaluated elementwise per point,
            % with no reduction across points (obligation O13).
            rngState = rng;
            restoreRng = onCleanup(@() rng(rngState));
            rng(107);
            llh = [(rand(25, 1) - 0.5)*160, (rand(25, 1) - 0.5)*360];
            [batch, zone] = referenceSystem.geodeticToUtm(llh, ...
                'AngleUnit', "deg");

            for k = 1:size(llh, 1)
                [single, singleZone] = referenceSystem.geodeticToUtm( ...
                    llh(k, :), 'AngleUnit', "deg");
                testCase.verifyEqual(batch(k, :), single, 'AbsTol', 0);
                testCase.verifyEqual(zone(k), singleZone);
            end
        end

    end

    methods (Static, Access = private)

        function grid = regionalGrid()
            %REGIONALGRID A small planar test grid, degrees and metres.
            %   N is exactly linear in latitude and longitude, so bilinear
            %   interpolation reproduces it exactly and any discrepancy is an
            %   indexing error rather than an interpolation error.
            latitude = 48.0:0.25:51.0;
            longitude = 10.0:0.25:16.0;
            [longitudeGrid, latitudeGrid] = meshgrid(longitude, latitude);
            undulation = 40.0 + 0.5*(latitudeGrid - 48.0) + ...
                0.25*(longitudeGrid - 10.0);

            grid = struct('latitude', latitude, 'longitude', longitude, ...
                'undulation', undulation);
        end

    end


    methods (Test, TestTags = {'contract'})

        function sphericalToCartesian_contract_shapeAndRefusal(testCase)
            % P17: sphericalToCartesian reached session S6 with no test that
            % called it directly - it was exercised only as the return leg of a
            % round trip named for its partner, and a wrong column order there
            % cancels out. Driven forwards on its own it cannot.
            point = [0.5 1.0 6800000; -0.2 -2.0 6700000];

            cartesian = referenceSystem.sphericalToCartesian(point);

            testCase.verifySize(cartesian, [2 3], 'One row of output per row in.');
            testCase.verifyError(@() referenceSystem.sphericalToCartesian( ...
                [0.5 1.0]), ...
                'referenceSystem:sphericalToCartesian:wrongPointSize');
        end

        function cartesianToSpherical_contract_shapeAndRefusal(testCase)
            cartesian = [4075532.4772346476 931770.21864193969 4801623.4209741941];

            spherical = referenceSystem.cartesianToSpherical(cartesian);

            testCase.verifySize(spherical, [1 3], 'One row of output per row in.');
            testCase.verifyError(@() referenceSystem.cartesianToSpherical( ...
                [1 2 3 4]), ...
                'referenceSystem:cartesianToSpherical:wrongPointSize');
        end

        function nedToEnu_contract_shapeAndRefusal(testCase)
            enu = referenceSystem.nedToEnu([1 2 3; 4 5 6]);

            testCase.verifySize(enu, [2 3], 'One row of output per row in.');
            testCase.verifyError(@() referenceSystem.nedToEnu([1 2]), ...
                'referenceSystem:nedToEnu:wrongPointSize');
        end

        function enuToCartesian_contract_refusesABadOriginCount(testCase)
            % The origin is given ONCE or once per point, and nothing else. A
            % two-row origin against three points is the shape that would
            % otherwise be broadcast by implicit expansion into a plausible and
            % wrong answer.
            enu = [1000 2000 300; 0 0 0; -500 250 10];
            origin = [48.5 11.25 550; 49.0 11.5 600];

            testCase.verifyError(@() referenceSystem.enuToCartesian(enu, origin, ...
                'AngleUnit', "deg"), ...
                'referenceSystem:enuToCartesian:originCountMismatch');
            testCase.verifyError(@() referenceSystem.enuToCartesian([1 2], ...
                [48.5 11.25 550], 'AngleUnit', "deg"), ...
                'referenceSystem:enuToCartesian:wrongPointSize');
        end

        function azimuthElevationToEnu_contract_shapeAndRefusal(testCase)
            enu = referenceSystem.azimuthElevationToEnu( ...
                [135 30 1000; 0 90 500], 'AngleUnit', "deg");

            testCase.verifySize(enu, [2 3], 'One row of output per row in.');
            testCase.verifyError(@() referenceSystem.azimuthElevationToEnu( ...
                [1.1 0.4]), ...
                'referenceSystem:azimuthElevationToEnu:wrongPointSize');
        end

        function enuToAzimuthElevation_contract_shapeAndRefusal(testCase)
            azimuthElevation = referenceSystem.enuToAzimuthElevation( ...
                [1000 2000 300; -500 -500 100]);

            testCase.verifySize(azimuthElevation, [2 3], 'One row per row in.');
            testCase.verifyError(@() referenceSystem.enuToAzimuthElevation( ...
                [1 2 3 4]), ...
                'referenceSystem:enuToAzimuthElevation:wrongPointSize');
        end

        function orthometricToEllipsoidal_contract_refusesAMismatchedUndulation(testCase)
            testCase.verifyError(@() referenceSystem.orthometricToEllipsoidal( ...
                [100; 200; 300], [45; 46]), ...
                'referenceSystem:orthometricToEllipsoidal:sizeMismatch');
        end

    end

    methods (Test, TestTags = {'reference'})

        function sphericalToCartesian_reference_matchesTheClosedForm(testCase)
            % Hand-checkable geometry: geocentric latitude 45 degrees, longitude
            % 30 degrees, radius 6 800 000 m, so
            % X = r cos(phi) cos(lambda), Y = r cos(phi) sin(lambda),
            % Z = r sin(phi). Evaluated independently in Python; the point is
            % chosen away from every axis so that a swapped column shows.
            expected = [4.16413256273140339e+06, 2.40416305603426136e+06, ...
                4.80832611206852272e+06];

            cartesian = referenceSystem.sphericalToCartesian([45 30 6800000], ...
                'AngleUnit', "deg");

            % 1e-8 m bounds the difference between two evaluations of the same
            % three products of trigonometric functions in different languages:
            % about 1e-16 relative on a 6.8e6 m radius, that is 1e-9 m, doubled
            % for the degree-to-radian conversion. It is not a model bound.
            testCase.verifyEqual(cartesian, expected, 'AbsTol', 1e-8, ...
                'The spherical to Cartesian map differs from the closed form.');
        end

        function nedToEnu_reference_isThePublishedAxisChange(testCase)
            % NED to ENU is [N E D] -> [E N -D], exactly. The literal is the
            % definition and the assertion is exact: the function permutes and
            % negates, so no arithmetic stands between input and output and
            % AbsTol 0 is a claim about the function rather than about BLAS
            % blocking (obligation O13).
            ned = [10 20 30; -1 -2 -3];

            enu = referenceSystem.nedToEnu(ned);

            testCase.verifyEqual(enu, [20 10 -30; -2 -1 3], 'AbsTol', 0, ...
                'The NED to ENU axis change is not the published permutation.');
        end

        function enuToNed_reference_isThePublishedAxisChange(testCase)
            % The partner of the case above, and the reason both exist rather
            % than one with a flag (decision D36).
            enu = [20 10 -30; -2 -1 3];

            ned = referenceSystem.enuToNed(enu);

            testCase.verifyEqual(ned, [10 20 30; -1 -2 -3], 'AbsTol', 0, ...
                'The ENU to NED axis change is not the published permutation.');
        end

        function enuToCartesian_reference_matchesTheIndependentAssembly(testCase)
            % Origin 48.5 N, 11.25 E, 550 m on GRS80; local offset 1000 m east,
            % 2000 m north, 300 m up. Computed in Python from the ellipsoidal
            % normal formulae, N = a / sqrt(1 - e^2 sin^2 phi), and the
            % transposed ENU rotation. The offset has three distinct non-zero
            % components so that a swapped or dropped axis cannot cancel.
            expected = [4.15176741104392754e+06, 8.26857475698669674e+05, ...
                4.75585947913605440e+06];

            cartesian = referenceSystem.enuToCartesian([1000 2000 300], ...
                [48.5 11.25 550], 'AngleUnit', "deg");

            % 1e-7 m bounds two evaluations of the same expression in different
            % languages at a radius of 6.4e6 m: 1e-16 relative is 6e-10 m, and
            % the margin covers the degree conversion and the sum of three
            % rotated components. Nothing here is a model error.
            testCase.verifyEqual(cartesian, expected, 'AbsTol', 1e-7, ...
                'The ENU to Cartesian map differs from the independent assembly.');
        end

        function azimuthElevationToEnu_reference_matchesTheClosedForm(testCase)
            % Azimuth 135 degrees CLOCKWISE FROM NORTH, elevation 30 degrees,
            % slant range 1000 m, so E = r cos(el) sin(az), N = r cos(el)
            % cos(az), U = r sin(el). South-east and upward: E positive, N
            % negative. A counter-clockwise or from-east convention would put
            % the signs elsewhere, which is what this literal pins.
            expected = [6.12372435695794593e+02, -6.12372435695794479e+02, ...
                4.99999999999999943e+02];

            enu = referenceSystem.azimuthElevationToEnu([135 30 1000], ...
                'AngleUnit', "deg");

            % 1e-10 m is a few ulp of a 1000 m range through two trigonometric
            % factors; it bounds the arithmetic and no physical quantity.
            testCase.verifyEqual(enu, expected, 'AbsTol', 1e-10, ...
                'The azimuth-elevation convention differs from the closed form.');
        end

        function rotationItrsToNed_reference_matchesTheIndependentAssembly(testCase)
            % At 48.5 N, 11.25 E. Row 1 is the North unit vector in earth-fixed
            % components, row 2 East, row 3 Down. Computed in Python from the
            % standard local-level triad. THE ROW ORDER IS THE CLAIM: the same
            % three vectors in the ENU order would be an equally valid rotation
            % matrix, orthogonal and unit-determinant, and wrong.
            expected = [ ...
                -7.34564746623645015e-01, -1.46114012744547855e-01,  6.62620048215737500e-01; ...
                -1.95090322016128248e-01,  9.80785280403230431e-01,  0.00000000000000000e+00; ...
                -6.49887989790074228e-01, -1.29270758580750655e-01, -7.48955720789002077e-01];

            R = referenceSystem.rotationItrsToNed([48.5 11.25], 'AngleUnit', "deg");

            % 1e-15 is a few ulp of unity: the entries are products of two
            % trigonometric functions of numbers of order unity, so the bound
            % is on the arithmetic, not on any geodetic quantity.
            testCase.verifyEqual(R, expected, 'AbsTol', 1e-15, ...
                'The earth-fixed to NED triad differs from the independent one.');
        end

        function utmToGeodetic_reference_invertsThePublishedProjPoint(testCase)
            % The n^6 series' easting and northing for the station on GRS80
            % (a PROJ EPSG:32632, i.e. WGS84, pair until 7.1.0), driven
            % backwards through this toolbox. Running the reference numbers
            % the other way is what covers the inverse Krueger series, the
            % DOMINANT term of the round trip - 7.1e-04 m of the 7.4e-04 m
            % total worst case, 5.5e-04 m (5.0e-09 deg of latitude) here.
            geodetic = referenceSystem.utmToGeodetic( ...
                TestCoordinates.StationUtmProj, 33, 1, 'AngleUnit', "deg");

            % 2e-8 degrees is 2.2e-03 m at this latitude and bounds the n^3
            % Krueger truncation of the inverse series, 7.1e-04 m worst case
            % over the zone against an n^6 forward grid. It is a TRUNCATION
            % bound, not a rounding one, and it must be re-derived rather than
            % relaxed if the series order changes.
            testCase.verifyEqual(geodetic(1:2), ...
                TestCoordinates.StationGeodetic(1:2), 'AbsTol', 2e-8, ...
                'The inverse projection does not return the published point.');
        end

        function orthometricToEllipsoidal_reference_isTheDefinition(testCase)
            % h = H + N, the definition of the two height systems. The numbers
            % are exact in binary so the assertion is exact; what is being
            % checked is the SIGN of N, which is positive where the geoid lies
            % above the ellipsoid, and a sign error here is 100 m of height.
            h = referenceSystem.orthometricToEllipsoidal(618.5, 46.5);

            testCase.verifyEqual(h, 665.0, 'AbsTol', 0, ...
                'The orthometric to ellipsoidal height is not H + N.');
        end

    end

    methods (Test, TestTags = {'precision'})

        function sphericalToCartesian_precision_roundTripAcrossTheSphere(testCase)
            % Driven over a spread that includes the equator and both hemispheres
            % but stops short of the poles, where longitude is undefined and the
            % round trip cannot be asserted componentwise. The pole itself is a
            % separate edge case with its own test.
            latitude = linspace(-1.4, 1.4, 41)';
            longitude = linspace(-3.0, 3.0, 41)';
            radius = 6.7e6 + 1e5 * sin(latitude);
            spherical = [latitude, longitude, radius];

            back = referenceSystem.cartesianToSpherical( ...
                referenceSystem.sphericalToCartesian(spherical));

            % 1e-15 rad is a few ulp of an angle of order unity, which is what
            % an atan2 of two exactly-rounded products returns; 1e-8 m is 1e-15
            % relative on a 6.7e6 m radius. Both bound floating-point rounding.
            testCase.verifyLessThan(max(abs(back(:, 1:2) - spherical(:, 1:2)), ...
                [], 'all'), 1e-15, 'The angular round trip does not close.');
            testCase.verifyLessThan(max(abs(back(:, 3) - radius)), 1e-8, ...
                'The radial round trip does not close.');
        end

        function cartesianToSpherical_precision_atThePoleAndTheEquator(testCase)
            % The two edge cases the representation actually has: at the pole the
            % latitude is exactly +-pi/2 and longitude is arbitrary, at the
            % equator the latitude is exactly zero and the radius is the
            % Cartesian norm. Both are asserted for what IS defined there.
            point = [0 0 6.4e6; 0 0 -6.4e6; 6.378e6 0 0];

            spherical = referenceSystem.cartesianToSpherical(point);

            % 1e-16 rad is one ulp of pi/2: the latitude at the pole comes from
            % atan2(z, 0), which is exact, so only the representation of pi/2
            % contributes.
            testCase.verifyEqual(spherical(1, 1), pi / 2, 'AbsTol', 1e-16, ...
                'The north pole is not at +pi/2.');
            testCase.verifyEqual(spherical(2, 1), -pi / 2, 'AbsTol', 1e-16, ...
                'The south pole is not at -pi/2.');
            testCase.verifyEqual(spherical(3, 1), 0, 'AbsTol', 1e-16, ...
                'The equator is not at zero latitude.');
            % AbsTol 0: the radius on an axis is the absolute value of one
            % component and involves no summation.
            testCase.verifyEqual(spherical(3, 3), 6.378e6, 'AbsTol', 0, ...
                'The equatorial radius is not the Cartesian norm.');
        end

    end

    methods (Test, TestTags = {'speed'})

        function cartesianToGeodetic_speed_oneMillionPoints(testCase)
            % Section B.7 publishes a target for cartesianToGeodetic and the
            % suite has never measured it - only its partner geodeticToCartesian
            % was benchmarked. The two are not interchangeable: the forward map
            % is closed form and the inverse is iterative, so this is the one
            % that can degrade when a convergence criterion changes.
            %
            % 0.15 s, RE-DERIVED AT REV. 1.250 FROM THE SLOWEST OF THREE
            % MEASURED MEDIANS, 0.074467 s - see the class help of
            % TestPerformance for the runs and the rule. The 0.3 s it replaces
            % came from section B.7 and was never a measurement of this
            % function; it happens to sit at exactly 4x what the function
            % costs, which is a budget rather than a detector.
            targetSeconds = 0.15;
            point = TestPerformance.earthFixedCloud(1000000);

            medianSeconds = TestPerformance.medianDuration(@() ...
                referenceSystem.cartesianToGeodetic(point), 3);

            testCase.log(matlab.unittest.Verbosity.Concise, ...
                TestPerformance.benchmarkRecord("cartesianToGeodetic", 1000000, ...
                medianSeconds, targetSeconds));
            if medianSeconds > targetSeconds
                warning('referenceSystem:test:slowerThanTarget', ...
                    'cartesianToGeodetic took %.3f s against a %.3f s target.', ...
                    medianSeconds, targetSeconds);
            end
            testCase.verifyLessThan(medianSeconds, 5 * targetSeconds);
        end

    end

    methods (Test, TestTags = {'contract'})

        function geodeticToCartesian_contract_rejectsANonFiniteInput(testCase)
            % A NaN latitude passes the range guard (abs(NaN) > limit is
            % false), so without mustBeFinite it came back as a NaN position.
            testCase.verifyError(@() ...
                referenceSystem.geodeticToCartesian([NaN 0 0]), ...
                'MATLAB:validators:mustBeFinite');
        end

        function geodeticToCartesian_contract_refusesAnIncompleteEllipsoidStruct(testCase)
            % A hand-built struct without e2 used to fail with MATLAB's bare
            % field error, naming no toolbox function.
            testCase.verifyError(@() referenceSystem.geodeticToCartesian( ...
                [0 0 0], 'Ellipsoid', struct('a', 6378137.0)), ...
                'referenceSystem:geodeticToCartesian:invalidEllipsoid');
        end

        function utmToGeodetic_contract_scalarHemisphereAppliesToEveryPoint(testCase)
            % The help allows a 1x1 hemisphere for N points. Used as a logical
            % index, a scalar -1 selected point 1 only, so every later
            % southern point lost its 10000000 m false northing.
            southern = [-33.858611, 151.214167; -34.5, 150.5; -33.0, 152.0];
            [en, zone] = referenceSystem.geodeticToUtm(southern, ...
                'AngleUnit', "deg", 'Zone', 56);

            scalarForm = referenceSystem.utmToGeodetic(en, zone, -1, ...
                'AngleUnit', "deg");
            perPointForm = referenceSystem.utmToGeodetic(en, zone, ...
                [-1; -1; -1], 'AngleUnit', "deg");

            testCase.verifyEqual(scalarForm, perPointForm, 'AbsTol', 0);
            testCase.verifyEqual(scalarForm, southern, 'AbsTol', 1e-7);
        end

        function utmToGeodetic_contract_longitudeIsWrappedIntoRange(testCase)
            % Easting 900000 m at 10 N in zone 60 lies 3.65 degrees east of the
            % 177 E central meridian, at 180.65 E. The output range is
            % (-180, 180], so it must come back as -179.35. Its mirror image
            % about the central meridian, easting 100000 m, fixes the value:
            % lon(900000) - 177 = 177 - lon(100000), then minus 360.
            en = [900000, 1110000; 100000, 1110000];

            latLon = referenceSystem.utmToGeodetic(en, 60, 1, 'AngleUnit', "deg");

            testCase.verifyLessThanOrEqual(latLon(1, 2), 180);
            testCase.verifyGreaterThan(latLon(1, 2), -180);
            testCase.verifyEqual(latLon(1, 2), -6 - latLon(2, 2), 'AbsTol', 1e-9);
            testCase.verifyEqual(latLon(1, 1), latLon(2, 1), 'AbsTol', 1e-12);
        end

        function geoidUndulation_contract_refusesALongitudeOutsideARegionalGrid(testCase)
            % The help promises an error, not a NaN, for a point outside the
            % grid. The longitude wrap cannot bring 20 E into a 10 to 16 E
            % grid, and interp2 used to return NaN for it without a word.
            grid = TestCoordinates.regionalGrid();

            testCase.verifyError(@() referenceSystem.geoidUndulation( ...
                [49 20], grid, 'AngleUnit', "deg"), ...
                'referenceSystem:geoidUndulation:outsideGrid');
        end

    end

    methods (Test, TestTags = {'diagnostics'})

        function geoidUndulation_diagnostics_globalGridIsClosedAcrossTheSeam(testCase)
            % A global grid stored as 0:1:359 leaves a one-degree seam between
            % 359 and 360. A query there must be interpolated between the last
            % column and the first, not returned as NaN by interp2. The field
            % is linear in latitude, so the bilinear value is exact:
            % 0.5*50 + 20*(cosd(359) + cosd(0))/2 at 359.5 E.
            latitude = 40:1:60;
            longitude = 0:1:359;
            [longitudeGrid, latitudeGrid] = meshgrid(longitude, latitude);
            geoidGrid = struct('latitude', latitude, 'longitude', longitude, ...
                'undulation', 0.5*latitudeGrid + 20*cosd(longitudeGrid));
            expected = 25 + 10*(cosd(359) + 1);

            east = referenceSystem.geoidUndulation([50, 359.5], geoidGrid, ...
                'AngleUnit', "deg");
            west = referenceSystem.geoidUndulation([50, -0.5], geoidGrid, ...
                'AngleUnit', "deg");

            testCase.verifyEqual(east, expected, 'AbsTol', 1e-10);
            testCase.verifyEqual(west, expected, 'AbsTol', 1e-10);
        end

    end

end
