function azimuthElevationRange = enuToAzimuthElevation(enu, varargin)
%ENUTOAZIMUTHELEVATION Local East-North-Up to azimuth, elevation and range.
%
%   azimuthElevationRange = enuToAzimuthElevation(enu) converts the Nx3 local
%   East-North-Up coordinates to the Nx3 polar coordinates
%   [azimuth elevation range]. The range is the THIRD COLUMN of the one output.
%
%   azimuthElevationRange = enuToAzimuthElevation(enu, 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   enu    Nx3    double   m      East, North, Up, one point per ROW.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type     Default   Description
%   ----        ----   ----     -------   -----------
%   AngleUnit   1x1    string   "rad"     Unit of the output angles.
%
% OUTPUT ARGUMENTS
%   Name                    Size   Type     Units      Description
%   ----                    ----   ----     -----      -----------
%   azimuthElevationRange   Nx3    double   rad|deg,m  Column 1 azimuth in
%                                                      [0, 2*pi), measured
%                                                      CLOCKWISE FROM NORTH;
%                                                      column 2 elevation above
%                                                      the local horizon in
%                                                      [-pi/2, pi/2]; column 3
%                                                      slant range in metres.
%
% METHOD
%       range     = sqrt(e^2 + n^2 + u^2)
%       azimuth   = mod(atan2(e, n), 2*pi), with 2*pi itself mapped to 0
%       elevation = atan2(u, hypot(e, n))
%
%   with e, n, u the three columns of enu.
%
%   THE ARGUMENT ORDER atan2(e, n) IS THE POINT OF THE FUNCTION. Azimuth runs
%   clockwise from North, which is the opposite sense and a different zero from
%   the mathematical atan2(y, x); writing atan2(n, e) instead gives an angle
%   that is still in range, still smooth and wrong by the reflection
%   azimuth -> pi/2 - azimuth. Nothing downstream can detect it. The convention
%   here is the geodetic and surveying one: North 0, East pi/2, South pi,
%   West 3*pi/2.
%
%   Elevation is the angle above the local horizon, not the zenith distance;
%   zenith distance is pi/2 minus this.
%
% ACCURACY
%   Exact to machine precision. Round trip through azimuthElevationToEnu
%   reproduces the local vector to 1e-15 relative at every elevation
%   (8.2e-16 the largest found over elevations within 0.1 deg of the poles,
%   72 azimuths and ranges from 1 m to 40 000 km), and the azimuth to
%   2.2e-16 rad away from the zenith. The precision test asserts 2e-15.
%
%   AT ZERO RANGE THE DIRECTION IS UNDEFINED and the elevation is returned as
%   NaN, with the azimuth 0 and the range 0. The point coincides with the
%   origin, which is legitimate input, so it is not an error, and NaN is the
%   honest answer for an angle that does not exist.
%
%   AT THE ZENITH the azimuth is determined by e and n at the level of the
%   rounding of the input; a target 1 mm from the vertical at 1000 km range has
%   its azimuth defined to about 1e-9 rad, and one exactly overhead has no
%   azimuth at all and gets 0. The elevation stays exact to a few ulp
%   throughout, the zenith included: it is formed with atan2 from u and the
%   horizontal distance, not with asin(u/r), which lost up to 1.35e-8 rad
%   within 1e-3 rad of the zenith before 7.0.2.
%
% ERRORS
%   referenceSystem:enuToAzimuthElevation:wrongPointSize
%
% REFERENCES
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 4.1.
%
% EXAMPLE
%   enu = [44606.56 95294.77 -333.11];
%   azimuthElevationRange = referenceSystem.enuToAzimuthElevation(enu, ...
%       'AngleUnit', "deg");
%
% KEYWORDS
%   azimuth, elevation, slant range, topocentric, ENU, horizon, zenith,
%   visibility
%
% See also AZIMUTHELEVATIONTOENU, CARTESIANTOENU, ENUTONED.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 05:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        enu double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    options = referenceSystem.internal.optionsEntry( ...
        "enuToAzimuthElevation", string.empty, varargin);
    enu = checkPointArray(enu, 3, 'enu', ...
        'one point per row as [east north up]', 'enuToAzimuthElevation');

    slantRange = sqrt(sum(enu.^2, 2));
    azimuth = mod(atan2(enu(:, 1), enu(:, 2)), 2*pi);
    % A tiny negative east component gives atan2 = -tiny, and 2*pi - tiny
    % rounds to 2*pi: outside [0, 2*pi). That direction is North to within
    % the rounding, so it is 0 (since 7.2.0).
    azimuth(azimuth >= 2*pi) = 0;
    % atan2, NOT asin(u/r): next to the zenith u/r rounds to 1 and asin
    % magnifies that rounding by 1/sqrt(1 - (u/r)^2), up to 1.35e-8 rad at
    % 1000 km (fixed in 7.0.2). atan2 gives 0 at zero range, where no
    % direction exists, so NaN is set there explicitly.
    elevation = atan2(enu(:, 3), hypot(enu(:, 1), enu(:, 2)));
    elevation(slantRange == 0) = NaN;

    if strcmp(options.AngleUnit, "deg")
        azimuth = rad2deg(azimuth);
        elevation = rad2deg(elevation);
    end
    azimuthElevationRange = [azimuth, elevation, slantRange];
end
