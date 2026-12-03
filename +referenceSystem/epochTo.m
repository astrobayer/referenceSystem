function value = epochTo(epoch, format)
%EPOCHTO Convert an epoch struct to one of the six external representations.
%
%   value = epochTo(epoch, format) returns the epoch in the requested outbound
%   representation. format is one of "mjd", "daySecond", "datetime", "gpsWeek",
%   "j2000Seconds" or "j2000Nanoseconds". Every format is read in the epoch's
%   own scale; nothing is converted, so convert first with convertTimeScale.
%
% INPUT ARGUMENTS
%   Name     Size   Type            Units  Description
%   ----     ----   ----            -----  -----------
%   epoch    1x1    struct          -      Epoch struct, N entries; see
%                                          normalizeEpoch.
%   format   1x1    string | char   -      Target representation, see above.
%
% OUTPUT ARGUMENTS
%   Name    Size   Type       Units  Description
%   ----    ----   ----       -----  -----------
%   value   Nx1    double     d      "mjd": decimal MJD in epoch.scale.
%           Nx2    double     d, s   "daySecond": [MJD secondsOfDay], the
%                                    integer MJD at 0h of epoch.scale and the
%                                    seconds since that 0h.
%           Nx1    datetime   -      "datetime": unzoned instants, labelled in
%                                    epoch.scale.
%           Nx2    double     -, s   "gpsWeek": [week secondsOfWeek], GPS week
%                                    from 1980-01-06 and seconds since 0h of
%                                    its Sunday.
%           Nx1    double     s      "j2000Seconds": seconds since the clock
%                                    reading 2000-01-01T12:00 of epoch.scale;
%                                    refused on UTC and GLONASS.
%           Nx1    int64      ns     "j2000Nanoseconds": nanoseconds since
%                                    2000-01-01T12:00 GPS (not since the
%                                    1980 GPS week epoch).
%
% METHOD
%   The outbound direction is one function where the inbound direction is six
%   (decision D32), and the asymmetry is deliberate rather than an oversight.
%   A constructor receives a bare numeric array, which cannot declare what it
%   is, so the function name has to fix the interpretation (finding M-1). Every
%   outbound call instead receives an epoch struct, which can only be an
%   epoch, so there is no ambiguity left for six names to resolve and six
%   names would buy symmetry rather than safety (handover section C.7 rule 6).
%
%   Each format is the inverse of its constructor: "mjd" of mjdToEpoch,
%   "daySecond" of daySecondToEpoch, and so on. "gpsWeek" and "j2000Nanoseconds"
%   are defined only for a GPS epoch and refuse any other scale rather than
%   converting silently, because both are statements about GPS time.
%   "j2000Seconds" refuses a UTC or GLONASS epoch (the leap-bearing scales of
%   timeScale): on those scales the count would be plain label arithmetic that
%   ignores the leap seconds in between, so it would not be elapsed seconds,
%   and j2000SecondsToEpoch refuses to read such a count back. Convert to TAI,
%   TT or GPS with convertTimeScale first.
%
%   "j2000Nanoseconds" RETURNS int64 AND IS THE ONLY FORMAT THAT DOES. A 2020
%   time tag is about 6.3e17 ns, above 2^53, so returning it as a double would
%   drop whole nanoseconds; the type is the contract, not a convenience. Its
%   span is bounded by the same two counts j2000NanosecondsToEpoch accepts, taken
%   from the one authority both read rather than restated here, so a count
%   this function returns is always one that function reads back.
%
%   MJD 0 is 1858-11-17 00:00 by definition; datetimeToEpoch carries the same
%   origin for the inbound direction and a precision test binds the two.
%
% ACCURACY
%   "daySecond" and "gpsWeek" are exact: they move integers and the unmodified
%   seconds field. "j2000Nanoseconds" is exact as well, and exact in the stronger
%   sense that matters: every int64 value of the span survives
%   j2000NanosecondsToEpoch and this function bit for bit. The seconds of day
%   carry at most 9.6e-12 s of rounding, which is 0.0096 ns once scaled, so
%   rounding to the nearest nanosecond lands on the original integer.
%
%   "mjd" and "j2000Seconds" collapse the split form back into
%   one double and therefore lose resolution - 0.63 us near MJD 60000 for a
%   decimal MJD, 0.48 us near 2100 for seconds from J2000 - so a round trip
%   through them reproduces the original to about two units in the last place
%   and no better. "datetime" resolves about 1 ns and cannot represent an
%   instant inside a positive leap second at all, which is why that case is an
%   error rather than a rounding. "mjd" cannot represent such an instant
%   either, and does NOT refuse it: a UTC epoch at 23:59:60.5 returns the same
%   decimal MJD as 00:00:00.5 of the next day. Use "daySecond" for UTC epochs
%   that may fall inside a leap second.
%
% ERRORS
%   referenceSystem:epochTo:wrongScale
%   referenceSystem:epochTo:leapBearingScale
%   referenceSystem:epochTo:unrepresentableLeapSecond
%   referenceSystem:epochTo:outsideRepresentableSpan
%   MATLAB:validators:mustBeMember
%   The identifiers of normalizeEpoch, which validates epoch on entry.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 1.
%   IS-GPS-200N, Section 20.3.3.5.2.4 (GPS week number).
%   Handover decision D32 and section C.7 rule 6.
%
% EXAMPLE
%   epoch = referenceSystem.daySecondToEpoch([60310 43200], "TT");
%   assert(isequal(referenceSystem.epochTo(epoch, "daySecond"), [60310 43200]));
%
% KEYWORDS
%   epoch, MJD, datetime, GPS week, J2000, GPS nanoseconds, int64, round trip
%
% See also MJDTOEPOCH, DAYSECONDTOEPOCH, DATETIMETOEPOCH, GPSWEEKTOEPOCH,
%   J2000SECONDSTOEPOCH, J2000NANOSECONDSTOEPOCH.
%
% -------------------------------------------------------------------------
% referenceSystem v7.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 19:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        epoch (1,1) struct
        format (1,1) string {mustBeMember(format, ...
            ["mjd", "daySecond", "datetime", "gpsWeek", "j2000Seconds", ...
            "j2000Nanoseconds"])}
    end

    epoch = referenceSystem.normalizeEpoch(epoch);
    constants = referenceSystem.iersConstants();
    secondsPerDay = constants.secondsPerDay;

    switch format
        case "daySecond"
            value = [epoch.day, epoch.sec];

        case "mjd"
            value = epoch.day + epoch.sec/secondsPerDay;

        case "j2000Seconds"
            localRefuseLeapBearing(epoch);
            [originDay, originSecond] = splitDecimalMjd(constants.mjdJ2000);
            value = (epoch.day - originDay)*secondsPerDay + ...
                (epoch.sec - originSecond);

        case "gpsWeek"
            value = localToGpsWeek(epoch, constants);

        case "j2000Nanoseconds"
            value = localToJ2000Nanoseconds(epoch);

        case "datetime"
            value = localToDatetime(epoch, secondsPerDay);
    end
