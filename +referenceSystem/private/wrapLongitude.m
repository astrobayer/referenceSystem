function longitude = wrapLongitude(longitude)
%WRAPLONGITUDE Wrap longitudes into (-pi, pi], leaving in-range values untouched.
%
%   longitude = wrapLongitude(longitude)
%
%   PACKAGE-PRIVATE. applyMolodensky and utmToGeodetic return longitudes in
%   (-pi, pi], the range cartesianToGeodetic returns, and both had their own
%   copy of the wrap. It lives here so that the two cannot drift apart.
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   longitude   any    double   rad    Longitudes in radians, any real value.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   longitude   any    double   rad    Same size, in (-pi, pi].
%
% METHOD
%   Only the entries outside (-pi, pi] are changed, by a whole number of
%   turns: lon - 2*pi*ceil((lon - pi)/(2*pi)). A longitude already in range
%   therefore keeps every bit, which a wrap applied to all entries, such as
%   mod(lon + pi, 2*pi) - pi, would not guarantee.
%
% ACCURACY
%   In-range values are exact. A wrapped value carries the rounding of the
%   product 2*pi*k and of one subtraction, a few ulp of the input.
%
% ERRORS
%   None.
%
% REFERENCES
%   None.
%
% EXAMPLE
%   % Not called directly; see utmToGeodetic.
%
% KEYWORDS
%   longitude, wrap, antimeridian, range, private
%
% See also CHECKLATITUDE, CHECKPOINTARRAY.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 10:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    outOfRange = longitude > pi | longitude <= -pi;
    longitude(outOfRange) = longitude(outOfRange) - ...
        2*pi*ceil((longitude(outOfRange) - pi)/(2*pi));
end
