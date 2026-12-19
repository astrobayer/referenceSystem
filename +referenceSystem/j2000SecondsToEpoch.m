function epoch = j2000SecondsToEpoch(secondsSince2000Noon, scale)
%J2000SECONDSTOEPOCH Epoch from seconds since 2000-01-01 12:00 of a given scale.
%
%   epoch = j2000SecondsToEpoch(secondsSince2000Noon, scale) interprets its
%   input as seconds since the clock reading 2000-01-01T12:00:00 IN THE GIVEN
%   SCALE, which is MJD 51544.5 of that scale, and returns the canonical epoch
%   struct (see normalizeEpoch).
%
%   That origin is the J2000.0 instant only for scale "TT". For any other scale
%   it is a different instant: 12:00:00 TAI is 32.184 s after J2000.0 and
%   12:00:00 GPS is 51.184 s after it. This is the convention of the GRACE and
%   GRACE-FO Level-1B time tags, which count GPS seconds from 12:00:00 GPS.
%
% INPUT ARGUMENTS
%   Name                   Size   Type            Units  Description
%   ----                   ----   ----            -----  -----------
%   secondsSince2000Noon   Nx1    double          s      Seconds since
%                                                        2000-01-01T12:00:00
%                                                        of the given scale.
%                                                        Negative values
%                                                        precede it. Any shape,
%                                                        read in column order.
%   scale                  1x1    string | char   -      Time scale, any case,
%                                                        one of the names in
%                                                        timeScale except UTC
%                                                        and GLONASS.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type      Units  Description
%   ----       ----   ----      -----  -----------
%   epoch      1x1    struct    -      Canonical epoch, N entries.
%   .day       Nx1    double    d      Integer MJD at 0h of the scale.
%   .sec       Nx1    double    s      Seconds since that 0h.
%   .scale     1x1    string    -      Canonical scale name.
%   .source    1x1    string    -      "j2000SecondsToEpoch".
%
% METHOD
%   The J2000.0 origin is split before the seconds are added, as day 51544 plus
%   43200 s, so the addition happens entirely inside the seconds field and the
%   day number is never disturbed by a rounding. normalizeEpoch then carries.
%
%   This is the representation an orbit integrator naturally produces, which is
%   why it is a first-class constructor rather than something a caller derives.
%   The scale is required: a clock may count TT, TAI or GPS seconds from
%   12:00:00 of its own scale, and reading a TAI count as TT would be a silent
%   32.184 s error.
%
%   A LEAP-BEARING SCALE IS REFUSED. Seconds counted in UTC or GLONASS since
%   2000-01-01T12:00 are not a time: five leap seconds were inserted between
%   then and 2017 (TAI - UTC went from 32 s to 37 s), and a count of labelled
%   seconds does not say which of them it skipped. Count in TAI, TT or GPS and
%   convert the epoch with convertTimeScale.
%
% ACCURACY
%   Exact to the resolution of the input. For an arc of one day the seconds
%   field stays below 1e5, where one unit in the last place is 1.5e-11 s, so
%   the constructor adds nothing measurable. Over a century the input itself
%   reaches 3e9 s, where one unit in the last place is 4.8e-7 s, and that
%   limitation belongs to the caller's representation, not to this function.
%
% ERRORS
%   referenceSystem:j2000SecondsToEpoch:leapBearingScale
%   referenceSystem:timeScale:unknownScale
%
% REFERENCES
%   IAU 1994 Resolution C7 and IERS Conventions (2010), TN36 Ch. 1 (J2000.0).
%   GRACE-FO Level-1 Data Product User Handbook, JPL D-56935 (GPS time tags).
%
% EXAMPLE
%   epoch = referenceSystem.j2000SecondsToEpoch(7.5e8, "TT");
%   mjd = referenceSystem.epochTo(epoch, "mjd");
%
% KEYWORDS
%   epoch, J2000, seconds since epoch, orbit integration, GRACE-FO, time tag
%
% See also MJDTOEPOCH, DAYSECONDTOEPOCH, EPOCHTO, J2000NANOSECONDSTOEPOCH.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 19:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        secondsSince2000Noon {mustBeNumeric, mustBeReal, mustBeFinite, mustBeNonempty}
        scale (1,1) string
    end

    scaleInfo = referenceSystem.timeScale(scale);
    if scaleInfo.isLeapBearing
        error('referenceSystem:j2000SecondsToEpoch:leapBearingScale', ...
            ['Seconds since 2000-01-01T12:00 counted in %s are not a time: the leap ', ...
            'seconds since 2000 are skipped by label and the count does not ', ...
            'say which. Count in TAI, TT or GPS, and convert the epoch with ', ...
            'convertTimeScale.'], scaleInfo.name);
    end

    [originDay, originSec] = splitDecimalMjd( ...
        referenceSystem.iersConstants().mjdJ2000);

    epoch = referenceSystem.normalizeEpoch(struct( ...
        'day', originDay, ...
        'sec', originSec + double(secondsSince2000Noon(:)), ...
        'scale', scale, ...
        'source', "j2000SecondsToEpoch"));
end
