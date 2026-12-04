function geodetic = utmToGeodetic(eastingNorthing, zone, hemisphere, options)
%UTMTOGEODETIC Universal Transverse Mercator to geodetic coordinates.
%
%   geodetic = utmToGeodetic(eastingNorthing, zone, hemisphere) converts the
%   Nx2 UTM coordinates back to the Nx2 geodetic coordinates [latitude longitude].
%
%   geodetic = utmToGeodetic(..., 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name              Size          Type     Units  Description
%   ----              ----          ----     -----  -----------
%   eastingNorthing   Nx2           double   m      Column 1 easting, column 2
%                                                   northing, one point per ROW.
%   zone              1x1 or Nx1    double   -      UTM zone number, 1 to 60.
%   hemisphere        1x1 or Nx1    double   -      +1 north, -1 south. It cannot
%                                                   be derived from the northing,
%                                                   because the false northing
%                                                   makes the two hemispheres
%                                                   overlap.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type            Default   Description
%   ----        ----   ----            -------   -----------
%   Ellipsoid   1x1    string|struct   "GRS80"   Name or struct.
%   AngleUnit   1x1    string          "rad"     Unit of the output angles.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type     Units    Description
%   ----       ----   ----     -----    -----------
%   geodetic   Nx2    double   rad|deg  Column 1 geodetic latitude, column 2
%                                       longitude in (-pi, pi] (-180 to 180
%                                       degrees). No height: UTM does not carry
%                                       one, and inventing a zero would be a
%                                       quiet assumption about the datum.
%
% METHOD
%   The inverse Krueger n-series, truncated at n^3 like geodeticToUtm. The two
%   truncated series are not exact inverses of each other, so the pair closes
%   to 7.4e-04 m and not to machine precision; see ACCURACY. The beta
%   coefficients invert the alpha series and the delta series maps the
%   conformal latitude back to the geodetic one.
%
%   A scalar zone or hemisphere applies to every point. The longitude is
%   wrapped to (-pi, pi], so a point east of 180 degrees in zone 60 or west of
%   -180 degrees in zone 1 is returned in range; a longitude already in range
%   is left untouched.
%
%   THE HEMISPHERE IS A REQUIRED ARGUMENT AND IS NOT INFERRED. A northing of
%   5450815 m is a valid coordinate in both hemispheres - in the north it is
%   about 49 degrees N, in the south about 41 degrees S - because the southern
%   grid carries a false northing of 10000000 m. Guessing from the value would
%   be right most of the time and silently wrong near the equator, which is the
%   worst possible behaviour. geodeticToUtm returns the hemisphere as an output
%   for exactly this reason: carry it with the coordinates.
%
% ACCURACY
%   MEASURED: feeding this function a grid computed by the n^6 forward series
%   on GRS80 (Karney 2011, eq. 35) reproduces the geodetic coordinates to
%   7.1e-04 m of ground distance over latitudes -79.5 to 83.5, essentially
%   independent of the offset from the central meridian and worst near -55.5
%   degrees. That is the inverse truncation on its own, and it is by far the
%   LARGER PART of the pair: the forward series contributes 6.2e-05 m. (Before
%   7.1.0 this read 5.9e-04 m and 1.7e-04 m, figures taken against PROJ grid
%   values on WGS84 rather than GRS80.) The full round trip against
%   geodeticToUtm therefore closes to 7.4e-04 m worst case, peaking near +-55
%   degrees latitude, and not at machine precision.
%
%   The dominant term is the delta series that maps the conformal latitude back
%   to the geodetic one. If an extra order is ever wanted, that is the series to
%   extend, and extending it alone would buy most of the available improvement -
%   which is a more useful thing to know than the aggregate figure.
%
%   No range check is made on the easting and northing: values far outside the
%   zone are projected consistently and grow distorted, which is the same
%   behaviour as the forward function and is what a caller forcing a single zone
%   across a boundary needs.
%
% ERRORS
%   referenceSystem:utmToGeodetic:wrongPointSize
%   referenceSystem:utmToGeodetic:zoneOutOfRange
%   referenceSystem:utmToGeodetic:zoneCountMismatch
%   referenceSystem:utmToGeodetic:hemisphereCountMismatch
%   referenceSystem:utmToGeodetic:invalidHemisphere
%   referenceSystem:utmToGeodetic:invalidEllipsoid
%       The Ellipsoid struct lacks a or n, or the value is neither a name nor
%       a struct.
%
% REFERENCES
%   L. Krueger (1912), Konforme Abbildung des Erdellipsoids in der Ebene,
%   Veroeffentlichung des Koeniglich Preussischen Geodaetischen Instituts 52.
%   C. F. F. Karney (2011), Transverse Mercator with an accuracy of a few
%   nanometers, Journal of Geodesy 85, 475-485.
%
% EXAMPLE
%   latLon = referenceSystem.utmToGeodetic([782787.19 5450815.03], 32, 1, ...
%       'AngleUnit', "deg");
%
% KEYWORDS
%   UTM, Transverse Mercator, Krueger, inverse projection, easting, northing,
%   zone, hemisphere
%
% See also GEODETICTOUTM, CARTESIANTOGEODETIC, ELLIPSOIDPARAMETERS.
%
% -------------------------------------------------------------------------
% referenceSystem v7.2
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 07:15 (CEST, UTC+02:00) - session S4, prompt P13
% -------------------------------------------------------------------------

%#codegen

    arguments
        eastingNorthing double {mustBeReal, mustBeFinite}
        zone double {mustBeReal, mustBeFinite}
        hemisphere double {mustBeReal, mustBeFinite}
        options.Ellipsoid = "GRS80"
        options.AngleUnit (1,1) string {mustBeMember(options.AngleUnit, ...
            ["rad", "deg"])} = "rad"
    end

    if ~ismatrix(eastingNorthing) || (size(eastingNorthing, 2) ~= 2 && ...
            ~isempty(eastingNorthing))
        error('referenceSystem:utmToGeodetic:wrongPointSize', ...
            'eastingNorthing must be Nx2, one point per row; it is %s.', ...
            mat2str(size(eastingNorthing)));
    end
    if isempty(eastingNorthing)
        % [] means no points, as 0x2 does; left 0x0 it failed further down
        % with a MATLAB-internal error (R-018, fixed in 7.2.0).
        eastingNorthing = zeros(0, 2);
    end
    nPoint = size(eastingNorthing, 1);

    zone = zone(:);
    if ~isscalar(zone) && numel(zone) ~= nPoint
        error('referenceSystem:utmToGeodetic:zoneCountMismatch', ...
            '%d zones for %d points: supply one zone or one per point.', ...
            numel(zone), nPoint);
    end
    badZone = zone < 1 | zone > 60 | mod(zone, 1) ~= 0;
    if any(badZone)
        bad = find(badZone, 1);
        error('referenceSystem:utmToGeodetic:zoneOutOfRange', ...
            'Zone must be an integer from 1 to 60; entry %d is %g.', ...
            bad, zone(bad));
    end

    hemisphere = hemisphere(:);
    if ~isscalar(hemisphere) && numel(hemisphere) ~= nPoint
        error('referenceSystem:utmToGeodetic:hemisphereCountMismatch', ...
            ['%d hemisphere values for %d points: supply one or one per ', ...
            'point.'], numel(hemisphere), nPoint);
    end
    if any(hemisphere ~= 1 & hemisphere ~= -1)
        error('referenceSystem:utmToGeodetic:invalidHemisphere', ...
            ['hemisphere must be +1 (north) or -1 (south); it cannot be ', ...
            'derived from the northing, because the southern false northing ', ...
            'of 10000000 m makes the two overlap.']);
    end
    if isscalar(hemisphere)
        % One hemisphere for every point. Expanded here because it is used
        % below as a logical index, where a scalar would select point 1 only.
        hemisphere = repmat(hemisphere, nPoint, 1);
    end

    ellipsoid = resolveEllipsoid(options.Ellipsoid, {'a', 'n'}, ...
        "utmToGeodetic");

    n = ellipsoid.n;
    scaleFactor = 0.9996;
    falseEasting = 500000;
    rectifyingRadius = ellipsoid.a/(1 + n)*(1 + n^2/4 + n^4/64);

    % Karney (2011): beta inverts the forward alpha series, delta maps the
    % conformal latitude chi to the geodetic latitude.
    betaCoefficient = [n/2 - 2/3*n^2 + 37/96*n^3, n^2/48 + n^3/15, ...
        17/480*n^3];
    deltaCoefficient = [2*n - 2/3*n^2 - 2*n^3, 7/3*n^2 - 8/5*n^3, 56/15*n^3];

    falseNorthing = zeros(nPoint, 1);
    falseNorthing(hemisphere < 0) = 10000000;

    xi = (eastingNorthing(:, 2) - falseNorthing)/(scaleFactor*rectifyingRadius);
    eta = (eastingNorthing(:, 1) - falseEasting)/(scaleFactor*rectifyingRadius);

    % xi' and eta': the Gauss-Schreiber (spherical transverse Mercator)
    % coordinates.
    xiPrime = xi;
    etaPrime = eta;
    for term = 1:3
        xiPrime = xiPrime - ...
            betaCoefficient(term)*sin(2*term*xi).*cosh(2*term*eta);
        etaPrime = etaPrime - ...
            betaCoefficient(term)*cos(2*term*xi).*sinh(2*term*eta);
    end

    conformalLatitude = asin(sin(xiPrime)./cosh(etaPrime));
    latitude = conformalLatitude;
    for term = 1:3
        latitude = latitude + deltaCoefficient(term)*sin(2*term*conformalLatitude);
    end

    centralMeridian = deg2rad(zone*6 - 183);
    longitude = centralMeridian + atan2(sinh(etaPrime), ...
        cos(xiPrime));

    % Wrap only what left (-pi, pi], so an in-range longitude keeps its bits.
    outOfRange = longitude > pi | longitude <= -pi;
    longitude(outOfRange) = longitude(outOfRange) - ...
        2*pi*ceil((longitude(outOfRange) - pi)/(2*pi));

    if strcmp(options.AngleUnit, "deg")
        latitude = rad2deg(latitude);
        longitude = rad2deg(longitude);
    end
    geodetic = [latitude, longitude];
end
