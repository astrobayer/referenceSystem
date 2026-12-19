function [originCartesian, R] = resolveLocalOrigin(origin, nPoint, options, functionName)
%RESOLVELOCALORIGIN Check a local-frame origin and derive its position and rotation.
%
%   [originCartesian, R] = resolveLocalOrigin(origin, nPoint, options, functionName)
%
%   PACKAGE-PRIVATE. cartesianToEnu and enuToCartesian take the origin once, in
%   a named format, and derive both the Cartesian position and the orientation
%   of the local frame from it. That handling is shared here so that the two
%   directions of a round trip cannot interpret one origin differently. Errors
%   are raised under the public caller's name.
%
% INPUT ARGUMENTS
%   Name           Size         Type     Units      Description
%   ----           ----         ----     -----      -----------
%   origin         1x3 or Nx3   double   see below  [lat lon h], angles in
%                                                   options.AngleUnit and h in
%                                                   metres, when
%                                                   options.OriginFormat is
%                                                   "geodetic"; [X Y Z] in metres
%                                                   when it is "cartesian".
%   nPoint         1x1          double   -          Number of points the origin
%                                                   must pair with.
%   options        1x1          struct   -          The caller's options:
%                                                   .OriginFormat, .Ellipsoid,
%                                                   .AngleUnit.
%   functionName   1x1          string   -          Public caller, for the
%                                                   identifiers.
%
% OUTPUT ARGUMENTS
%   Name              Size         Type     Units  Description
%   ----              ----         ----     -----  -----------
%   originCartesian   1x3 or Nx3   double   m      Origin in earth-fixed Cartesian
%                                                  coordinates, one row per origin.
%   R                 3x3xM        double   -      Rotation from the earth-fixed
%                                                  frame to East-North-Up at each
%                                                  of the M origins (M = 1 or N).
%
% METHOD
%   A geodetic origin is converted to Cartesian with geodeticToCartesian; a
%   Cartesian origin is converted to geodetic with cartesianToGeodetic. The
%   rotation is then rotationItrsToEnu at the geodetic origin, so position and
%   orientation always describe the same point.
%
% ACCURACY
%   That of geodeticToCartesian, cartesianToGeodetic and rotationItrsToEnu; no
%   arithmetic is added here.
%
% ERRORS
%   referenceSystem:<caller>:wrongOriginSize
%   referenceSystem:<caller>:originCountMismatch
%   referenceSystem:<caller>:invalidEllipsoid
%       All three under the caller's name.
%   referenceSystem:geodeticToCartesian:latitudeOutOfRange
%   referenceSystem:cartesianToGeodetic:nearGeocentre
%       From the conversion of a geodetic or a Cartesian origin.
%
% REFERENCES
%   None.
%
% EXAMPLE
%   % Not called directly; see cartesianToEnu.
%
% KEYWORDS
%   ENU, origin, local level, validation, private
%
% See also CARTESIANTOENU, ENUTOCARTESIAN, ROTATIONITRSTOENU.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 10:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    if ~ismatrix(origin) || size(origin, 2) ~= 3
        error(sprintf('referenceSystem:%s:wrongOriginSize', functionName), ...
            'origin must be 1x3 or Nx3; it is %s.', mat2str(size(origin)));
    end
    nOrigin = size(origin, 1);
    if nOrigin ~= 1 && nOrigin ~= nPoint
        error(sprintf('referenceSystem:%s:originCountMismatch', functionName), ...
            '%d origins for %d points: supply one origin or one per point.', ...
            nOrigin, nPoint);
    end

    ellipsoid = resolveEllipsoid(options.Ellipsoid, {'a', 'e2'}, functionName);

    if strcmp(options.OriginFormat, "geodetic")
        originGeodetic = origin;
        originCartesian = referenceSystem.geodeticToCartesian(origin, ...
            'Ellipsoid', ellipsoid, 'AngleUnit', options.AngleUnit);
        angleUnit = options.AngleUnit;
    else
        originCartesian = origin;
        originGeodetic = referenceSystem.cartesianToGeodetic(origin, ...
            'Ellipsoid', ellipsoid);
        angleUnit = "rad";
    end

    R = referenceSystem.rotationItrsToEnu(originGeodetic, ...
        'AngleUnit', angleUnit);
end
