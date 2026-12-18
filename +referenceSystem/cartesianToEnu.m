function enu = cartesianToEnu(cartesian, origin, varargin)
%CARTESIANTOENU Earth-fixed Cartesian to local East-North-Up coordinates.
%
%   enu = cartesianToEnu(cartesian, origin) converts the Nx3 earth-fixed
%   coordinates to the Nx3 local East-North-Up coordinates about the origin.
%
%   enu = cartesianToEnu(cartesian, origin, 'OriginFormat', "cartesian")
%   enu = cartesianToEnu(cartesian, origin, 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name        Size          Type     Units      Description
%   ----        ----          ----     -----      -----------
%   cartesian   Nx3           double   m          Target points, one per ROW.
%   origin      1x3 or Nx3    double   see below  The local frame origin, given
%                                                 ONCE: [lat lon h] when
%                                                 'OriginFormat' is "geodetic",
%                                                 [X Y Z] in metres when it is
%                                                 "cartesian". One row applies to
%                                                 every target; N rows pair with
%                                                 the targets.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name           Size   Type            Default      Description
%   ----           ----   ----            -------      -----------
%   OriginFormat   1x1    string          "geodetic"   "geodetic" or "cartesian".
%   Ellipsoid      1x1    string|struct   "GRS80"      Name or struct.
%   AngleUnit      1x1    string          "rad"        Unit of the geodetic
%                                                      origin angles; unused
%                                                      for a "cartesian"
%                                                      origin.
%
% OUTPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   enu    Nx3    double   m      One point per row: East, North, Up relative to
%                                 the origin.
%
% METHOD
%   The earth-fixed frame is the ITRS, commonly called ECEF, realized by the
%   ITRF the input belongs to; the inertial GCRS, commonly called ECI, is not
%   involved. Both target and origin must be in the SAME realization - use
%   convertItrf first if they are not, since a realization change is up to a
%   few centimetres and this function has no way to notice one.
%
%   enu = R*(x - x0), with R from rotationItrsToEnu at the origin's geodetic
%   latitude and longitude.
%
%   THE ORIGIN IS SUPPLIED ONCE. Taking it twice - as a Cartesian X0, Y0, Z0 and
%   again as a latitude and longitude - leaves nothing to check that the two
%   describe the same point. A caller who supplied a geocentric latitude
%   alongside a correct Cartesian origin would silently get a frame tilted by
%   up to 11.5 arcminutes, which puts 0.33 percent of the range into the wrong
%   component and cannot be detected downstream. Here the position and the
%   orientation are both derived from one argument, so they cannot disagree.
%
%   THE FORMAT IS NAMED, NEVER GUESSED. A 1x3 origin could be either a geodetic
%   triple or a Cartesian one, and nothing in the numbers says which. The
%   default is "geodetic", which is what a station description usually is, and
%   a Cartesian triple passed under it fails immediately on the latitude range
%   check rather than producing plausible numbers - the guard is the reason the
%   default is safe.
%
% ACCURACY
%   Exact to machine precision given the origin. Round trip through
%   enuToCartesian reproduces the target to 3.7e-10 m at a range of 100 km and
%   to 1.9e-09 m at 10000 km, the error being the differencing of two large
%   Cartesian coordinates rather than the rotation.
%
%   The differencing is done before the rotation, deliberately: rotating first
%   and differencing after would subtract two numbers of order 6.4e6 m in the
%   rotated frame and lose about six digits of a short baseline.
%
% ERRORS
%   referenceSystem:cartesianToEnu:wrongPointSize
%   referenceSystem:cartesianToEnu:wrongOriginSize
%   referenceSystem:cartesianToEnu:originCountMismatch
%   referenceSystem:geodeticToCartesian:latitudeOutOfRange
%       Raised on this function's behalf when a "geodetic" origin has a
%       latitude outside [-pi/2, pi/2], which is what a Cartesian triple
%       passed under the default OriginFormat looks like.
%   referenceSystem:cartesianToGeodetic:nearGeocentre
%       Raised on this function's behalf for a "cartesian" origin inside the
%       region about 85 km across around the geocentre.
%   referenceSystem:cartesianToEnu:invalidEllipsoid
%       Raised by the shared ellipsoid check: the Ellipsoid struct lacks a
%       field this function reads (a, e2), a shape field is not a finite
%       real scalar in range (a, b > 0; f, e2, n in [0, 1); ep2 >= 0), or
%       the value is neither a name nor a struct.
%   MATLAB:validators:mustBeMember
%       Raised on this function's behalf by ellipsoidParameters for an
%       ellipsoid name it does not support.
%
% REFERENCES
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 4.1.
%
% EXAMPLE
%   xyz = referenceSystem.geodeticToCartesian([50.0 13.5 1200], ...
%       'AngleUnit', "deg");
%   enu = referenceSystem.cartesianToEnu(xyz, [49.145 12.878 665], ...
%       'AngleUnit', "deg");
%   xyz0 = referenceSystem.geodeticToCartesian([49.145 12.878 665], ...
%       'AngleUnit', "deg");
%   enu = referenceSystem.cartesianToEnu(xyz, xyz0, 'OriginFormat', "cartesian");
%
% KEYWORDS
%   ENU, East North Up, topocentric, local level, ECEF, ECI, ITRS, GCRS,
%   baseline
%
% See also ENUTOCARTESIAN, ROTATIONITRSTOENU, ENUTOAZIMUTHELEVATION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 05:05 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        cartesian double {mustBeReal, mustBeFinite}
        origin double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "cartesianToEnu", ["Ellipsoid"], varargin);
    data = dataArguments(dataPairs{:});
    for name = string(fieldnames(data))'
        options.(name) = data.(name);
    end
    cartesian = checkPointArray(cartesian, 3, 'cartesian', ...
        'one point per row as [X Y Z]', 'cartesianToEnu');
    nPoint = size(cartesian, 1);
    nOrigin = size(origin, 1);
    [originCartesian, R] = resolveLocalOrigin(origin, nPoint, options, ...
        "cartesianToEnu");
    delta = cartesian - originCartesian;

    if nOrigin == 1
        enu = delta*R.';
    else
        rotated = pagemtimes(R, reshape(delta.', 3, 1, nPoint));
        enu = reshape(rotated, 3, nPoint).';
    end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ellipsoid = "GRS80"
end
end
