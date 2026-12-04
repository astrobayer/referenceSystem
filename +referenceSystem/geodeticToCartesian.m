function cartesian = geodeticToCartesian(geodetic, options)
%GEODETICTOCARTESIAN Ellipsoidal geodetic coordinates to Cartesian coordinates.
%
%   cartesian = geodeticToCartesian(geodetic) converts the Nx3 geodetic
%   coordinates [latitude longitude height] to the Nx3 Cartesian coordinates
%   [X Y Z] on the same earth-fixed frame.
%
%   cartesian = geodeticToCartesian(geodetic, 'Ellipsoid', "WGS84")
%   cartesian = geodeticToCartesian(geodetic, 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name       Size   Type     Units      Description
%   ----       ----   ----     -----      -----------
%   geodetic   Nx3    double   rad|deg,m  One point per ROW: column 1 geodetic
%                                          latitude, column 2 longitude, column 3
%                                          ellipsoidal height. Height is metres
%                                          whatever 'AngleUnit' says.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type            Default   Description
%   ----        ----   ----            -------   -----------
%   Ellipsoid   1x1    string|struct   "GRS80"   Ellipsoid name accepted by
%                                                 ellipsoidParameters, or the
%                                                 struct it returns.
%   AngleUnit   1x1    string          "rad"     "rad" or "deg" for columns 1-2.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   cartesian   Nx3    double   m      One point per row: X, Y, Z.
%
% METHOD
%   THIS FUNCTION IS FRAME-AGNOSTIC BY DESIGN. The terrestrial frame commonly
%   called ECEF is the ITRS, realized by an ITRF; the inertial frame commonly
%   called ECI is the GCRS. The relation below holds in any earth-fixed frame
%   given an ellipsoid, so the function is named by coordinate representation
%   and not by frame: it is the same arithmetic whether the Cartesian triple is
%   in ITRF2020, in ITRF2014 or in a local realization, and a name such as
%   ecef2geod would imply a frame commitment this function does not make.
%   Changing between ITRF realizations is convertItrf, and ITRS to GCRS is
%   rotationItrsToGcrs.
%
%   The exact closed form, with N here the radius of curvature in the prime
%   vertical (not the geoid undulation N of geoidUndulation):
%
%       N = a/sqrt(1 - e2*sin(lat)^2)
%       X = (N + h)*cos(lat)*cos(lon)
%       Y = (N + h)*cos(lat)*sin(lon)
%       Z = (N*(1 - e2) + h)*sin(lat)
%
%   ONE POINT PER ROW, NOT PER COLUMN. The coordinate functions (this one,
%   cartesianToEnu, convertItrf and their partners) take Nx3 arrays, one row
%   per station, which is how geodetic tables are written; rotations are
%   3x3xN and applyRotation takes 3xN, one column per epoch, which is how
%   rotations page-multiply. The boundary between the two is a transpose:
%   pass cartesian.' to applyRotation and transpose its result back. A 3x3
%   input is read as THREE POINTS, never as one transposed triple - the
%   ambiguity of a square array is resolved by the documented rule and never
%   by inspection.
%
%   THE DEFAULT ELLIPSOID IS GRS80, not WGS84. GRS80 is the ellipsoid of the
%   ITRS and of every ITRF product this toolbox reads (IERS Conventions 2010,
%   Table 1.2). The two share a and differ in flattening; see ACCURACY for what
%   that costs. State the ellipsoid explicitly for any work below the
%   millimetre.
%
% ACCURACY
%   Exact to machine precision: a few correctly rounded operations, no
%   iteration, no series. Measured against PROJ 9.5.1 for a station at 49.14 N,
%   12.88 E, 665 m on GRS80 the three components agree to 0.0e+00 m, that is
%   bit for bit.
%
%   The round trip through cartesianToGeodetic returns the height to 4.0e-10 m
%   and the latitude to 0.0e+00 rad at that station; see cartesianToGeodetic
%   for the behaviour at the poles and near the geocentre.
%
%   GRS80 AGAINST WGS84 for the same geodetic triple: 3.8e-05 m in X, 8.8e-06 m
%   in Y and 1.1e-04 m in Z at that station, and 1.05e-04 m in Z at the pole.
%   That is above the sub-millimetre level this toolbox targets, so the
%   ellipsoid is a choice and not a detail.
%
% ERRORS
%   referenceSystem:geodeticToCartesian:wrongPointSize
%   referenceSystem:geodeticToCartesian:latitudeOutOfRange
%   referenceSystem:geodeticToCartesian:invalidEllipsoid
%       The Ellipsoid struct lacks a or e2, or the value is neither a name
%       nor a struct.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Table 1.2.
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 4.1.
%
% EXAMPLE
%   xyz = referenceSystem.geodeticToCartesian([49.144969 12.877940 665], ...
%       'AngleUnit', "deg");
%   latLonH = [deg2rad([49.144969 12.877940]), 665];     % rad, rad, m
%   xyz = referenceSystem.geodeticToCartesian(latLonH, 'Ellipsoid', "WGS84");
%
% KEYWORDS
%   geodetic, cartesian, ECEF, ECI, ITRS, ellipsoid, latitude, longitude,
%   height, prime vertical
%
% See also CARTESIANTOGEODETIC, ELLIPSOIDPARAMETERS, CARTESIANTOENU.
%
% -------------------------------------------------------------------------
% referenceSystem v7.3
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 04:20 (CEST, UTC+02:00) - session S4, prompt P12
% -------------------------------------------------------------------------

%#codegen

    arguments
        geodetic double {mustBeReal, mustBeFinite}
        options.Ellipsoid = "GRS80"
        options.AngleUnit (1,1) string {mustBeMember(options.AngleUnit, ...
            ["rad", "deg"])} = "rad"
    end

    if ~ismatrix(geodetic) || (size(geodetic, 2) ~= 3 && ~isempty(geodetic))
        error('referenceSystem:geodeticToCartesian:wrongPointSize', ...
            ['geodetic must be Nx3, one point per row as [lat lon h]; it is ', ...
            '%s. A 3x3 array is three points, not one transposed triple.'], ...
            mat2str(size(geodetic)));
    end
    if isempty(geodetic)
        % [] means no points, as 0x3 does; left 0x0 it failed further down
        % with a MATLAB-internal error (R-018, fixed in 7.2.0).
        geodetic = zeros(0, 3);
    end

    ellipsoid = resolveEllipsoid(options.Ellipsoid, {'a', 'e2'}, ...
        "geodeticToCartesian");

    latitude = geodetic(:, 1);
    longitude = geodetic(:, 2);
    height = geodetic(:, 3);
    if strcmp(options.AngleUnit, "deg")
        latitude = deg2rad(latitude);
        longitude = deg2rad(longitude);
    end

    if any(abs(latitude) > pi/2 + 1e-12)
        bad = find(abs(latitude) > pi/2 + 1e-12, 1);
        error('referenceSystem:geodeticToCartesian:latitudeOutOfRange', ...
            ['Latitude of point %d is %.6g rad, outside [-pi/2, pi/2]. A ', ...
            'Cartesian triple passed in as geodetic looks exactly like ', ...
            'this.'], bad, latitude(bad));
    end

    sinLatitude = sin(latitude);
    cosLatitude = cos(latitude);
    primeVertical = ellipsoid.a./sqrt(1 - ellipsoid.e2*sinLatitude.^2);

    cartesian = [(primeVertical + height).*cosLatitude.*cos(longitude), ...
        (primeVertical + height).*cosLatitude.*sin(longitude), ...
        (primeVertical*(1 - ellipsoid.e2) + height).*sinLatitude];
end
