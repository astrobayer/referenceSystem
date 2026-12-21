function epoch = datetimeToEpoch(instant, scale)
%DATETIMETOEPOCH Epoch from a MATLAB datetime array.
%
%   epoch = datetimeToEpoch(instant, scale) converts a datetime array to the
%   canonical epoch struct (see normalizeEpoch), reading the datetimes as
%   clock readings of the named time scale.
%
% INPUT ARGUMENTS
%   Name      Size   Type            Units  Description
%   ----      ----   ----            -----  -----------
%   instant   Nx1    datetime        -      Instants. Any shape, read in
%                                           column order. A zoned datetime is
%                                           converted to UTC first and then
%                                           only scale "UTC" is accepted.
%   scale     1x1    string | char   -      Time scale, any case, one of the
%                                           names in timeScale.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type      Units  Description
%   ----       ----   ----      -----  -----------
%   epoch      1x1    struct    -      Canonical epoch, N entries.
%   .day       Nx1    double    d      Integer MJD at 0h of the scale.
%   .sec       Nx1    double    s      Seconds since that 0h.
%   .scale     1x1    string    -      Canonical scale name.
%   .source    1x1    string    -      "datetimeToEpoch".
%
% METHOD
%   MJD 0 is 1858-11-17 00:00 by definition, so the day number is the whole
%   number of days from that origin and the seconds of day are the remainder,
%   both taken with datetime arithmetic rather than through datenum: a datenum
%   near the present resolves only about 10 us, which would destroy the
%   precision the epoch type exists to keep.
%
%   An unzoned datetime carries no claim about its scale, so the caller states
%   it. A zoned datetime does carry one - it is civil time, hence UTC - so it
%   is converted to UTC and any scale other than "UTC" is refused rather than
%   silently reinterpreted.
%
%   The scale is required and has no default. A default would be a guess, and
%   handing a UTC timetable to a TT-expecting routine is exactly the class of
%   bug the scale field was introduced to remove.
%
% ACCURACY
%   The second of day is formed from the difference to the start of its own
%   day, so it keeps the resolution datetime itself carries (better than 1 ns;
%   a test holds 0.123456789 s to 1e-9 s) rather than the 2^-10 ms of a
%   duration measured from MJD 0. It does not reach the 1.5e-11 s resolution
%   of daySecondToEpoch. datetime knows nothing about
%   leap seconds, so a UTC instant inside a positive leap second cannot be
%   expressed here at all; use daySecondToEpoch for that.
%
% ERRORS
%   referenceSystem:datetimeToEpoch:zonedScaleMismatch
%   referenceSystem:timeScale:unknownScale
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 1.
%   ITU-R TF.460-6 (UTC and leap seconds).
%
% EXAMPLE
%   epoch = referenceSystem.datetimeToEpoch(datetime(2024,1,1,12,0,0), "TT");
%   assert(epoch.sec == 43200);
%
% KEYWORDS
%   epoch, datetime, MJD, time zone, UTC
%
% See also MJDTOEPOCH, DAYSECONDTOEPOCH, EPOCHTO.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 19:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        instant (:,:) datetime {mustBeNonempty}
        scale (1,1) string
    end

    scaleInfo = referenceSystem.timeScale(scale);
    instant = instant(:);

    if ~isempty(instant.TimeZone)
        if scaleInfo.name ~= "UTC"
            error('referenceSystem:datetimeToEpoch:zonedScaleMismatch', ...
                ['A zoned datetime is civil time and therefore UTC, but the ', ...
                'scale given is %s. Strip the time zone if the instants are ', ...
                'really %s.'], scaleInfo.name, scaleInfo.name);
        end
        instant.TimeZone = 'UTC';
        instant.TimeZone = '';
    end

    % MJD 0 = 1858-11-17 00:00, by definition, formed in ONE place since rev.
    % 1.230; epochTo takes the same origin for the inverse direction and a
    % precision test binds the two together.
    %
    % THE SECOND OF DAY IS TAKEN FROM THE SHORT DIFFERENCE. A duration holds
    % milliseconds in one double, so instant - origin (about 5.2e12 ms) is
    % rounded to 2^-10 ms, about 1 us, and that is what the second of day
    % inherited until 7.0.1. Subtracting the start of the day as a datetime
    % first leaves a duration below 86400e3 ms, resolved to about 1e-11 ms.
    % The long difference only chooses the day; where its rounding crosses
    % midnight the day is moved by one day, back or forward, so sec stays in
    % [0, 86400) and never reaches into a leap second datetime cannot express.
    origin = modifiedJulianDateOrigin();
    day = floor(days(instant - origin));
    sec = seconds(instant - (origin + days(day)));

    late = sec < 0;
    day(late) = day(late) - 1;
    early = sec >= referenceSystem.iersConstants().secondsPerDay;
    day(early) = day(early) + 1;
    moved = late | early;
    sec(moved) = seconds(instant(moved) - (origin + days(day(moved))));

    epoch = referenceSystem.normalizeEpoch(struct( ...
        'day', day, ...
        'sec', sec, ...
        'scale', scaleInfo.name, ...
        'source', "datetimeToEpoch"));
end
