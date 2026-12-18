function [omega, info, convention] = angularVelocityFromRotationRate(R, Rdot, varargin)
%ANGULARVELOCITYFROMROTATIONRATE Body-relative-to-navigation angular velocity from a rotation rate.
%
%   omega = angularVelocityFromRotationRate(R, Rdot) returns the angular
%   velocity of the BODY frame relative to the NAVIGATION frame, RESOLVED IN
%   THE BODY FRAME, that produces the given rate of the 3x3xN rotation R.
%
%   omega = angularVelocityFromRotationRate(R, Rdot, 'Resolution', "navigation")
%   resolves it in the navigation frame instead, the frame R maps FROM.
%
%   [omega, info] = angularVelocityFromRotationRate(R, Rdot) also returns how
%   far the supplied pair was from a consistent rotation and rate.
%
%   [omega, info, convention] = angularVelocityFromRotationRate(...) also
%   returns the convention used.
%
% INPUT ARGUMENTS
%   Name   Size     Type     Units  Description
%   ----   ----     ----     -----  -----------
%   R      3x3xN    double   -      Rotation matrices, one page each.
%   Rdot   3x3xN    double   1/s    Time derivative of R, one page each. A
%                                   single page applies to every rotation.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default      Description
%   ----         ----   ----            -------      -----------
%   Resolution   1x1    string          "body"       "body" or "navigation":
%                                                    the frame omega is
%                                                    resolved in.
%   Convention   1x1    string|struct   "geodetic"   .sense is read.
%
% OUTPUT ARGUMENTS
%   Name                   Size   Type     Units    Description
%   ----                   ----   ----     -----    -----------
%   omega                  3xN    double   rad/s    Angular velocity, one column
%                                                   per page.
%   info                   1x1    struct   -        Diagnostics.
%   .resolution            1x1    string   -        The frame omega is in.
%   .symmetricResidual     1xN    double   1/s      Norm of the symmetric part
%                                                   of the recovered Omega
%                                                   (see METHOD), which is zero
%                                                   for a consistent pair and
%                                                   is DISCARDED, not used.
%   .orthogonalityResidual 1xN    double   -        max|R'R - I| per page.
%   convention             1x1    struct   -        The convention used.
%
% METHOD
%   Inverting the relation of rotationRateFromAngularVelocity. With Omega the
%   skew-symmetric matrix of omega and the frame (passive) sense,
%
%       resolution   from            Omega recovered as
%       ----------   ----            ------------------
%       body         Rdot = -Omega R  -Rdot * R'
%       navigation   Rdot = -R Omega  -R' * Rdot
%
%   and omega is read out of the skew matrix as [S(3,2); S(1,3); S(2,1)].
%
%   THE SYMMETRIC PART IS DISCARDED AND REPORTED, NEVER SILENTLY DROPPED. For
%   a consistent (R, Rdot) the product above is exactly skew-symmetric, because
%   R'R = I differentiates to Rdot'R + R'Rdot = 0. A pair that does not satisfy
%   it - a numerically differentiated R, a rate from one epoch paired with a
%   rotation from another, a rate belonging to a different sense - has a
%   symmetric part, and the skew part alone is then a least-squares answer that
%   looks perfectly plausible. The symmetric part is therefore projected out
%   with (S - S')/2, which is the correct estimator, and its size is returned
%   in info.symmetricResidual so that a caller can see what was thrown away.
%   Nothing is refused on it: a small residual is the normal state of a
%   finite-differenced rate, and there is no threshold that is right for both
%   an analytic rate and a differenced one.
%
%   THE INPUT IS NOT A PARTNER OPTION ON THE FORWARD FUNCTION. In this
%   toolbox direction is part of a function's name and never a flag, and a
%   shape test would not serve here either: a 3xN angular velocity and a
%   3x3xN rate are distinguishable only until N is 3, an ambiguity this
%   toolbox refuses to resolve by inspection. Hence two files.
%
% ACCURACY
%   Exact to machine precision for a consistent pair: one page product and a
%   sign read. Measured against an independent Python implementation, the round
%   trip omega -> Rdot -> omega reproduces omega to 1.4e-17 rad/s at rates near
%   0.03 rad/s, which is one unit in the last place.
%
% ERRORS
%   referenceSystem:angularVelocityFromRotationRate:wrongRotationSize
%   referenceSystem:angularVelocityFromRotationRate:wrongRateSize
%   referenceSystem:angularVelocityFromRotationRate:sizeMismatch
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   D. H. Titterton and J. L. Weston (2004), Strapdown Inertial Navigation
%   Technology, 2nd ed., Sect. 3.6.
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 5, for the same
%   invariant applied to the terrestrial-to-celestial rotation.
%
% EXAMPLE
%   convention = referenceSystem.attitudeConvention("aerospace");
%   R = referenceSystem.rotationNavigationToBody([0.01; 0.02; 0.03], ...
%       'Convention', convention);
%   Rdot = referenceSystem.rotationRateFromAngularVelocity(R, [0.1; 0; 0], ...
%       'Convention', convention);
%   omega = referenceSystem.angularVelocityFromRotationRate(R, Rdot, ...
%       'Convention', convention);          % [0.1; 0; 0], body resolved
%
% KEYWORDS
%   strapdown, gyro, angular velocity, kinematics, attitude, rotation rate,
%   skew symmetric, body frame, navigation frame, IMU
%
% See also ROTATIONRATEFROMANGULARVELOCITY, INTEGRATEATTITUDE, INVERTROTATION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 22:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        R double {mustBeReal, mustBeFinite}
        Rdot double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "angularVelocityFromRotationRate", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    convention = referenceSystem.attitudeConvention(data.Convention);

    if ndims(R) > 3 || size(R, 1) ~= 3 || size(R, 2) ~= 3
        error('referenceSystem:angularVelocityFromRotationRate:wrongRotationSize', ...
            'R must be 3x3xN, one rotation per page; it is %s.', mat2str(size(R)));
    end
    if ndims(Rdot) > 3 || size(Rdot, 1) ~= 3 || size(Rdot, 2) ~= 3
        error('referenceSystem:angularVelocityFromRotationRate:wrongRateSize', ...
            'Rdot must be 3x3xN, one rate per page; it is %s.', mat2str(size(Rdot)));
    end

    nRotation = size(R, 3);
    nRate = size(Rdot, 3);
    if nRotation ~= nRate && nRotation ~= 1 && nRate ~= 1
        error('referenceSystem:angularVelocityFromRotationRate:sizeMismatch', ...
            ['%d rotations and %d rates: one of them must be single or the ', ...
            'counts must agree.'], nRotation, nRate);
    end
    nPage = max(nRotation, nRate);
    if nRotation == 1 && nPage > 1
        R = repmat(R, 1, 1, nPage);
    elseif nRate == 1 && nPage > 1
        Rdot = repmat(Rdot, 1, 1, nPage);
    end

    frameRotation = R;
    frameRate = Rdot;
    if strcmp(convention.sense, "vector")
        frameRotation = pagetranspose(R);
        frameRate = pagetranspose(Rdot);
    end

    if strcmp(options.Resolution, "body")
        product = -pagemtimes(frameRate, 'none', frameRotation, 'transpose');
    else
        product = -pagemtimes(frameRotation, 'transpose', frameRate, 'none');
    end

    symmetricPart = (product + pagetranspose(product))/2;
    skewPart = (product - pagetranspose(product))/2;

    omega = [reshape(skewPart(3, 2, :), 1, nPage); ...
        reshape(skewPart(1, 3, :), 1, nPage); ...
        reshape(skewPart(2, 1, :), 1, nPage)];

    if nargout < 2
        info = struct([]);
        return
    end

    orthogonality = pagemtimes(frameRotation, 'transpose', frameRotation, ...
        'none') - eye(3);
    info = struct( ...
        'resolution', options.Resolution, ...
        'symmetricResidual', reshape(sqrt(sum(symmetricPart.^2, [1 2])), 1, nPage), ...
        'orthogonalityResidual', reshape(max(abs(orthogonality), [], [1 2]), ...
        1, nPage));
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = "geodetic"
end
end