end

% =========================== local functions ===========================

function localRefuseLeapBearing(epoch)
%LOCALREFUSELEAPBEARING Refuse a UTC or GLONASS epoch for "j2000Seconds".
%   The scale registry decides which scales carry leap seconds; no list of
%   names is held here.
    if referenceSystem.timeScale(epoch.scale).isLeapBearing
        error('referenceSystem:epochTo:leapBearingScale', ...
            ['Seconds since J2000.0 are not elapsed seconds on %s, which ', ...
            'carries leap seconds, so "j2000Seconds" is refused for it. ', ...
            'Convert the epoch to TAI, TT or GPS with convertTimeScale ', ...
            'first.'], epoch.scale);
    end
end

function value = localToGpsWeek(epoch, constants)
%LOCALTOGPSWEEK [week secondsOfWeek] of a GPS epoch, counted from MJD 44244.
    if epoch.scale ~= "GPS"
        error('referenceSystem:epochTo:wrongScale', ...
            ['A GPS week number is defined for GPS time only; this ', ...
            'epoch is %s. Convert with convertTimeScale first.'], ...
            epoch.scale);
    end
    secondsPerDay = constants.secondsPerDay;
    daysPerWeek = 7;
    elapsedDay = epoch.day - constants.mjdGpsWeekZero;
    week = floor(elapsedDay/daysPerWeek);
    value = [week, (elapsedDay - week*daysPerWeek)*secondsPerDay + epoch.sec];
