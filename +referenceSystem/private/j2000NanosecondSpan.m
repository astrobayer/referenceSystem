function span = j2000NanosecondSpan()
%J2000NANOSECONDSPAN The int64 GPS-nanosecond representation and its exact span.
%
%   span = j2000NanosecondSpan() returns the origin, the two scale factors and
%   the inclusive bounds of the int64 GPS-nanosecond representation, so that
%   the inbound and the outbound converter describe ONE span rather than two
%   that happen to agree today.
%
%   PACKAGE-PRIVATE, AND THE SINGLE AUTHORITY FOR THAT SPAN.
%   j2000NanosecondsToEpoch bounds its argument with it and epochTo bounds the
%   epoch's day number with it. Neither holds a literal of its own: both
%   DERIVE the bounds here from intmax("int64") and the origin - two
%   instruments deriving from one authority rather than copying it.
%
% INPUT ARGUMENTS
%   (none)
%
% OUTPUT ARGUMENTS
%   Name                 Size   Type    Units  Description
%   ----                 ----   ----    -----  -----------
%   span                 1x1    struct  -      Fields listed below.
%   .originDay           1x1    double  d      MJD at 0h of the origin day,
%                                              51544 = 2000-01-01.
%   .originSecond        1x1    double  s      Seconds of that day at the
%                                              origin, 43200 = 12h.
%   .nanosecondsPerDay   1x1    int64   ns     86400e9, one day.
%   .originNanosecondOfDay 1x1  int64   ns     43200e9, originSecond in ns: how
%                                              far into its day the origin is.
%   .maxDayOffset        1x1    double  d      Largest |day - originDay| that
%                                              cannot overflow int64.
%   .lowerNanosecond     1x1    int64   ns     Smallest representable count,
%                                              0h of day originDay-maxDayOffset.
%   .upperNanosecond     1x1    int64   ns     Largest representable count,
%                                              the last ns of day
%                                              originDay+maxDayOffset.
%
% METHOD
%   THE ORIGIN IS 2000-01-01 12:00:00 GPS, not the GPS week epoch of 1980. It
%   is the epoch the GRACE and GRACE-FO Level-1B products count their time
%   tags from, and it is MJD 51544 + 43200 s, so it is the J2000.0 MJD of
%   iersConstants read in the GPS scale. Both components come from that
%   constant through splitDecimalMjd, exactly as in j2000SecondsToEpoch, so
%   the origin has one definition in the toolbox.
%
%   THE BOUND IS DERIVED, NOT CHOSEN. int64 arithmetic in MATLAB SATURATES at
%   intmax rather than wrapping, so an overflow would return a plausible,
%   monotone, wrong count with nothing to catch it - a silent degradation this
%   toolbox refuses everywhere. maxDayOffset is the largest whole number of days
%   from the origin for which day*86400e9 plus a full day of nanoseconds still
%   fits,
%
%       maxDayOffset = floor(intmax("int64")/86400e9) - 1 = 106750,
%
%   and the two nanosecond bounds are that offset expressed in the counting
%   origin. The one subtracted is the room the seconds of day and the 12-hour
%   origin need; without it the last representable day would be representable
%   only until noon. The span is MJD -55206 to MJD 158294, that is
%   1707-09-24 to 2292-04-09, which is 292 years either side of the origin.
%
%   BOTH DIRECTIONS ARE HELD TO THE SAME TWO COUNTS. j2000NanosecondsToEpoch
%   refuses a count outside [lowerNanosecond, upperNanosecond], and epochTo
%   refuses an epoch whose count would fall outside it, so whatever one of
%   them accepts the other also accepts. A bound on the day number alone is
%   not quite enough: an epoch in the last half nanosecond of the last day
%   rounds to the first nanosecond of the next day, one past upperNanosecond.
%
% ACCURACY
%   Exact. Every quantity is an integer that int64 or double represents
%   exactly; no rounding occurs anywhere in this function.
%
% ERRORS
%   (none)
%
% REFERENCES
%   GRACE-FO Level-1 Data Product User Handbook, JPL D-56935, on the
%   continuous seconds past 2000-01-01 12:00:00 GPS used as the time tag.
%   IS-GPS-200N, Section 20.3.3.5.2.4 (GPS time is continuous, no leap
%   seconds).
%   Handover section B.3 (the epoch struct).
%
% EXAMPLE
%   % Callable only from inside +referenceSystem:
%   span = j2000NanosecondSpan();
%   assert(span.upperNanosecond > 0 && span.lowerNanosecond < 0);
%
% KEYWORDS
%   GPS, nanoseconds, int64, epoch, overflow, saturation, span
%
% See also J2000NANOSECONDSTOEPOCH, EPOCHTO, IERSCONSTANTS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-09-21 16:10 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    constants = referenceSystem.iersConstants();
    [originDay, originSecond] = splitDecimalMjd(constants.mjdJ2000);

    nanosecondsPerSecond = int64(1000000000);
    nanosecondsPerDay = int64(constants.secondsPerDay)*nanosecondsPerSecond;
    originNanosecondOfDay = int64(originSecond)*nanosecondsPerSecond;

    % Derived from intmax and nothing else; see METHOD for the subtracted day.
    maxDayOffset = double(idivide(intmax('int64'), nanosecondsPerDay, 'floor')) - 1;

    span = struct( ...
        'originDay', originDay, ...
        'originSecond', originSecond, ...
        'nanosecondsPerDay', nanosecondsPerDay, ...
        'originNanosecondOfDay', originNanosecondOfDay, ...
        'maxDayOffset', maxDayOffset, ...
        'lowerNanosecond', -int64(maxDayOffset)*nanosecondsPerDay - originNanosecondOfDay, ...
        'upperNanosecond', int64(maxDayOffset)*nanosecondsPerDay + ...
            nanosecondsPerDay - int64(1) - originNanosecondOfDay);
end
