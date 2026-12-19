function rejectLeapCrossing(epoch, offset, functionName)
%REJECTLEAPCROSSING Error if an interval on UTC or GLONASS spans a leap second.
%
%   rejectLeapCrossing(epoch, offset, functionName) raises
%   referenceSystem:<functionName>:leapSecondCrossed when any interval from
%   epoch to epoch + offset contains the insertion of a leap second, and
%   returns nothing otherwise.
%
%   PACKAGE-PRIVATE, AND THE ONE IMPLEMENTATION OF THE LEAP-CROSSING RULE.
%   addSeconds and secondsBetween both apply it to a leap-bearing epoch: a
%   count of UTC or GLONASS seconds across an inserted second is not elapsed
%   proper time, so either answer would be one second wrong.
%
%   IT VALIDATES NOTHING. epoch must already be normalised and in UTC or
%   GLONASS, and offset an Nx1 double with one value per entry of epoch.
%
% INPUT ARGUMENTS
%   Name           Size   Type     Units  Description
%   ----           ----   ----     -----  -----------
%   epoch          1x1    struct   -      Normalised epoch, N entries, scale
%                                         UTC or GLONASS. Not checked.
%   offset         Nx1    double   s      Interval length per entry, in
%                                         seconds of epoch.scale.
%   functionName   1x1    char     -      Public function the identifier
%                                         names, the one the caller called.
%
% OUTPUT ARGUMENTS
%   (none)
%
% METHOD
%   The interval is expressed in UTC days. GLONASS runs three hours ahead of
%   UTC (iersConstants.glonassMinusUtc), so its epochs are shifted back before
%   the day numbers are compared; without that shift a leap second falling at
%   03:00 GLONASS would be attributed to the wrong day. An interval crosses a
%   step when the step day lies in (startDay, endDay] for a forward interval,
%   or the mirror for a backward one.
%
% ACCURACY
%   Not applicable; the function decides and computes no returned quantity.
%
% ERRORS
%   referenceSystem:<functionName>:leapSecondCrossed, built from the caller's
%   name so that the identifier names the public function.
%
% REFERENCES
%   ITU-R TF.460-6 (UTC leap seconds).
%
% EXAMPLE
%   % Callable only from inside +referenceSystem:
%   epoch = referenceSystem.daySecondToEpoch([57753 86399], "UTC");
%   rejectLeapCrossing(epoch, 2, 'addSeconds');   % raises leapSecondCrossed
%
% KEYWORDS
%   leap second, UTC, GLONASS, interval, epoch arithmetic
%
% See also ADDSECONDS, SECONDSBETWEEN, LEAPSECONDTABLE.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 12:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    constants = referenceSystem.iersConstants();
    secondsPerDay = constants.secondsPerDay;

    utcSecond = epoch.sec;
    if epoch.scale == "GLONASS"
        utcSecond = utcSecond - constants.glonassMinusUtc;
    end
    startDay = epoch.day + floor(utcSecond/secondsPerDay);
    endDay = epoch.day + floor((utcSecond + offset)/secondsPerDay);

    leapTable = referenceSystem.leapSecondTable("list");
    stepDay = leapTable.stepDay;

    low = min(startDay, endDay);
    high = max(startDay, endDay);
    crossed = false(size(startDay));
    for k = 1:numel(stepDay)
        crossed = crossed | (stepDay(k) > low & stepDay(k) <= high);
    end

    if any(crossed)
        first = find(crossed, 1);
        error(sprintf('referenceSystem:%s:leapSecondCrossed', functionName), ...
            ['%d of %d intervals span a leap-second insertion, so seconds of ', ...
            '%s are not seconds of proper time across them; index %d is the ', ...
            'first. Convert to TAI with convertTimeScale, do the arithmetic ', ...
            'there, and convert back.'], sum(crossed), numel(crossed), ...
            epoch.scale, first);
    end
end