end

function value = localToJ2000Nanoseconds(epoch)
%LOCALTOJ2000NANOSECONDS int64 nanoseconds since 2000-01-01T12:00 GPS.
%   Two guards, in this order. The day guard keeps every int64 operation
%   below intmax, where MATLAB would saturate rather than wrap. The count
%   guard then holds the result to the exact bounds j2000NanosecondsToEpoch
%   accepts: an epoch in the last half nanosecond of the last day passes the
%   day guard and rounds to one past upperNanosecond.
    if epoch.scale ~= "GPS"
        error('referenceSystem:epochTo:wrongScale', ...
            ['A GPS nanosecond count is defined for GPS time only; ', ...
            'this epoch is %s. Convert with convertTimeScale first.'], ...
            epoch.scale);
    end
    span = j2000NanosecondSpan();
    dayOffset = epoch.day - span.originDay;
    outside = abs(dayOffset) > span.maxDayOffset;
    if any(outside)
        first = find(outside, 1);
        error('referenceSystem:epochTo:outsideRepresentableSpan', ...
            ['Index %d holds MJD %d, outside the representable span ', ...
            'MJD %d to MJD %d. int64 arithmetic saturates rather than ', ...
            'wrapping, so a day beyond the span would return a ', ...
            'plausible and wrong count instead of failing.'], ...
            first, epoch.day(first), ...
            span.originDay - span.maxDayOffset, ...
            span.originDay + span.maxDayOffset);
    end
    % round, not fix: sec came back from a division by 1e9 and is short
    % of the integer by up to 0.0096 ns, which fix would truncate away.
    value = int64(dayOffset)*span.nanosecondPerDay + ...
        int64(round(epoch.sec*1e9)) - span.originNanosecondOfDay;

    outside = value < span.lowerNanosecond | value > span.upperNanosecond;
    if any(outside)
        first = find(outside, 1);
        error('referenceSystem:epochTo:outsideRepresentableSpan', ...
            ['Index %d (MJD %d, %.12f s of day) rounds to %d ns, outside ', ...
            'the representable span [%d, %d] ns that j2000NanosecondsToEpoch ', ...
            'reads back.'], first, epoch.day(first), epoch.sec(first), ...
            value(first), span.lowerNanosecond, span.upperNanosecond);
    end
end

function value = localToDatetime(epoch, secondsPerDay)
%LOCALTODATETIME Unzoned datetime of an epoch, refusing a leap-second instant.
    if any(epoch.sec >= secondsPerDay)
        error('referenceSystem:epochTo:unrepresentableLeapSecond', ...
            ['datetime has no representation for an instant inside a ', ...
            'positive leap second; index %d holds %.6f s of day. Use ', ...
            'the "daySecond" format for such epochs.'], ...
            find(epoch.sec >= secondsPerDay, 1), ...
            epoch.sec(find(epoch.sec >= secondsPerDay, 1)));
    end
    % MJD 0 = 1858-11-17 00:00, by definition, formed in one place.
    value = modifiedJulianDateOrigin() + days(epoch.day) + seconds(epoch.sec);
end
