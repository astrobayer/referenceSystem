function geodetic = cartesianToGeodetic(cartesian, varargin)
%CARTESIANTOGEODETIC Cartesian coordinates to ellipsoidal geodetic coordinates.
%
%   geodetic = cartesianToGeodetic(cartesian) converts the Nx3 Cartesian
%   coordinates [X Y Z] to the Nx3 geodetic coordinates
%   [latitude longitude height] on the same earth-fixed frame.
%
%   geodetic = cartesianToGeodetic(cartesian, 'Ellipsoid', "WGS84")
%   geodetic = cartesianToGeodetic(cartesian, 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   cartesian   Nx3    double   m      One point per ROW: X, Y, Z. A 3x3 array
%                                      is three points.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type            Default   Description
%   ----        ----   ----            -------   -----------
%   Ellipsoid   1x1    string|struct   "GRS80"   Name or ellipsoidParameters
%                                                 struct.
%   AngleUnit   1x1    string          "rad"     Unit of the output angles.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type     Units      Description
%   ----       ----   ----     -----      -----------
%   geodetic   Nx3    double   rad|deg,m  Column 1 geodetic latitude in
%                                          [-pi/2, pi/2], column 2 longitude in
%                                          (-pi, pi], column 3 ellipsoidal
%                                          height in metres.
%
% METHOD
%   Frame-agnostic like geodeticToCartesian: the earth-fixed frame commonly
%   called ECEF is the ITRS, realized by an ITRF; the inertial frame commonly
%   called ECI is the GCRS and is not involved.
%
%   Vermeille's closed form (2002), which solves the quartic exactly rather than
%   iterating. It is best in class for this problem: non-iterative, so the cost
%   is fixed and there is no convergence criterion to tune, and accurate at the
%   poles, on the equator and at large negative and positive heights, where the
%   classical Bowring and Hedgehog iterations degrade.
%
%       p = (X^2 + Y^2)/a^2                q = (1 - e2)*Z^2/a^2
%       r = (p + q - e2^2)/6               s = e2^2*p*q/(4*r^3)
%       t = cbrt(1 + s + sqrt(s*(2 + s)))  u = r*(1 + t + 1/t)
%       v = sqrt(u^2 + e2^2*q)             w = e2*(u + v - q)/(2*v)
%       k = sqrt(u + v + w^2) - w          D = k*sqrt(X^2 + Y^2)/(k + e2)
%       lat = 2*atan2(Z, D + sqrt(D^2 + Z^2))
%       lon = atan2(Y, X)
%       h   = (k + e2 - 1)/k*sqrt(D^2 + Z^2)
%
%   TWO DEGENERACIES, BOTH HANDLED EXPLICITLY RATHER THAN LEFT TO NaN.
%
%   On the rotation axis, X = Y = 0, the longitude is not defined by the
%   geometry. It is returned as exactly 0 - the value atan2(0, 0) gives - and
%   the latitude and height are exact, so the point round trips. This is the
%   documented convention, not an accident of the formula.
%
%   Near the geocentre the formulation fails rather than degrades: r becomes
%   negative and s*(2 + s) becomes negative, so the square root would be
%   complex. The region is the interior of a surface about 85 km across
%   (|X| below a*e2, about 43 km, in the equatorial plane), which contains no
%   point any geodetic or orbital calculation can produce. The condition is
%   tested and raises nearGeocentre naming the offending row, because
%   returning a complex or NaN latitude there would propagate silently.
%
%   Row layout as geodeticToCartesian: one point per row, Nx3.
%
% ACCURACY
%   Exact to a few units in the last place. Round trip against
%   geodeticToCartesian over latitudes -90 to 90 degrees and heights from
%   -10 km to 40000 km, measured on the CI runner (MATLAB R2026a, 2026-12-03):
%   latitude and longitude to 4.4e-16 rad (0.7 mm at the surface would be
%   1.1e-10 rad, so this is five orders inside it) and height to 2.2e-8 m,
%   the worst at 40000 km, where 2.2e-8 m is about 0.5 ulp of the 4.6e7 m
%   radius. The algorithm itself agrees with a quad-precision evaluation to
%   3.1e-16 rad; the rest is the rounding of the Cartesian input. Figures
%   quoted before 7.1.0 (1.1e-16 rad, 4.1e-10 m) were not reproducible.
%
%   At the exact pole the height is exact and the latitude is exactly pi/2. At
%   a height of -6000 km, well inside the ellipsoid but outside the degenerate
%   region, the round trip holds to 3.7e-9 m.
%
% ERRORS
%   referenceSystem:cartesianToGeodetic:wrongPointSize
%   referenceSystem:cartesianToGeodetic:nearGeocentre
%   referenceSystem:cartesianToGeodetic:invalidEllipsoid
%       Raised by the shared ellipsoid check: the Ellipsoid struct lacks a
%       field this function reads (a, e2), a shape field is not a finite
%       real scalar in range (a, b > 0; f, e2, n in [0, 1); ep2 >= 0), or
%       the value is neither a name nor a struct.
%   MATLAB:validators:mustBeMember
%       Raised on this function's behalf by ellipsoidParameters for an
%       ellipsoid name it does not support.
%
% REFERENCES
%   H. Vermeille (2002), Direct transformation from geocentric coordinates to
%   geodetic coordinates, Journal of Geodesy 76, 451-454.
%   H. Vermeille (2011), An analytical method to transform geocentric into
%   geodetic coordinates, Journal of Geodesy 85, 105-117.
%
% EXAMPLE
%   xyz = [4075532.477 931770.219 4801623.421];
%   llh = referenceSystem.cartesianToGeodetic(xyz, 'AngleUnit', "deg");
%
% KEYWORDS
%   cartesian, geodetic, ECEF, ECI, ITRS, Vermeille, closed form, latitude,
%   height, pole, degeneracy
%
% See also GEODETICTOCARTESIAN, CARTESIANTOSPHERICAL, ELLIPSOIDPARAMETERS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 04:35 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        cartesian double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "cartesianToGeodetic", ["Ellipsoid"], varargin);
    data = dataArguments(dataPairs{:});
    cartesian = checkPointArray(cartesian, 3, 'cartesian', ...
        'one point per row as [X Y Z]', 'cartesianToGeodetic');

    ellipsoid = resolveEllipsoid(data.Ellipsoid, {'a', 'e2'}, ...
        "cartesianToGeodetic");
    a = ellipsoid.a;
    e2 = ellipsoid.e2;

    X = cartesian(:, 1);
    Y = cartesian(:, 2);
    Z = cartesian(:, 3);

    equatorialSquared = X.^2 + Y.^2;
    p = equatorialSquared/a^2;
    q = (1 - e2)/a^2*Z.^2;
    r = (p + q - e2^2)/6;
    s = e2^2*p.*q./(4*r.^3);

    degenerate = ~(r > 0) | ~(s.*(2 + s) >= 0);
    if any(degenerate)
        bad = find(degenerate, 1);
        error('referenceSystem:cartesianToGeodetic:nearGeocentre', ...
            ['Point %d at radius %.3e m lies inside the region about %.0f km ', ...
            'across in which the Vermeille formulation is not real. No ', ...
            'geodetic or orbital point lies there; check the units and the ', ...
            'frame of the input.'], bad, ...
            sqrt(equatorialSquared(bad) + Z(bad)^2), 2*a*e2/1e3);
    end

    t = nthroot(1 + s + sqrt(s.*(2 + s)), 3);
    u = r.*(1 + t + 1./t);
    v = sqrt(u.^2 + e2^2*q);
    w = e2*(u + v - q)./(2*v);
    k = sqrt(u + v + w.^2) - w;

    D = k.*sqrt(equatorialSquared)./(k + e2);
    hypotenuse = sqrt(D.^2 + Z.^2);

    latitude = 2*atan2(Z, D + hypotenuse);
    longitude = atan2(Y, X);
    height = (k + e2 - 1)./k.*hypotenuse;

    if strcmp(options.AngleUnit, "deg")
        latitude = rad2deg(latitude);
        longitude = rad2deg(longitude);
    end
    geodetic = [latitude, longitude, height];
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ellipsoid = "GRS80"
end
end
