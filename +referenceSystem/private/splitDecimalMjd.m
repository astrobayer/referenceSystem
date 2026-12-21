function [day, sec] = splitDecimalMjd(mjd)
%SPLITDECIMALMJD Split a decimal MJD into integer day and seconds of day.
%
%   [day, sec] = splitDecimalMjd(mjd) returns floor(mjd) and the remainder
%   of mjd past 0h of that day, in seconds, so that day + sec/86400
%   reproduces mjd to the resolution of the input.
%
%   PACKAGE-PRIVATE, AND THE ONE PLACE A DECIMAL MJD IS SPLIT. mjdToEpoch
%   splits its input with it, and j2000SecondsToEpoch, epochTo and
%   j2000NanosecondSpan split the J2000.0 constant of iersConstants with it, so
%   the origin of the split representation is formed the same way everywhere.
%
% INPUT ARGUMENTS
%   Name     Size   Type     Units  Description
%   ----     ----   ----     -----  -----------
%   mjd      Nx1    double   d      Decimal Modified Julian Dates, in whatever
%                                   time scale the caller means. Not checked.
%
% OUTPUT ARGUMENTS
%   Name     Size   Type     Units  Description
%   ----     ----   ----     -----  -----------
%   day      Nx1    double   d      floor(mjd), the MJD at 0h of that day.
%   sec      Nx1    double   s      (mjd - day)*86400, seconds since that 0h.
%
% METHOD
%   day = floor(mjd) and sec = (mjd - day)*86400, with 86400 taken from
%   iersConstants.secondsPerDay. The subtraction is exact, because day and mjd
%   lie within one binade of each other, so the only rounding is that of the
%   final multiplication.
%
% ACCURACY
%   The split adds at most one rounding of the product, a relative 1.1e-16 of a
%   value below 86400. It cannot recover resolution the decimal MJD has already
%   lost: near MJD 60000 one unit in the last place of mjd is 0.63 us.
%
% ERRORS
%   (none)
%
% REFERENCES
%   Handover section B.3 (the epoch struct).
%
% EXAMPLE
%   % Callable only from inside +referenceSystem:
%   [day, sec] = splitDecimalMjd(51544.5);   % J2000.0
%   assert(day == 51544 && sec == 43200);
%
% KEYWORDS
%   MJD, epoch, seconds of day, split precision
%
% See also MJDTOEPOCH, J2000SECONDSTOEPOCH, EPOCHTO, IERSCONSTANTS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 12:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    day = floor(mjd);
    sec = (mjd - day)*referenceSystem.iersConstants().secondsPerDay;
end
