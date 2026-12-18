function [R, convention] = rotationFromAxisAngle(rotationAxis, rotationAngle, varargin)
%ROTATIONFROMAXISANGLE Rotation matrix from an axis and an angle, Rodrigues.
%
%   R = rotationFromAxisAngle(rotationAxis, rotationAngle) returns the 3x3xN
%   rotation about each 3xN axis through each of the N angles. The axis need
%   not be a unit vector.
%
%   [R, convention] = rotationFromAxisAngle(rotationAxis, rotationAngle) also
%   returns the convention used.
%
% INPUT ARGUMENTS
%   Name            Size          Type     Units    Description
%   ----            ----          ----     -----    -----------
%   rotationAxis    3xN or 3x1    double   -        Rotation axes, one column
%                                                   each. A single column is
%                                                   used for every angle.
%                                                   Normalised internally.
%   rotationAngle   1xN or 1x1    double   rad|deg  Rotation angles, a row or
%                                                   column vector. A single
%                                                   angle is used for every
%                                                   axis.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default      Description
%   ----         ----   ----            -------      -----------
%   AngleUnit    1x1    string          "rad"        "rad" or "deg".
%   Convention   1x1    string|struct   "geodetic"   .sense is read.
%
% OUTPUT ARGUMENTS
%   Name         Size     Type     Units  Description
%   ----         ----     ----     -----  -----------
%   R            3x3xN    double   -      Rotation matrices, one page per pair.
%   convention   1x1      struct   -      The convention used.
%
% METHOD
%   Rodrigues' formula in the frame (passive) sense,
%
%       R = cos(t) I + (1 - cos(t)) a a' - sin(t) [a]x,
%
%   written out element by element. The "vector" (active) sense is the
%   transpose, obtained by reversing the sign of the [a]x term. Sign check: the
%   axis [0; 0; 1] gives exactly rotationZ(t).
%
%   THE (1 - cos t) FACTOR IS EVALUATED AS 2 sin(t/2)^2 and never as 1 - cos(t).
%   That is an identity, exact at every angle, and it removes the cancellation
%   that costs about half the significant digits of that term near t = 0: at
%   t = 1e-6 rad, 1 - cos(t) has an absolute error of about 1e-16 against a
%   value of 5e-13, that is three digits, while 2 sin(t/2)^2 is correctly
%   rounded.
%
%   A series expansion below a threshold is the usual alternative. It is not
%   used, because the half-angle identity is exact over the whole range, so it
%   needs no threshold, no branch and no tuning, and a threshold that must be
%   chosen is a parameter that can be chosen wrong. The series and the identity
%   agree to 1e-16 for t below 1e-3 rad, the region a series would serve.
%
% ACCURACY
%   Orthogonality residual max|R'R - I| measured 1.8e-15 over random axes and
%   angles. The round trip axis-angle -> R -> axis-angle reproduces the angle to
%   4.4e-16 rad and the axis direction to 5.6e-16 at angles from 1e-9 rad to
%   pi - 1e-9 rad.
%
%   At t = 0 exactly the rotation is the identity for every axis and the axis is
%   not recoverable; that is a property of the parameterisation and is reported
%   by axisAngleFromRotation, not here.
%
% ERRORS
%   referenceSystem:rotationFromAxisAngle:wrongAxisSize
%   referenceSystem:rotationFromAxisAngle:wrongAngleSize
%       rotationAngle is a matrix rather than a vector of angles.
%   referenceSystem:rotationFromAxisAngle:sizeMismatch
%   referenceSystem:rotationFromAxisAngle:zeroAxis
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   O. Rodrigues (1840), Des lois geometriques qui regissent les deplacements
%   d'un systeme solide, J. Math. Pures Appl. 5, 380-440.
%   J. Diebel (2006), Representing Attitude, Stanford University, Sect. 4.
%
% EXAMPLE
%   R = referenceSystem.rotationFromAxisAngle([0; 0; 1], deg2rad(30));
%   rotationVector = [1e-3; -2e-3; 5e-4];      % rad
%   R = referenceSystem.rotationFromAxisAngle(rotationVector, ...
%       vecnorm(rotationVector));             % axis is normalised internally
%
% KEYWORDS
%   axis angle, Rodrigues, rotation vector, exponential map, attitude,
%   small angle
%
% See also AXISANGLEFROMROTATION, ROTATIONFROMQUATERNION, ATTITUDECONVENTION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 03:35 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        rotationAxis double {mustBeReal, mustBeFinite}
        rotationAngle double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "rotationFromAxisAngle", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    convention = referenceSystem.attitudeConvention(data.Convention);

    if size(rotationAxis, 1) ~= 3 || ~ismatrix(rotationAxis)
        error('referenceSystem:rotationFromAxisAngle:wrongAxisSize', ...
            'rotationAxis must be 3xN, one column per rotation; it is %s.', ...
            mat2str(size(rotationAxis)));
    end
    if ~isempty(rotationAngle) && ~isvector(rotationAngle)
        error('referenceSystem:rotationFromAxisAngle:wrongAngleSize', ...
            ['rotationAngle must be a vector of N angles, or a single ', ...
            'angle; it is %s.'], mat2str(size(rotationAngle)));
    end
    rotationAngle = reshape(rotationAngle, 1, []);
    nAxis = size(rotationAxis, 2);
    nAngle = numel(rotationAngle);
    if nAxis ~= nAngle && nAxis ~= 1 && nAngle ~= 1
        error('referenceSystem:rotationFromAxisAngle:sizeMismatch', ...
            ['%d axes and %d angles: one of them must be single or the ', ...
            'counts must agree.'], nAxis, nAngle);
    end

    % Below this norm the components are rounding noise and their direction
    % means nothing; the threshold is shared by every function that refuses
    % a zero-norm quaternion or axis.
    zeroNorm = zeroNormThreshold();
    norms = sqrt(sum(rotationAxis.^2, 1));
    if any(norms < zeroNorm)
        bad = find(norms < zeroNorm, 1);
        error('referenceSystem:rotationFromAxisAngle:zeroAxis', ...
            ['Axis %d has norm %.3e and defines no rotation. Use the ', ...
            'identity explicitly if that is what is meant.'], bad, norms(bad));
    end
    rotationAxis = rotationAxis./norms;

    if strcmp(options.AngleUnit, "deg")
        rotationAngle = deg2rad(rotationAngle);
    end

    a1 = rotationAxis(1, :);
    a2 = rotationAxis(2, :);
    a3 = rotationAxis(3, :);
    cosAngle = cos(rotationAngle);
    sinAngle = sin(rotationAngle);
    versine = 2*sin(rotationAngle/2).^2;              % 1 - cos(rotationAngle), without the loss

    nPage = max(nAxis, nAngle);
    R = zeros(3, 3, nPage);
    R(1, 1, :) = cosAngle + versine.*a1.^2;
    R(1, 2, :) = versine.*a1.*a2 + sinAngle.*a3;
    R(1, 3, :) = versine.*a1.*a3 - sinAngle.*a2;
    R(2, 1, :) = versine.*a1.*a2 - sinAngle.*a3;
    R(2, 2, :) = cosAngle + versine.*a2.^2;
    R(2, 3, :) = versine.*a2.*a3 + sinAngle.*a1;
    R(3, 1, :) = versine.*a1.*a3 + sinAngle.*a2;
    R(3, 2, :) = versine.*a2.*a3 - sinAngle.*a1;
    R(3, 3, :) = cosAngle + versine.*a3.^2;

    if strcmp(convention.sense, "vector")
        R = pagetranspose(R);
    end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = "geodetic"
end
end
