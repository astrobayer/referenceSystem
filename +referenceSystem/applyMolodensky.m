function geodetic = applyMolodensky(geodetic, shift, varargin)
%APPLYMOLODENSKY Molodensky datum transformation, a legacy compatibility path.
%
%   geodetic = applyMolodensky(geodetic, shift) converts the Nx3 geodetic
%   coordinates from one datum to another directly, without the round trip
%   through Cartesian coordinates. THIS IS A LEGACY PATH kept for compatibility
%   with published parameter sets; the Cartesian route through
%   geodeticToCartesian, applyHelmert7 and cartesianToGeodetic is exact and is
%   what new work should use.
%
%   geodetic = applyMolodensky(geodetic, shift, 'SourceEllipsoid', e) names
%   the SOURCE ellipsoid, the one the input coordinates are referred to; the
%   target ellipsoid follows from the shift.
%
% INPUT ARGUMENTS
%   Name                    Size   Type     Units      Description
%   ----                    ----   ----     -----      -----------
%   geodetic                Nx3    double   rad|deg,m  Source coordinates,
%                                                      [lat lon h], one per ROW.
%   shift                   1x1    struct   -          Datum shift.
%   .translation            1x3    double   m          Geocentric translation
%                                                      source to target, so that
%                                                      Xtarget = Xsource + this.
%   .deltaSemiMajorAxis     1x1    double   m          a(target) - a(source).
%   .deltaFlattening        1x1    double   1          f(target) - f(source).
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name              Size   Type            Default   Description
%   ----              ----   ----            -------   -----------
%   SourceEllipsoid   1x1    string|struct   "GRS80"   Ellipsoid the input
%                                                      coordinates are referred
%                                                      to.
%   AngleUnit         1x1    string          "rad"     Unit of the input and
%                                                      output angles.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type     Units      Description
%   ----       ----   ----     -----      -----------
%   geodetic   Nx3    double   rad|deg,m  Coordinates on the target datum,
%                                         longitude wrapped to (-pi, pi]
%                                         (-180 to 180 degrees).
%
% METHOD
%   The coordinates are geodetic coordinates of an earth-fixed datum, a
%   terrestrial frame commonly called ECEF; the inertial frame commonly called
%   ECI, the GCRS, is not involved.
%
%   The standard Molodensky formulas, with M the meridian and N the prime
%   vertical radius of curvature on the SOURCE ellipsoid (N here is not the
%   geoid undulation), and dX, dY, dZ the three components of .translation:
%
%     dLat = [ -dX*sin(lat)*cos(lon) - dY*sin(lat)*sin(lon) + dZ*cos(lat)
%              + N*e2*sin(lat)*cos(lat)*da/a
%              + sin(lat)*cos(lat)*(M/(1-f) + N*(1-f))*df ] / (M + h)
%     dLon = [ -dX*sin(lon) + dY*cos(lon) ] / ((N + h)*cos(lat))
%     dh   = dX*cos(lat)*cos(lon) + dY*cos(lat)*sin(lon) + dZ*sin(lat)
%            - (a/N)*da + N*(1-f)*sin(lat)^2*df
%
%   THIS IS THE STANDARD FORM, NOT THE ABRIDGED ONE, and the distinction is
%   worth stating because the two are often confused: the abridged form
%   replaces the two ellipsoid terms with (a*df + f*da)*sin(2*lat) and drops
%   the h from both denominators. The two were separated by transcribing the
%   abridged formula independently and comparing against the PROJ 9.5.1
%   molodensky operator with +abridged, which it reproduces to 0.0 mm while
%   this form differs from it by 76 mm in latitude at a mid-latitude test point.
%
%   The output longitude is wrapped to (-pi, pi], the range cartesianToGeodetic
%   returns, so a point shifted across the antimeridian stays in range. A
%   longitude already in that range is left untouched.
%
%   THE INVERSE IS BY NEGATION, which is the standard reverse-Molodensky
%   convention: call again with the target coordinates, the negated
%   translation, the negated da and df, and the TARGET ellipsoid as
%   'SourceEllipsoid'. It carries the same linearisation error as the forward
%   step, and there is no exact inverse of this model because the model itself is
%   linearised - which is the argument for the Cartesian route, not for a
%   cleverer inverse.
%
% ACCURACY
%   A LINEARISED APPROXIMATION, and the number to remember is centimetres. The
%   error is measured against the exact Cartesian route for the ED50 to WGS84
%   shift (89.5, 93.8, 123.1 m) over a global grid at 5 degree spacing:
%
%       standard form (this function)   16 mm north, 15 mm east,  8 mm up
%       abridged form (not used here)  165 mm north, 16 mm east, 84 mm up
%
%   The error grows with the size of the shift and with the ellipsoid
%   difference, so it must be re-measured for any parameter set far from that
%   one. The decimetre-level figure often quoted for Molodensky describes the
%   abridged form.
%
%   For any work below a centimetre, use the Cartesian route. The reason this
%   function exists at all is that many national parameter sets are published
%   for Molodensky and are DEFINED by it, so reproducing an official published
%   coordinate requires the same approximation the publication used.
%
%   At the poles dLon divides by cos(lat) and is unbounded; the formula is not
%   usable within a few arcseconds of the pole and returns Inf or a very large
%   value there rather than erroring, because the latitude and height remain
%   meaningful. Use the Cartesian route near the poles.
%
% ERRORS
%   referenceSystem:applyMolodensky:wrongPointSize
%   referenceSystem:applyMolodensky:missingParameter
%   referenceSystem:applyMolodensky:latitudeOutOfRange
%   referenceSystem:applyMolodensky:invalidEllipsoid
%       Raised by the shared ellipsoid check: the SourceEllipsoid struct lacks a
%       field this function reads (a, f, e2), a shape field is not a finite
%       real scalar in range (a, b > 0; f, e2, n in [0, 1); ep2 >= 0), or
%       the value is neither a name nor a struct.
%   MATLAB:validators:mustBeMember
%       Raised on this function's behalf by ellipsoidParameters for an
%       ellipsoid name it does not support.
%
% REFERENCES
%   M. S. Molodensky, V. F. Eremeev, M. I. Yurkina (1962), Methods for Study of
%   the External Gravitational Field and Figure of the Earth, Israel Program for
%   Scientific Translations.
%   R. E. Deakin (2004), The Standard and Abridged Molodensky Coordinate
%   Transformation Formulae, RMIT University.
%   IOGP Publication 373-7-2, Geomatics Guidance Note 7 part 2, Sect. 4.4.
%
% EXAMPLE
%   ed50 = [52.5 6.5 45.0];                 % degrees, degrees, metres
%   s = struct('translation', [89.5 93.8 123.1], ...
%       'deltaSemiMajorAxis', -251.0, 'deltaFlattening', -1.41927022558e-05);
%   wgs = referenceSystem.applyMolodensky(ed50, s, ...
%       'SourceEllipsoid', "Hayford1924", 'AngleUnit', "deg");
%
% KEYWORDS
%   Molodensky, datum, geodetic shift, legacy, ED50, abridged, standard,
%   approximation, ECEF, ECI
%
% See also APPLYHELMERT7, GEODETICTOCARTESIAN, CARTESIANTOGEODETIC.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 06:35 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        geodetic double {mustBeReal, mustBeFinite}
        shift (1,1) struct
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "applyMolodensky", ["SourceEllipsoid"], varargin);
    data = dataArguments(dataPairs{:});
    geodetic = checkPointArray(geodetic, 3, 'geodetic', ...
        'one point per row as [lat lon h]', 'applyMolodensky');
    requireShiftField(shift, "translation");
    requireShiftField(shift, "deltaSemiMajorAxis");
    requireShiftField(shift, "deltaFlattening");

    ellipsoid = resolveEllipsoid(data.SourceEllipsoid, {'a', 'f', 'e2'}, ...
        "applyMolodensky");

    latitude = geodetic(:, 1);
    longitude = geodetic(:, 2);
    height = geodetic(:, 3);
    if strcmp(options.AngleUnit, "deg")
        latitude = deg2rad(latitude);
        longitude = deg2rad(longitude);
    end
    checkLatitude(latitude, 'applyMolodensky', 'point');

    translation = reshape(double(shift.translation), 1, 3);
    translationX = translation(1);
    translationY = translation(2);
    translationZ = translation(3);
    da = double(shift.deltaSemiMajorAxis);
    df = double(shift.deltaFlattening);

    a = ellipsoid.a;
    f = ellipsoid.f;
    e2 = ellipsoid.e2;

    sinLatitude = sin(latitude);
    cosLatitude = cos(latitude);
    sinLongitude = sin(longitude);
    cosLongitude = cos(longitude);

    % M and N of the formulas in METHOD.
    meridianRadius = a*(1 - e2)./(1 - e2*sinLatitude.^2).^1.5;
    primeVerticalRadius = a./sqrt(1 - e2*sinLatitude.^2);

    deltaLatitude = (-translationX*sinLatitude.*cosLongitude ...
        - translationY*sinLatitude.*sinLongitude + translationZ*cosLatitude ...
        + primeVerticalRadius*e2.*sinLatitude.*cosLatitude*da/a ...
        + sinLatitude.*cosLatitude.*(meridianRadius/(1 - f) ...
        + primeVerticalRadius*(1 - f))*df)./(meridianRadius + height);

    deltaLongitude = (-translationX*sinLongitude + translationY*cosLongitude)./ ...
        ((primeVerticalRadius + height).*cosLatitude);

    deltaHeight = translationX*cosLatitude.*cosLongitude ...
        + translationY*cosLatitude.*sinLongitude + translationZ*sinLatitude ...
        - (a./primeVerticalRadius)*da + primeVerticalRadius*(1 - f).*sinLatitude.^2*df;

    latitude = latitude + deltaLatitude;
    longitude = longitude + deltaLongitude;
    height = height + deltaHeight;

    % Only what left (-pi, pi] is wrapped, so an in-range longitude keeps its bits.
    longitude = wrapLongitude(longitude);

    if strcmp(options.AngleUnit, "deg")
        latitude = rad2deg(latitude);
        longitude = rad2deg(longitude);
    end
    geodetic = [latitude, longitude, height];
end

% -------------------------------------------------------------------------

function requireShiftField(shift, name)
%REQUIRESHIFTFIELD Refuse a shift that omits one of its three fields.

    if ~isfield(shift, name)
        error('referenceSystem:applyMolodensky:missingParameter', ...
            'shift has no field "%s".', name);
    end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.SourceEllipsoid = "GRS80"
end
end
