function checkLatitude(latitude, functionName, itemName, hint)
%CHECKLATITUDE Refuse a geodetic latitude outside [-pi/2, pi/2].
%
%   checkLatitude(latitude, functionName, itemName)
%   checkLatitude(latitude, functionName, itemName, hint)
%
%   PACKAGE-PRIVATE. Five functions guard their latitude input in the same
%   way; the guard lives here so that the tolerance and the message are the
%   same in all of them. The error is raised under the caller's own name.
%
% INPUT ARGUMENTS
%   Name           Size   Type     Units  Description
%   ----           ----   ----     -----  -----------
%   latitude       any    double   rad    Latitudes, already in radians.
%   functionName   1x1    string   -      Public caller, for the identifier.
%   itemName       1x1    string   -      What one entry is, for the message:
%                                         "point" or "origin".
%   hint           1x1    string   -      Optional sentence appended to the
%                                         message. Default: none.
%
% OUTPUT ARGUMENTS
%   None. The function returns normally or raises.
%
% METHOD
%   A latitude is refused when |latitude| > pi/2 + 1e-12. The 1e-12 rad
%   (6 um at the surface) admits a pole that went through a degree
%   conversion and rounded just past pi/2. The message gives the first
%   offending entry in radians and in degrees, whatever unit the caller used.
%
% ACCURACY
%   Not applicable; the latitude is only compared.
%
% ERRORS
%   referenceSystem:<caller>:latitudeOutOfRange
%
% REFERENCES
%   None.
%
% EXAMPLE
%   % Not called directly; see geodeticToCartesian.
%
% KEYWORDS
%   latitude, range check, validation, private
%
% See also CHECKPOINTARRAY, WRAPLONGITUDE.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 10:05 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    if nargin < 4
        hint = '';
    end

    if any(abs(latitude) > pi/2 + 1e-12)
        bad = find(abs(latitude) > pi/2 + 1e-12, 1);
        error(sprintf('referenceSystem:%s:latitudeOutOfRange', functionName), ...
            'Latitude of %s %d is %.6g rad (%.6g deg), outside [-pi/2, pi/2].%s', ...
            itemName, bad, latitude(bad), rad2deg(latitude(bad)), hint);
    end
end
