function interval = secondsBetween(fromEpoch, toEpoch)
%SECONDSBETWEEN Seconds elapsed from one epoch to another in the same scale.
%
%   interval = secondsBetween(fromEpoch, toEpoch) returns toEpoch minus
%   fromEpoch in seconds. Both epochs must be in the same time scale.
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   fromEpoch   1x1    struct   -      Epoch struct, N entries or one entry.
%   toEpoch     1x1    struct   -      Epoch struct, N entries or one entry.
%
%   The arguments are not named epochFrom and epochTo, which would read better,
%   because epochTo is the name of a sibling function: a parameter of that name
%   would shadow it inside this file and would be reported by the section C.5
%   namespace scan, which flags any bare occurrence of a sibling name.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type     Units  Description
%   ----       ----   ----     -----  -----------
%   interval   Nx1    double   s      Elapsed seconds, positive when toEpoch
%                                     follows fromEpoch.
%
% METHOD
%   interval = (dayTo - dayFrom)*86400 + (secTo - secFrom). The day difference
%   is an exact integer subtraction and the seconds difference stays below
%   86401 in magnitude, so no cancellation of large nearly-equal numbers occurs
%   and the result is exact to the resolution of the seconds fields. Forming
%   the same quantity from two decimal MJDs would lose about 1 us per operand.
%
%   The scales must match. Differencing a TT epoch against a TAI one is a
%   32.184 s error that no test of the result would reveal, so it is refused
%   rather than computed. As in addSeconds, an interval that spans a leap
%   second is refused on UTC and GLONASS, because the count of seconds of day
%   between two such epochs is not the elapsed proper time. An endpoint INSIDE
%   a leap second (UTC sec >= 86400) counts as crossing whenever the other
%   endpoint lies on another day: from 23:59:60.5 to 00:00:00.5 the labels
%   differ by 0 s and 1 s has elapsed, which 7.0.1 returned as 0 s. Between
%   two instants inside the same leap second the labels are the elapsed time
%   and the interval is answered. An interval of any length that crosses no leap second is
%   answered, on UTC as on any other scale.
%
% ACCURACY
%   Exact to about 1.5e-11 s for intervals within a day. A longer interval is
%   returned as one double, and the resolution of that double is the limit:
%   half a unit in the last place is 2.4e-7 s for an interval of a century
%   (3.2e9 s). Both limits are set by the representation, not by this
%   function.
%
% ERRORS
%   referenceSystem:secondsBetween:scaleMismatch
%   referenceSystem:secondsBetween:sizeMismatch
%   referenceSystem:secondsBetween:leapSecondCrossed
%       Raised on UTC or GLONASS. The rule is the one addSeconds applies, in
%       one shared implementation; the identifier names this function.
%   referenceSystem:leapSecondTable:gatewayMissing
%       On UTC or GLONASS, when the MEX gateway is not built.
%   The identifiers of normalizeEpoch, which validates both epochs on entry.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 1.
%
% EXAMPLE
%   a = referenceSystem.daySecondToEpoch([60310 0], "TT");
%   b = referenceSystem.daySecondToEpoch([60311 43200], "TT");
%   assert(referenceSystem.secondsBetween(a, b) == 129600);
%
% KEYWORDS
%   epoch, interval, elapsed time, difference, precision
%
% See also ADDSECONDS, NORMALIZEEPOCH, CONVERTTIMESCALE.
%
% -------------------------------------------------------------------------
% referenceSystem v7.2
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 19:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        fromEpoch (1,1) struct
        toEpoch (1,1) struct
    end

    fromEpoch = referenceSystem.normalizeEpoch(fromEpoch);
    toEpoch = referenceSystem.normalizeEpoch(toEpoch);

    if fromEpoch.scale ~= toEpoch.scale
        error('referenceSystem:secondsBetween:scaleMismatch', ...
            ['Both epochs must be in the same time scale; they are %s and ', ...
            '%s. Convert one with convertTimeScale first.'], ...
            fromEpoch.scale, toEpoch.scale);
    end

    countFrom = numel(fromEpoch.day);
    countTo = numel(toEpoch.day);
    if countFrom ~= countTo && countFrom ~= 1 && countTo ~= 1
        error('referenceSystem:secondsBetween:sizeMismatch', ...
            ['The two epochs must hold the same number of entries or one of ', ...
            'them must hold exactly one; they hold %d and %d.'], ...
            countFrom, countTo);
    end

    secondsPerDay = referenceSystem.iersConstants().secondsPerDay;
    interval = (toEpoch.day - fromEpoch.day)*secondsPerDay + ...
        (toEpoch.sec - fromEpoch.sec);

    scaleInfo = referenceSystem.timeScale(fromEpoch.scale);
    if scaleInfo.isLeapBearing
        % One implementation of the leap-crossing rule, not two: advancing
        % fromEpoch by the interval just computed must reach toEpoch, and
        % rejectLeapCrossing refuses exactly the intervals for which that is
        % untrue. It is called directly, not through addSeconds: addSeconds
        % would also carry the advanced epoch, and on UTC that carry refuses
        % any offset beyond one day, which is not a rule about intervals.
        % The identifier names this function, the one the caller called.
        %
        % AN ENDPOINT INSIDE THE LEAP SECOND IS A CROSSING ON ITS OWN. The
        % shared rule places such an epoch on the following day (its sec is
        % 86400 or more), so an interval from inside the leap second to the
        % next day looked like one that crossed nothing, and the label
        % difference dropped the rest of the leap second.
        inLeapSecond = (fromEpoch.sec >= secondsPerDay | ...
            toEpoch.sec >= secondsPerDay) & fromEpoch.day ~= toEpoch.day;
        if any(inLeapSecond)
            error('referenceSystem:secondsBetween:leapSecondCrossed', ...
                ['%d of %d intervals start or end inside a leap second and ', ...
                'reach another day, so seconds of %s are not seconds of ', ...
                'proper time across them; index %d is the first. Convert ', ...
                'to TAI with convertTimeScale and difference there.'], ...
                sum(inLeapSecond), numel(inLeapSecond), fromEpoch.scale, ...
                find(inLeapSecond, 1));
        end
        anchor = fromEpoch;
        if isscalar(anchor.day) && numel(interval) > 1
            anchor.day = repmat(anchor.day, size(interval));
            anchor.sec = repmat(anchor.sec, size(interval));
        end
        rejectLeapCrossing(anchor, interval, 'secondsBetween');
    end
end
