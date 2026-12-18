function firstEpoch = firstEntryOfEpoch(normalizedEpoch)
%FIRSTENTRYOFEPOCH The first entry of a normalised epoch struct, as an epoch.
%
%   firstEpoch = firstEntryOfEpoch(normalizedEpoch) returns the epoch struct
%   holding only the first of the N epochs of normalizedEpoch, with its .scale
%   and .source unchanged. It is the origin from which the attitude functions
%   measure every interval with secondsBetween.
%
%   PACKAGE-PRIVATE. The common step of interpolateQuaternions,
%   integrateAttitude and integrateAttitudeIncrements, each of which first
%   checks the epoch count against its own data, with its own message.
%
% INPUT ARGUMENTS
%   Name              Size   Type     Units  Description
%   ----              ----   ----     -----  -----------
%   normalizedEpoch   1x1    struct   -      Epoch struct from normalizeEpoch,
%                                            N >= 1 entries.
%
% OUTPUT ARGUMENTS
%   Name         Size   Type     Units  Description
%   ----         ----   ----     -----  -----------
%   firstEpoch   1x1    struct   -      The same struct cut to its first
%                                       entry: .day and .sec scalar.
%
% METHOD
%   Indexing only: .day and .sec are replaced by their first elements.
%
% ACCURACY
%   Exact; no arithmetic.
%
% ERRORS
%   None; the callers validate.
%
% REFERENCES
%   None; see secondsBetween.
%
% EXAMPLE
%   % Not called directly; see integrateAttitude.
%
% KEYWORDS
%   epoch, origin, attitude, private
%
% See also INTERPOLATEQUATERNIONS, INTEGRATEATTITUDE, INTEGRATEATTITUDEINCREMENTS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 12:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    firstEpoch = normalizedEpoch;
    firstEpoch.day = normalizedEpoch.day(1);
    firstEpoch.sec = normalizedEpoch.sec(1);
end
