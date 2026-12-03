classdef ProbesCoord < matlab.unittest.TestCase
%PROBESCOORD Numerics-review probes, group "terrestrial coordinates and datums".
%   Read-only review probes. Each method prints one line beginning 'PROBE <name>:'.
%   Methods named N_/R_ for suspected defects FAIL while the defect exists;
%   CLAIM_ methods check a documented accuracy figure with the claimed tolerance.
%   Run with the repo on the path:  results = runtests('ProbesCoord');
%   No file I/O, no RNG, no global state is changed.

    methods (Test)

        % ------------------------------------------------------------------
        function N_coord_sphericalLatitudeNearAxis(testCase)
            % Oracle: exact construction. For x = [0.05 0 6.4e6], 0.05^2 is below
            % half an ulp of 6.4e6^2 (ulp 0.0078 m^2), so the radius rounds to
            % 6.4e6 exactly and z/r == 1; the correct geocentric latitude is
            % atan2(6.4e6, 0.05) = pi/2 - 7.8125e-9 rad and the round trip must
            % return X = 0.05 m. Claim (cartesianToSpherical help, l.49-51):
            % round trip to 2.4e-16 relative. asin(z/r) (l.95) loses the offset.
            x = [0.05 0 6.4e6];
            s = referenceSystem.cartesianToSpherical(x);
            back = referenceSystem.sphericalToCartesian(s);
            latErr = abs(s(1) - atan2(x(3), hypot(x(1), x(2))));
            posErr = norm(back - x);
            % Envelope: points at distance d from the polar axis, radius 6.4e6 m.
            d = logspace(-2, 4, 61).';
            col = d/6.4e6;
            pts = 6.4e6*[sin(col), zeros(size(col)), cos(col)];
            env = vecnorm(referenceSystem.sphericalToCartesian( ...
                referenceSystem.cartesianToSpherical(pts)) - pts, 2, 2);
            fprintf(['PROBE N_coord_sphericalLatitudeNearAxis: latitude error %.3e rad, ', ...
                'round-trip error %.3e m at 0.05 m from axis (claim %.1e m); envelope ', ...
                'd=1 m: %.2e m, d=10 m: %.2e m, d=100 m: %.2e m\n'], latErr, posErr, ...
                2.4e-16*norm(x), env(find(d >= 1, 1)), env(find(d >= 10, 1)), ...
                env(find(d >= 100, 1)));
            testCase.verifyLessThan(posErr, 1e-8, 'round trip near the polar axis');
            testCase.verifyLessThan(latErr, 1e-15, 'latitude near the polar axis');
            testCase.verifyLessThan(max(env), 1e-8, 'envelope near the axis');
        end

        % ------------------------------------------------------------------
        function N_coord_elevationNearZenith(testCase)
            % Oracle: exact construction. enu = [0 0.005 1e6]: 0.005^2 is below half
            % an ulp of 1e12, so the range rounds to 1e6 and u/r == 1 exactly; the
            % true elevation is atan2(1e6, 0.005) = pi/2 - 5e-9 rad. Claims
            % (enuToAzimuthElevation help l.50-62): round trip to 3.7e-10 relative
            % at every elevation; "the elevation stays exact throughout".
            enu = [0 0.005 1e6];
            aer = referenceSystem.enuToAzimuthElevation(enu);
            elErr = abs(aer(2) - atan2(enu(3), hypot(enu(1), enu(2))));
            back = referenceSystem.azimuthElevationToEnu(aer);
            posErr = norm(back - enu);
            % Envelope over off-zenith angles 1e-9 .. 1e-3 rad at 1000 km.
            th = logspace(-9, -3, 601).';
            pts = 1e6*[zeros(size(th)), sin(th), cos(th)];
            a2 = referenceSystem.enuToAzimuthElevation(pts);
            envEl = max(abs(a2(:, 2) - atan2(pts(:, 3), hypot(pts(:, 1), pts(:, 2)))));
            fprintf(['PROBE N_coord_elevationNearZenith: elevation error %.3e rad, ', ...
                'round-trip error %.3e m (claim %.1e m); worst elevation error over ', ...
                'off-zenith 1e-9..1e-3 rad: %.3e rad\n'], elErr, posErr, ...
                3.7e-10*norm(enu), envEl);
            testCase.verifyLessThan(elErr, 4*eps(pi/2), 'elevation near zenith');
            testCase.verifyLessThan(posErr, 3.7e-10*norm(enu), 'round trip near zenith');
            testCase.verifyLessThan(envEl, 1e-14, 'elevation envelope near zenith');
        end

        % ------------------------------------------------------------------
        function R_coord_azimuthRangeUpperBound(testCase)
            % Oracle: documented range [0, 2*pi) (help l.23-24). A target 1e-12 m
            % west of due North gives atan2 = -1e-18; mod(-1e-18, 2*pi) evaluates to
            % 2*pi in double (2*pi - 1e-18 rounds to 2*pi), i.e. outside the range.
            aer = referenceSystem.enuToAzimuthElevation([-1e-12 1e6 0]);
            aerDeg = referenceSystem.enuToAzimuthElevation([-1e-12 1e6 0], ...
                'AngleUnit', "deg");
            fprintf('PROBE R_coord_azimuthRangeUpperBound: azimuth %.17g rad (2*pi = %.17g), %.17g deg\n', ...
                aer(1), 2*pi, aerDeg(1));
            testCase.verifyLessThan(aer(1), 2*pi);
            testCase.verifyLessThan(aerDeg(1), 360);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_vermeilleRoundTrip(testCase)
            % Oracle: round trip geodetic -> Cartesian -> geodetic (invariant).
            % Claim (cartesianToGeodetic help l.69-79): over latitudes -90..90 and
            % heights -10 km..40000 km latitude to 1.1e-16 rad, longitude to
            % 2.2e-16 rad, height to 4.1e-10 m; at -6000 km to 1e-9 m.
            % Reviewer C replica (same op order, glibc libm) measured 2.2e-16 rad and
            % 2.4e-9 m (surface) .. 1.5e-8 m (4e7 m), 2.8e-9 m at -6000 km.
            k = (0:1800).';
            lat = deg2rad(k/10 - 90);
            lon = deg2rad(mod(k, 360) - 180 + 0.5);
            worst = zeros(1, 3);
            for h = [-1e4, 0, 1e3, 1e5, 4e5, 2e7, 4e7]
                llh = [lat, lon, repmat(h, size(lat))];
                back = referenceSystem.cartesianToGeodetic( ...
                    referenceSystem.geodeticToCartesian(llh));
                away = abs(lat) < deg2rad(89.9);
                worst = max(worst, [max(abs(back(:, 1) - lat)), ...
                    max(abs(back(away, 2) - lon(away))), max(abs(back(:, 3) - h))]);
            end
            llh = [lat, lon, repmat(-6e6, size(lat))];
            back = referenceSystem.cartesianToGeodetic( ...
                referenceSystem.geodeticToCartesian(llh));
            deep = max(abs(back(:, 3) + 6e6));
            fprintf(['PROBE CLAIM_coord_vermeilleRoundTrip: max |dlat| %.2e rad (claim 1.1e-16), ', ...
                'max |dlon| %.2e rad (claim 2.2e-16), max |dh| %.2e m (claim 4.1e-10), ', ...
                'at h=-6000 km %.2e m (claim 1e-9)\n'], worst, deep);
            testCase.verifyLessThanOrEqual(worst(1), 1.1e-16);
            testCase.verifyLessThanOrEqual(worst(2), 2.2e-16);
            testCase.verifyLessThanOrEqual(worst(3), 4.1e-10);
            testCase.verifyLessThanOrEqual(deep, 1e-9);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_vermeilleAgainstVpa(testCase)
            % Oracle: fixed-point iteration phi = atan((Z + e2*N*sin(phi))/p) in
            % 40-digit vpa on the EXACT binary values of the double inputs and of
            % a, e2 (sym(...,'f')); h = p*cos + Z*sin - a*sqrt(1 - e2*sin^2).
            % Claim: "exact to machine precision"; accuracy page row 13 "~1e-9 m".
            % Reviewer C oracle (quad precision) measured <= 3.1e-16 rad and
            % 1.7e-9 m at the surface, 3.4e-8 m at 1e8 m.
            testCase.assumeTrue(license('test', 'Symbolic_Toolbox') == 1 && ...
                ~isempty(ver('symbolic')), 'Symbolic Math Toolbox not available');
            ell = referenceSystem.ellipsoidParameters("GRS80");
            llhDeg = [45 10 0; 89.9999999 0 100; -0.000001 30 0; 0 0 0; ...
                60 -120 1e8; 30 45 -6e6; -89.999 170 1e3; 12.3 -45.6 3.6e7];
            xyz = referenceSystem.geodeticToCartesian(llhDeg, 'AngleUnit', "deg");
            got = referenceSystem.cartesianToGeodetic(xyz);
            digitsOld = digits(40);
            restore = onCleanup(@() digits(digitsOld));
            a = sym(ell.a, 'f');
            e2 = sym(ell.e2, 'f');
            err = zeros(size(xyz, 1), 2);
            for k = 1:size(xyz, 1)
                X = sym(xyz(k, 1), 'f'); Y = sym(xyz(k, 2), 'f'); Z = sym(xyz(k, 3), 'f');
                p = vpa(sqrt(X^2 + Y^2));
                phi = vpa(atan2(Z, p*(1 - e2)));
                for it = 1:40
                    N = a/sqrt(1 - e2*sin(phi)^2);
                    phi = vpa(atan2(Z + e2*N*sin(phi), p));
                end
                h = vpa(p*cos(phi) + Z*sin(phi) - a*sqrt(1 - e2*sin(phi)^2));
                err(k, :) = [abs(double(vpa(sym(got(k, 1), 'f') - phi))), ...
                    abs(double(vpa(sym(got(k, 3), 'f') - h)))];
            end
            surf = abs(llhDeg(:, 3)) <= 1e5;
            fprintf(['PROBE CLAIM_coord_vermeilleAgainstVpa: max |dlat| %.2e rad, max |dh| ', ...
                '%.2e m for |h|<=100 km, %.2e m for satellite/deep heights\n'], ...
                max(err(:, 1)), max(err(surf, 2)), max(err(~surf, 2)));
            testCase.verifyLessThan(max(err(:, 1)), 4*eps(pi/2));
            testCase.verifyLessThan(max(err(surf, 2)), 3e-9, '~1e-9 m class at the surface');
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_utmCentralMeridianArc(testCase)
            % Oracle: on the central meridian the UTM northing is k0 times the
            % meridian arc, computed here by adaptive quadrature of
            % M = a(1-e2)/(1-e2 sin^2)^1.5 (independent of any series).
            % Claim (geodeticToUtm help l.55-68, accuracy page row 14): forward
            % northing error 1.71e-4 m on the central meridian. Reviewer derivation:
            % the n^3 truncation alone is 6.2e-5 m; 1.71e-4 m is truncation plus a
            % GRS80/WGS84 mismatch in the PROJ reference.
            ell = referenceSystem.ellipsoidParameters("GRS80");
            latDeg = (-80:0.5:84).';
            en = referenceSystem.geodeticToUtm([latDeg, repmat(15, size(latDeg))], ...
                'AngleUnit', "deg", 'Zone', 33);
            M = @(t) ell.a*(1 - ell.e2)./(1 - ell.e2*sin(t).^2).^1.5;
            arc = arrayfun(@(p) integral(M, 0, p, 'AbsTol', 1e-10, 'RelTol', 1e-15), ...
                deg2rad(latDeg));
            falseNorthing = 1e7*(latDeg < 0);
            err = abs(en(:, 2) - falseNorthing - 0.9996*arc);
            [worst, at] = max(err);
            fprintf(['PROBE CLAIM_coord_utmCentralMeridianArc: max northing error on the CM ', ...
                '%.3e m at %.1f deg (claim 1.71e-4 m; n^3 truncation derived 6.2e-5 m); ', ...
                'max easting offset %.1e m\n'], worst, latDeg(at), max(abs(en(:, 1) - 5e5)));
            testCase.verifyLessThanOrEqual(worst, 1.71e-4);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_utmInverseTruncation(testCase)
            % Oracle: exact grid coordinates from the n^6 Krueger forward series
            % (Karney 2011 eq. 35 coefficients; validated on the CM against
            % quadrature in this probe, expected < 1e-8 m), then utmToGeodetic.
            % Claim (utmToGeodetic help l.57-63): inverse alone 5.9e-4 m, forward
            % 1.7e-4 m, round trip 7.4e-4 m. Reviewer derivation: inverse alone
            % 7.1e-4 m; 5.9e-4 m is reproduced only by feeding WGS84 coordinates.
            ell = referenceSystem.ellipsoidParameters("GRS80");
            a = ell.a; f = ell.f; n = f/(2 - f); e = sqrt(f*(2 - f)); k0 = 0.9996;
            A = a/(1 + n)*(1 + n^2/4 + n^4/64 + n^6/256);
            alpha = [n/2 - 2/3*n^2 + 5/16*n^3 + 41/180*n^4 - 127/288*n^5 + 7891/37800*n^6, ...
                13/48*n^2 - 3/5*n^3 + 557/1440*n^4 + 281/630*n^5 - 1983433/1935360*n^6, ...
                61/240*n^3 - 103/140*n^4 + 15061/26880*n^5 + 167603/181440*n^6, ...
                49561/161280*n^4 - 179/168*n^5 + 6601661/7257600*n^6, ...
                34729/80640*n^5 - 3418889/1995840*n^6, 212378941/319334400*n^6];
            j = 1:6;
            latDeg = (-79.5:0.25:83.5).';
            % CM validation of the oracle
            arc = arrayfun(@(p) integral(@(t) a*(1 - ell.e2)./(1 - ell.e2*sin(t).^2).^1.5, ...
                0, p, 'AbsTol', 1e-10, 'RelTol', 1e-15), deg2rad(latDeg));
            worstInverse = 0; oracleCheck = 0;
            for offset = [0 1 3]
                lat = deg2rad(latDeg); dl = deg2rad(offset)*ones(size(lat));
                tc = sinh(atanh(sin(lat)) - e*atanh(e*sin(lat)));
                xp = atan2(tc, cos(dl)); ep = asinh(sin(dl)./hypot(tc, cos(dl)));
                xi = xp + sum(alpha.*sin(2*j.*xp).*cosh(2*j.*ep), 2);
                eta = ep + sum(alpha.*cos(2*j.*xp).*sinh(2*j.*ep), 2);
                hem = 1 - 2*(lat < 0);
                en = [5e5 + k0*A*eta, 1e7*(lat < 0) + k0*A*xi];
                if offset == 0
                    oracleCheck = max(abs(k0*A*xi - k0*arc));
                end
                back = referenceSystem.utmToGeodetic(en, 33, hem, 'AngleUnit', "deg");
                Mr = a*(1 - ell.e2)./(1 - ell.e2*sin(lat).^2).^1.5;
                Nr = a./sqrt(1 - ell.e2*sin(lat).^2);
                g = hypot(deg2rad(back(:, 1) - latDeg).*Mr, ...
                    deg2rad(back(:, 2) - (15 + offset)).*Nr.*cos(lat));
                worstInverse = max(worstInverse, max(g));
            end
            fprintf(['PROBE CLAIM_coord_utmInverseTruncation: n^6 oracle vs quadrature %.2e m; ', ...
                'inverse-only ground error %.3e m (claim 5.9e-4 m; derived 7.1e-4 m)\n'], ...
                oracleCheck, worstInverse);
            testCase.assertLessThan(oracleCheck, 1e-7, 'oracle not validated');
            testCase.verifyLessThanOrEqual(worstInverse, 5.9e-4);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_utmRoundTrip(testCase)
            % Oracle: invariant (forward then inverse). Claim: 7.4e-4 m worst over
            % -79.5..83.5 deg, near +-55 (geodeticToUtm help l.94-97). Reviewer
            % replica: 7.44e-4 m at -55 deg (0 deg offset), 7.45e-4 m at 3 deg.
            latDeg = (-79.5:0.25:83.5).';
            ell = referenceSystem.ellipsoidParameters("GRS80");
            worst = 0;
            for offset = [0 1 3]
                llh = [latDeg, repmat(15 + offset, size(latDeg))];
                [en, zone, hem] = referenceSystem.geodeticToUtm(llh, 'AngleUnit', "deg");
                back = referenceSystem.utmToGeodetic(en, zone, hem, 'AngleUnit', "deg");
                lat = deg2rad(latDeg);
                Mr = ell.a*(1 - ell.e2)./(1 - ell.e2*sin(lat).^2).^1.5;
                Nr = ell.a./sqrt(1 - ell.e2*sin(lat).^2);
                worst = max(worst, max(hypot(deg2rad(back(:, 1) - latDeg).*Mr, ...
                    deg2rad(back(:, 2) - llh(:, 2)).*Nr.*cos(lat))));
            end
            fprintf('PROBE CLAIM_coord_utmRoundTrip: worst ground error %.3e m (claim 7.4e-4 m)\n', worst);
            testCase.verifyLessThanOrEqual(worst, 7.5e-4);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_utmProjFixtureEllipsoid(testCase)
            % Oracle: n^6 Krueger forward (as in CLAIM_coord_utmInverseTruncation)
            % on GRS80 and on WGS84 for the station 49.144969 N 12.877940 E, zone 33.
            % TestCoordinates.m:41-50 labels StationUtmProj "UTM, GRS80 ... PROJ";
            % the comment at l.287 says EPSG:32632, a WGS 84 CRS. Reviewer derivation:
            % the fixture equals the WGS84 value, not the GRS80 one (dN 1.2e-4 m).
            fixture = [345243.20331225690, 5445739.60368369520];   % TestCoordinates.m:50
            truth = zeros(2, 2);
            invf = [298.257222101, 298.257223563];
            for k = 1:2
                a = 6378137; f = 1/invf(k); n = f/(2 - f); e = sqrt(f*(2 - f)); k0 = 0.9996;
                A = a/(1 + n)*(1 + n^2/4 + n^4/64 + n^6/256);
                alpha = [n/2 - 2/3*n^2 + 5/16*n^3 + 41/180*n^4 - 127/288*n^5 + 7891/37800*n^6, ...
                    13/48*n^2 - 3/5*n^3 + 557/1440*n^4 + 281/630*n^5 - 1983433/1935360*n^6, ...
                    61/240*n^3 - 103/140*n^4 + 15061/26880*n^5 + 167603/181440*n^6, ...
                    49561/161280*n^4 - 179/168*n^5 + 6601661/7257600*n^6, ...
                    34729/80640*n^5 - 3418889/1995840*n^6, 212378941/319334400*n^6];
                j = 1:6;
                lat = deg2rad(49.144969); dl = deg2rad(12.877940 - 15);
                tc = sinh(atanh(sin(lat)) - e*atanh(e*sin(lat)));
                xp = atan2(tc, cos(dl)); ep = asinh(sin(dl)/hypot(tc, cos(dl)));
                xi = xp + sum(alpha.*sin(2*j*xp).*cosh(2*j*ep));
                eta = ep + sum(alpha.*cos(2*j*xp).*sinh(2*j*ep));
                truth(k, :) = [5e5 + k0*A*eta, k0*A*xi];
            end
            code = referenceSystem.geodeticToUtm([49.144969 12.877940], 'AngleUnit', "deg");
            fprintf(['PROBE CLAIM_coord_utmProjFixtureEllipsoid: fixture-GRS80 truth [%.2e %.2e] m, ', ...
                'fixture-WGS84 truth [%.2e %.2e] m, code-GRS80 truth [%.2e %.2e] m\n'], ...
                fixture - truth(1, :), fixture - truth(2, :), code - truth(1, :));
            testCase.verifyLessThan(max(abs(fixture - truth(1, :))), 1e-6, ...
                'PROJ fixture is not the GRS80 value it is labelled as');
        end

        % ------------------------------------------------------------------
        function N_coord_wanderAngleRateAtPole(testCase)
            % Oracle: derivation. rates.wanderAngleRate = -vE*tan(lat)/(R_N + h)
            % (wanderAzimuthRotation.m:372, :287). At lat = 90 deg, tan(pi/2) =
            % 1.633e16 in double, so 100 m/s east gives about -2.6e11 rad/s,
            % returned as a finite number. Help l.128-129: "nothing diverges".
            % Pass condition: an error, a non-finite flag, or a bounded rate.
            errored = false; rate = NaN;
            try
                [~, rates] = referenceSystem.wanderAzimuthRotation([90 0 0], 0, ...
                    'Velocity', [100 0], 'AngleUnit', "deg");
                rate = rates.wanderAngleRate;
            catch exception
                errored = true;
                fprintf('PROBE N_coord_wanderAngleRateAtPole: error %s\n', exception.identifier);
            end
            if ~errored
                fprintf('PROBE N_coord_wanderAngleRateAtPole: wanderAngleRate %.3e rad/s at the pole, vE = 100 m/s\n', rate);
            end
            testCase.verifyTrue(errored || ~isfinite(rate) || abs(rate) < 1, ...
                'a silently enormous finite wander-angle rate at the pole');
        end

        % ------------------------------------------------------------------
        function R_coord_geoidRadianBoundaryRefused(testCase)
            % Oracle: planar field N = 40 + 0.5*(lat-44) + 0.25*(lon-8) on a regional
            % grid 44..48 N, 8..12 E; bilinear interpolation of a planar field is
            % exact. Queries ON the grid edge, given in radians (default unit):
            % (180/pi)*((pi/180)*48) = 48.000000000000007 > 48 and likewise for 12,
            % so geoidUndulation.m:180-190 / :195-205 refuse a valid point.
            lat = 44:0.5:48; lon = 8:0.5:12;
            [LON, LAT] = meshgrid(lon, lat);
            grid = struct('latitude', lat, 'longitude', lon, ...
                'undulation', 40 + 0.5*(LAT - 44) + 0.25*(LON - 8));
            query = deg2rad([48 10; 46 12; 44 8]);
            expected = [42.5; 42.0; 40.0];
            got = NaN(3, 1); id = strings(3, 1);
            for k = 1:3
                try
                    got(k) = referenceSystem.geoidUndulation(query(k, :), grid);
                catch exception
                    id(k) = exception.identifier;
                end
            end
            fprintf('PROBE R_coord_geoidRadianBoundaryRefused: results [%g %g %g] m, errors [%s | %s | %s]\n', ...
                got(1), got(2), got(3), char(id(1)), char(id(2)), char(id(3)));
            testCase.verifyEqual(got, expected, 'AbsTol', 1e-10);
        end

        % ------------------------------------------------------------------
        function R_coord_ellipsoidStructNotValidated(testCase)
            % Oracle: an ellipsoid with e2 >= 1 is not an ellipsoid; the struct path
            % of resolveEllipsoid.m:65-76 checks field presence only, so
            % geodeticToCartesian returns a COMPLEX result (sqrt of 1 - 1.2*sin^2 < 0).
            bad = struct('a', 6378137, 'e2', 1.2);
            errored = false; y = [];
            try
                y = referenceSystem.geodeticToCartesian([1.4 0 0], 'Ellipsoid', bad);
            catch exception
                errored = true;
                fprintf('PROBE R_coord_ellipsoidStructNotValidated: error %s\n', exception.identifier);
            end
            if ~errored
                fprintf('PROBE R_coord_ellipsoidStructNotValidated: returned isreal=%d, value %s\n', ...
                    isreal(y), mat2str(y, 6));
            end
            testCase.verifyTrue(errored, 'invalid ellipsoid struct accepted silently');
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_molodenskyStandard(testCase)
            % Oracle: the exact Cartesian route (geodeticToCartesian on Hayford,
            % add the translation, cartesianToGeodetic on WGS84). Claim
            % (applyMolodensky help l.76-86): 16 mm north, 15 mm east, 8 mm up over a
            % global 5 deg grid for (89.5, 93.8, 123.1) m. Reviewer Python replica:
            % 16.1 / 15.1 / 7.7 mm on lat -85..85, h = 0.
            [LA, LO] = meshgrid(-85:5:85, -180:5:175);
            llh = [LA(:), LO(:), zeros(numel(LA), 1)];
            shift = struct('translation', [89.5 93.8 123.1], ...
                'deltaSemiMajorAxis', -251.0, 'deltaFlattening', -1.41927022558e-05);
            molo = referenceSystem.applyMolodensky(llh, shift, ...
                'SourceEllipsoid', "Hayford1924", 'AngleUnit', "deg");
            xyz = referenceSystem.geodeticToCartesian(llh, 'Ellipsoid', "Hayford1924", ...
                'AngleUnit', "deg") + [89.5 93.8 123.1];
            exact = referenceSystem.cartesianToGeodetic(xyz, 'Ellipsoid', "WGS84", ...
                'AngleUnit', "deg");
            w = referenceSystem.ellipsoidParameters("WGS84");
            lat = deg2rad(exact(:, 1));
            Mr = w.a*(1 - w.e2)./(1 - w.e2*sin(lat).^2).^1.5;
            Nr = w.a./sqrt(1 - w.e2*sin(lat).^2);
            north = max(abs(deg2rad(molo(:, 1) - exact(:, 1)).*Mr));
            east = max(abs(angle(exp(1i*deg2rad(molo(:, 2) - exact(:, 2)))).*Nr.*cos(lat)));
            up = max(abs(molo(:, 3) - exact(:, 3)));
            fprintf('PROBE CLAIM_coord_molodenskyStandard: north %.1f mm, east %.1f mm, up %.1f mm (claim 16/15/8)\n', ...
                1e3*[north, east, up]);
            testCase.verifyLessThanOrEqual(1e3*[north, east, up], [16.5 15.5 8.5]);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_helmertConventionAndInverse(testCase)
            % Oracle 1: IOGP 373-7-2 position-vector formula by hand: a point on the
            % x axis rotated by +rz moves to +y: [a, a*rz, 0] (coordinate frame: -y).
            % Oracle 2: round trip forward/inverse; claim "exact to machine
            % precision", 4.7e-10 m for arcsecond rotations (help l.98-102).
            a = 6378137;
            p = struct('translation', [0 0 0], 'rotation', [0 0 1e-6], 'scale', 0);
            pv = referenceSystem.applyHelmert7([a 0 0], p, ...
                'HelmertConvention', "positionVector", 'ParameterUnits', "si");
            cf = referenceSystem.applyHelmert7([a 0 0], p, ...
                'HelmertConvention', "coordinateFrame", 'ParameterUnits', "si");
            legacy = struct('translation', [-87 -98 -121], 'rotation', [3 -2.5 1.5], ...
                'scale', 5);
            x = [4075532.4772 931770.2186 4801623.4210; -2694045.0 -4293642.0 3857878.0; ...
                6378137 0 0; 0 0 6356752.3141];
            fwd = referenceSystem.applyHelmert7(x, legacy, ...
                'HelmertConvention', "coordinateFrame", 'ParameterUnits', "datum");
            back = referenceSystem.applyHelmert7(fwd, legacy, ...
                'HelmertConvention', "coordinateFrame", 'ParameterUnits', "datum", ...
                'Inverse', true);
            rt = max(vecnorm(back - x, 2, 2));
            fprintf(['PROBE CLAIM_coord_helmertConventionAndInverse: PV y %.9f m (expect %.9f), ', ...
                'CF y %.9f m (expect %.9f), legacy round trip %.2e m (claim 4.7e-10 m)\n'], ...
                pv(2), a*1e-6, cf(2), -a*1e-6, rt);
            testCase.verifyEqual(pv, [a a*1e-6 0], 'AbsTol', 1e-9);
            testCase.verifyEqual(cf, [a -a*1e-6 0], 'AbsTol', 1e-9);
            testCase.verifyLessThan(rt, 4*eps(6.4e6));
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_itrfIgnTable(testCase)
            % Oracle: IGN Transfo-ITRF2020_TRFs.txt values as recalled by the reviewer
            % (file not reachable from the review machine; values agree with
            % itrfParameters.m:147-185), applied with the IGN formula written out
            % independently: XS = X + T + D*X + R*X, R = [0 -R3 R2; R3 0 -R1; -R2 R1 0],
            % parameters P(t) = P + Pdot*(t - 2015.0), mm / ppb / mas.
            % Claim (convertItrf help l.97-101): 1.0e-9 m agreement with PROJ.
            x = [4027894.006 307045.600 4919474.910; -2694045.0 -4293642.0 3857878.0];
            cases = { ...
                "ITRF2014", [-1.4 -0.9 1.4 -0.42 0 0 0], [0 -0.1 0.2 0 0 0 0], 2020.0; ...
                "ITRF93", [-65.8 1.9 -71.3 4.47 -3.36 -4.33 0.75], ...
                [-2.8 -0.2 -2.3 0.12 -0.11 -0.19 0.07], 2010.0; ...
                "ITRF2000", [-0.2 0.8 -34.2 2.25 0 0 0], [0.1 0 -1.7 0.11 0 0 0], 1997.5};
            mas = pi/180/3600/1000;
            worst = 0; worstRt = 0;
            for k = 1:size(cases, 1)
                P = cases{k, 2} + cases{k, 3}*(cases{k, 4} - 2015.0);
                T = P(1:3)*1e-3; D = P(4)*1e-9; R = P(5:7)*mas;
                Rm = [0 -R(3) R(2); R(3) 0 -R(1); -R(2) R(1) 0];
                expected = x + T + D*x + x*Rm.';
                got = referenceSystem.convertItrf(x, "ITRF2020", cases{k, 1}, cases{k, 4});
                back = referenceSystem.convertItrf(got, cases{k, 1}, "ITRF2020", cases{k, 4});
                worst = max(worst, max(abs(got - expected), [], 'all'));
                worstRt = max(worstRt, max(abs(back - x), [], 'all'));
            end
            fprintf('PROBE CLAIM_coord_itrfIgnTable: max |code - IGN formula| %.2e m, round trip %.2e m (claim 1.0e-9 m)\n', ...
                worst, worstRt);
            testCase.verifyLessThan(worst, 2e-9);
            testCase.verifyLessThan(worstRt, 2e-9);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_itrfVelocityDerivative(testCase)
            % Oracle: central difference of the position transformation along the
            % station's own motion x(t) = x0 + v*(t - 2020): the transformed velocity
            % must equal d/dt of the transformed position (second-order terms
            % ~1e-11 m/yr; rounding ~2e-9 m/yr). Claim: "VELOCITY IS EXACT".
            x0 = [4027894.006 307045.600 4919474.910];
            v = [-0.0152 0.0191 0.0115];
            [~, vOut] = referenceSystem.convertItrf(x0, "ITRF2014", "ITRF93", 2020.0, ...
                'Velocity', v);
            yA = referenceSystem.convertItrf(x0 - 0.5*v, "ITRF2014", "ITRF93", 2019.5);
            yB = referenceSystem.convertItrf(x0 + 0.5*v, "ITRF2014", "ITRF93", 2020.5);
            err = max(abs((yB - yA) - vOut));
            fprintf('PROBE CLAIM_coord_itrfVelocityDerivative: |v - dX/dt| %.2e m/yr\n', err);
            testCase.verifyLessThan(err, 1e-8);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_ellipsoidConstants(testCase)
            % Oracle: published derived constants. GRS80 (Moritz 2000, Bull. Geod.):
            % e2 = 0.00669438002290, b = 6356752.3141 m. WGS84 (NIMA TR8350.2,
            % Table 3.3): e2 = 0.00669437999014, b = 6356752.3142 m.
            g = referenceSystem.ellipsoidParameters("GRS80");
            w = referenceSystem.ellipsoidParameters("WGS84");
            fprintf('PROBE CLAIM_coord_ellipsoidConstants: GRS80 e2 %.14f b %.4f; WGS84 e2 %.14f b %.4f; b difference %.3e m\n', ...
                g.e2, g.b, w.e2, w.b, w.b - g.b);
            testCase.verifyEqual(g.e2, 0.00669438002290, 'AbsTol', 6e-15);
            testCase.verifyEqual(w.e2, 0.00669437999014, 'AbsTol', 6e-15);
            testCase.verifyEqual(g.b, 6356752.3141, 'AbsTol', 6e-5);
            testCase.verifyEqual(w.b, 6356752.3142, 'AbsTol', 6e-5);
        end

        % ------------------------------------------------------------------
        function CLAIM_coord_enuRoundTrip(testCase)
            % Oracle: invariant (cartesianToEnu then enuToCartesian). Claim
            % (cartesianToEnu help l.64-67): 3.7e-10 m at 100 km, 1.9e-9 m at
            % 10000 km; "exact to machine precision" -> tolerance 4 ulp of the
            % largest coordinate involved.
            origin = [49.145 12.878 665];
            x0 = referenceSystem.geodeticToCartesian(origin, 'AngleUnit', "deg");
            dirs = [1 0 0; 0 1 0; 0 0 1; 1 1 1; -1 2 -0.5]./vecnorm([1 0 0; 0 1 0; 0 0 1; 1 1 1; -1 2 -0.5], 2, 2);
            out = zeros(1, 2); ranges = [1e5 1e7];
            for k = 1:2
                tgt = x0 + ranges(k)*dirs;
                enu = referenceSystem.cartesianToEnu(tgt, origin, 'AngleUnit', "deg");
                back = referenceSystem.enuToCartesian(enu, origin, 'AngleUnit', "deg");
                out(k) = max(vecnorm(back - tgt, 2, 2));
            end
            fprintf('PROBE CLAIM_coord_enuRoundTrip: 100 km %.2e m (claim 3.7e-10), 10000 km %.2e m (claim 1.9e-9)\n', out);
            testCase.verifyLessThan(out(1), 4*eps(6.4e6));
            testCase.verifyLessThan(out(2), 4*eps(1.7e7));
        end

        % ------------------------------------------------------------------
        function R_coord_robustnessSweep(testCase)
            % SURVEY, verifies nothing. One line per function-input pair:
            % ok (size, class, real, any NaN, any Inf) or the error identifier.
            % Categories are assigned by the reviewer from this table.
            grid = struct('latitude', -90:1:90, 'longitude', 0:1:359, ...
                'undulation', 40 + zeros(181, 360));
            helm = struct('translation', [1 2 3], 'rotation', [0.1 0.2 0.3], 'scale', 1);
            shift = struct('translation', [89.5 93.8 123.1], ...
                'deltaSemiMajorAxis', -251.0, 'deltaFlattening', -1.41927022558e-05);
            b = 6356752.314140347;
            fns = { ...
                'geodeticToCartesian', @(x) referenceSystem.geodeticToCartesian(x), [0.8 0.2 100], [pi/2 0 0]; ...
                'cartesianToGeodetic', @(x) referenceSystem.cartesianToGeodetic(x), [4e6 1e6 4.8e6], [0 0 b]; ...
                'cartesianToSpherical', @(x) referenceSystem.cartesianToSpherical(x), [4e6 1e6 4.8e6], [0 0 b]; ...
                'sphericalToCartesian', @(x) referenceSystem.sphericalToCartesian(x), [0.8 0.2 6.4e6], [pi/2 0 b]; ...
                'cartesianToEnu', @(x) referenceSystem.cartesianToEnu(x, [0.8 0.2 100]), [4e6 1e6 4.8e6], [0 0 b]; ...
                'enuToCartesian', @(x) referenceSystem.enuToCartesian(x, [0.8 0.2 100]), [100 200 30], [0 0 1e3]; ...
                'enuToNed', @(x) referenceSystem.enuToNed(x), [100 200 30], [0 0 1e3]; ...
                'nedToEnu', @(x) referenceSystem.nedToEnu(x), [100 200 30], [0 0 -1e3]; ...
                'enuToAzimuthElevation', @(x) referenceSystem.enuToAzimuthElevation(x), [100 200 30], [0 0 1e3]; ...
                'azimuthElevationToEnu', @(x) referenceSystem.azimuthElevationToEnu(x), [0.5 0.3 1e3], [0 pi/2 1e3]; ...
                'geodeticToUtm', @(x) referenceSystem.geodeticToUtm(x), [0.8 0.2 100], [pi/2 0 0]; ...
                'utmToGeodetic', @(x) referenceSystem.utmToGeodetic(x, 33, 1), [5e5 5e6], [5e5 9997964.943]; ...
                'applyHelmert7', @(x) referenceSystem.applyHelmert7(x, helm, 'HelmertConvention', "positionVector", 'ParameterUnits', "itrf"), [4e6 1e6 4.8e6], [0 0 b]; ...
                'applyMolodensky', @(x) referenceSystem.applyMolodensky(x, shift, 'SourceEllipsoid', "Hayford1924"), [0.8 0.2 100], [pi/2 0 0]; ...
                'convertItrf', @(x) referenceSystem.convertItrf(x, "ITRF2014", "ITRF2020", 2020.0), [4e6 1e6 4.8e6], [0 0 b]; ...
                'rotationItrsToEnu', @(x) referenceSystem.rotationItrsToEnu(x), [0.8 0.2 100], [pi/2 0 0]; ...
                'rotationItrsToNed', @(x) referenceSystem.rotationItrsToNed(x), [0.8 0.2 100], [pi/2 0 0]; ...
                'wanderAzimuthRotation', @(x) referenceSystem.wanderAzimuthRotation(x, 0), [0.8 0.2 100], [pi/2 0 0]; ...
                'geoidUndulation', @(x) referenceSystem.geoidUndulation(x, grid), [0.8 0.2 100], [pi/2 0 0]; ...
                'ellipsoidalToOrthometric', @(x) referenceSystem.ellipsoidalToOrthometric(x, 40), [100 200 30], [0 0 0]; ...
                'orthometricToEllipsoidal', @(x) referenceSystem.orthometricToEllipsoidal(x, 40), [100 200 30], [0 0 0]; ...
                'convertCoordinates', @(x) referenceSystem.convertCoordinates(x, "ITRS", "GEODETIC"), [4e6 1e6 4.8e6], [0 0 b]};
            for k = 1:size(fns, 1)
                base = fns{k, 3};
                inputs = { ...
                    'empty0xN', zeros(0, numel(base)); 'empty0x0', []; 'scalar', base(1); ...
                    'row', base; 'column', base.'; 'NaN', [NaN base(2:end)]; ...
                    'Inf', [Inf base(2:end)]; 'single', single(base); 'int32', int32(base); ...
                    'complex0', complex(base, 0); 'complex', base + 1i; ...
                    'logical', true(1, numel(base)); 'pole/axis', fns{k, 4}; ...
                    'origin', zeros(1, numel(base))};
                for m = 1:size(inputs, 1)
                    try
                        y = fns{k, 2}(inputs{m, 2});
                        yn = double(y);
                        line = sprintf('ok size=%s class=%s real=%d nan=%d inf=%d', ...
                            mat2str(size(y)), class(y), isreal(y), any(isnan(yn(:))), ...
                            any(isinf(yn(:))));
                    catch exception
                        line = sprintf('ERROR %s: %s', exception.identifier, ...
                            extractBefore(string(exception.message) + " ", ...
                            min(70, strlength(exception.message) + 1)));
                    end
                    fprintf('PROBE R_coord_robustnessSweep: %-26s %-10s %s\n', ...
                        fns{k, 1}, inputs{m, 1}, line);
                end
            end
        end
    end
end
