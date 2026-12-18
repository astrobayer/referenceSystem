function cartesian = enuToCartesian(enu, origin, varargin)
%ENUTOCARTESIAN Local East-North-Up to earth-fixed Cartesian coordinates.
%
%   cartesian = enuToCartesian(enu, origin) converts the Nx3 local East-North-Up
%   coordinates about the origin to the Nx3 earth-fixed coordinates.
%
%   cartesian = enuToCartesian(enu, origin, 'OriginFormat', "cartesian")
%
% INPUT ARGUMENTS
%   Name     Size          Type     Units      Description
%   ----     ----          ----     -----      -----------
%   enu      Nx3           double   m          East, North, Up, one point per ROW.
%   origin   1x3 or Nx3    double   see below  The local frame origin, given ONCE,
%                                              in the format named by
%                                              'OriginFormat'.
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
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   cartesian   Nx3    double   m      One point per row: X, Y, Z.
%
% METHOD
%   The earth-fixed frame is the ITRS, commonly called ECEF; the inertial GCRS,
%   commonly called ECI, is not involved.
%
%   x = x0 + R'*enu, the exact inverse of cartesianToEnu: R is orthogonal, so
%   its transpose is its inverse and nothing is solved. The origin is supplied
%   once and in a named format, for the reasons given in cartesianToEnu; the
%   two functions call the same private origin handling, so that a round trip
%   cannot interpret one origin in two ways.
%
% ACCURACY
%   Exact to machine precision. Round trip through cartesianToEnu reproduces the
%   local vector to 3.7e-10 m at 100 km and 1.9e-09 m at 10000 km, limited by
%   the Cartesian differencing rather than by the rotation.
%
% ERRORS
%   referenceSystem:enuToCartesian:wrongPointSize
%   referenceSystem:enuToCartesian:wrongOriginSize
%   referenceSystem:enuToCartesian:originCountMismatch
%   referenceSystem:geodeticToCartesian:latitudeOutOfRange
%       Raised on this function's behalf when a "geodetic" origin has a
%       latitude outside [-pi/2, pi/2], which is what a Cartesian triple
%       passed under the default OriginFormat looks like.
%   referenceSystem:cartesianToGeodetic:nearGeocentre
%       Raised on this function's behalf for a "cartesian" origin inside the
%       region about 85 km across around the geocentre.
%   referenceSystem:enuToCartesian:invalidEllipsoid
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
%   enu = [44606.56 95294.77 -333.11];
%   xyz = referenceSystem.enuToCartesian(enu, [49.145 12.878 665], ...
%       'AngleUnit', "deg");
%
% KEYWORDS
%   ENU, East North Up, topocentric, local level, ECEF, ECI, ITRS, GCRS
%
% See also CARTESIANTOENU, ROTATIONITRSTOENU, AZIMUTHELEVATIONTOENU.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 05:10 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        enu double {mustBeReal, mustBeFinite}
        origin double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "enuToCartesian", ["Ellipsoid"], varargin);
    data = dataArguments(dataPairs{:});
    for name = string(fieldnames(data))'
        options.(name) = data.(name);
    end
    enu = checkPointArray(enu, 3, 'enu', ...
        'one point per row as [east north up]', 'enuToCartesian');
    nPoint = size(enu, 1);
    nOrigin = size(origin, 1);
    [originCartesian, R] = resolveLocalOrigin(origin, nPoint, options, ...
        "enuToCartesian");

    if nOrigin == 1
        cartesian = originCartesian + enu*R;
    else
        rotated = pagemtimes(pagetranspose(R), reshape(enu.', 3, 1, nPoint));
        cartesian = originCartesian + reshape(rotated, 3, nPoint).';
    end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ellipsoid = "GRS80"
end
end
