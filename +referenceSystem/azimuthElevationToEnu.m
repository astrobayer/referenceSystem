function enu = azimuthElevationToEnu(azimuthElevationRange, options)
%AZIMUTHELEVATIONTOENU Azimuth, elevation and range to local East-North-Up.
%
%   enu = azimuthElevationToEnu(azimuthElevationRange) converts the Nx3 polar
%   coordinates [azimuth elevation range] to the Nx3 local East-North-Up
%   coordinates.
%
%   enu = azimuthElevationToEnu(azimuthElevationRange, 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name                    Size   Type     Units      Description
%   ----                    ----   ----     -----      -----------
%   azimuthElevationRange   Nx3    double   rad|deg,m  Column 1 azimuth clockwise
%                                                      from North, column 2
%                                                      elevation above the
%                                                      horizon, column 3 slant
%                                                      range in metres. One
%                                                      point per ROW.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type     Default   Description
%   ----        ----   ----     -------   -----------
%   AngleUnit   1x1    string   "rad"     Unit of the input angles.
%
% OUTPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   enu    Nx3    double   m      East, North, Up, one point per row.
%
% METHOD
%       e = range*cos(elevation)*sin(azimuth)
%       n = range*cos(elevation)*cos(azimuth)
%       u = range*sin(elevation)
%
%   Note sin against the azimuth for East and cos for North, which is the
%   clockwise-from-North convention of enuToAzimuthElevation and the exact
%   inverse of it. The azimuth is not range checked: any real value is
%   meaningful modulo a full turn, and wrapping it silently would hide a caller
%   who supplied degrees under the default radian setting - a value of 275 is a
%   plausible azimuth in degrees and an implausible one in radians, so it is
%   left to produce a visibly rotated result rather than a quietly wrapped one.
%
% ACCURACY
%   Exact to machine precision. Round trip through enuToAzimuthElevation
%   reproduces the angles to 2.2e-16 rad and the range to 2.3e-16 relative.
%
%   An elevation outside [-pi/2, pi/2] is not refused; it produces a negative
%   effective range through the cosine, which is the mathematically consistent
%   continuation and is documented rather than guarded, since the round trip
%   then returns the equivalent canonical triple.
%
% ERRORS
%   referenceSystem:azimuthElevationToEnu:wrongPointSize
%
% REFERENCES
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 4.1.
%
% EXAMPLE
%   enu = referenceSystem.azimuthElevationToEnu([45 30 1000], ...
%       'AngleUnit', "deg");
%
% KEYWORDS
%   azimuth, elevation, slant range, topocentric, ENU, pointing, horizon
%
% See also ENUTOAZIMUTHELEVATION, ENUTOCARTESIAN, CARTESIANTOENU.
%
% -------------------------------------------------------------------------
% referenceSystem v7.2
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 05:22 (CEST, UTC+02:00) - session S4, prompt P12
% -------------------------------------------------------------------------

%#codegen

    arguments
        azimuthElevationRange double {mustBeReal, mustBeFinite}
        options.AngleUnit (1,1) string {mustBeMember(options.AngleUnit, ...
            ["rad", "deg"])} = "rad"
    end

    if ~ismatrix(azimuthElevationRange) || (size(azimuthElevationRange, 2) ~= 3 ...
            && ~isempty(azimuthElevationRange))
        error('referenceSystem:azimuthElevationToEnu:wrongPointSize', ...
            ['azimuthElevationRange must be Nx3, one point per row as ', ...
            '[azimuth elevation range]; it is %s.'], ...
            mat2str(size(azimuthElevationRange)));
    end
    if isempty(azimuthElevationRange)
        % [] means no points, as 0x3 does; left 0x0 it failed further down
        % with a MATLAB-internal error (R-018, fixed in 7.2.0).
        azimuthElevationRange = zeros(0, 3);
    end

    azimuth = azimuthElevationRange(:, 1);
    elevation = azimuthElevationRange(:, 2);
    slantRange = azimuthElevationRange(:, 3);
    if strcmp(options.AngleUnit, "deg")
        azimuth = deg2rad(azimuth);
        elevation = deg2rad(elevation);
    end

    horizontal = slantRange.*cos(elevation);
    enu = [horizontal.*sin(azimuth), horizontal.*cos(azimuth), ...
        slantRange.*sin(elevation)];
end
