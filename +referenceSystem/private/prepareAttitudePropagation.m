function [startQuaternion, stepSeconds, sampleTime] = prepareAttitudePropagation( ...
        initialQuaternion, epoch, firstEpoch, convention, functionName)
%PREPAREATTITUDEPROPAGATION Step lengths and start attitude of a propagation.
%
%   [startQuaternion, stepSeconds, sampleTime] = prepareAttitudePropagation(
%   initialQuaternion, epoch, firstEpoch, convention, functionName)
%
%   PACKAGE-PRIVATE. The common prologue of integrateAttitude and
%   integrateAttitudeIncrements: the intervals between the epochs, the refusal
%   of a non-increasing series, and the start attitude brought into the
%   internal scalar-first convention at unit norm. Each caller validates the
%   sizes of its own arguments first, because those messages differ.
%
% INPUT ARGUMENTS
%   Name                Size   Type     Units  Description
%   ----                ----   ----     -----  -----------
%   initialQuaternion   4x1    double   -      Attitude at the first epoch, rows
%                                              ordered by the convention.
%   epoch               1x1    struct   -      Epoch struct, N entries.
%   firstEpoch          1x1    struct   -      The first entry of epoch,
%                                              normalised (firstEntryOfEpoch).
%   convention          1x1    struct   -      Validated caller convention;
%                                              .quaternionOrder is read.
%   functionName        1x1    string   -      Public caller, for the identifier.
%
% OUTPUT ARGUMENTS
%   Name              Size      Type     Units  Description
%   ----              ----      ----     -----  -----------
%   startQuaternion   4x1       double   -      Unit, scalar first, q0 >= 0
%                                               (normalizeQuaternion's sign).
%   stepSeconds       1x(N-1)   double   s      Interval lengths, all positive.
%   sampleTime        1xN       double   s      Seconds after the first epoch.
%
% METHOD
%   The intervals come from secondsBetween, so a series in a leap-bearing
%   scale that crosses a leap second is refused there. The start attitude is
%   normalised by normalizeQuaternion in the internal convention.
%
% ACCURACY
%   Not applicable; no arithmetic beyond secondsBetween and the normalisation.
%
% ERRORS
%   referenceSystem:<caller>:epochsNotIncreasing
%   referenceSystem:addSeconds:leapSecondCrossed
%
% REFERENCES
%   None; see integrateAttitude.
%
% EXAMPLE
%   % Not called directly; see integrateAttitude.
%
% KEYWORDS
%   attitude, propagation, epoch, quaternion, private
%
% See also INTEGRATEATTITUDE, INTEGRATEATTITUDEINCREMENTS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 12:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    sampleTime = reshape(referenceSystem.secondsBetween(firstEpoch, epoch), 1, []);

    stepSeconds = diff(sampleTime);
    if any(stepSeconds <= 0)
        bad = find(stepSeconds <= 0, 1);
        error(sprintf('referenceSystem:%s:epochsNotIncreasing', functionName), ...
            ['Sample epochs must be strictly increasing; sample %d is ', ...
            '%.9f s and sample %d is %.9f s after the first.'], bad, ...
            sampleTime(bad), bad+1, sampleTime(bad+1));
    end

    startQuaternion = initialQuaternion;
    if strcmp(convention.quaternionOrder, "scalarLast")
        startQuaternion = startQuaternion([4 1 2 3]);
    end
    startQuaternion = referenceSystem.normalizeQuaternion(startQuaternion, ...
        'Convention', referenceSystem.attitudeConvention());
end
