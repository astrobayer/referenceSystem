function [q, convention] = invertQuaternion(q, varargin)
%INVERTQUATERNION Inverse of a unit quaternion, its conjugate.
%
%   q = invertQuaternion(q) returns the inverse of each of the 4xN quaternions,
%   that is the quaternion of the inverse rotation.
%
%   [q, convention] = invertQuaternion(q) also returns the convention.
%
% INPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   q      4xN    double   -      Quaternions, one column each, in the row order
%                                 named by the convention.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default      Description
%   ----         ----   ----            -------      -----------
%   Convention   1x1    string|struct   "geodetic"   .quaternionOrder is read.
%
% OUTPUT ARGUMENTS
%   Name         Size   Type     Units  Description
%   ----         ----   ----     -----  -----------
%   q            4xN    double   -      Inverse quaternions, unit norm, scalar
%                                       part non-negative.
%   convention   1x1    struct   -      The convention used.
%
% METHOD
%   For a unit quaternion the inverse is the conjugate: the scalar part is kept
%   and the vector part is negated. The input is normalised first, so what is
%   returned is the inverse of the normalised quaternion, q*/|q|, of unit norm:
%   the inverse ROTATION, exactly. It is not the algebraic inverse q*/|q|^2 of
%   a non-unit input, whose norm would be 1/|q|.
%
%   THE CONJUGATE IS THE SAME UNDER BOTH PRODUCTS. Hamilton and Shuster differ
%   in the sign of the cross-product term of the product, not in the conjugate,
%   so this function needs no product branch. Like the quaternion-matrix maps
%   (rotationFromQuaternion, quaternionFromRotation), the conjugate does not
%   depend on .product; only multiplyQuaternions does.
%
%   Negating the vector part flips the sign convention when the scalar part is
%   zero, so normalizeQuaternion's tie-break is applied again on the way out and
%   the result is always in canonical form.
%
% ACCURACY
%   Exact: negation and division by a norm. The round trip
%   q -> inverse -> inverse reproduces the input to 2.2e-16, and
%   multiplyQuaternions(q, invertQuaternion(q)) gives the identity quaternion
%   to 2.8e-16.
%
% ERRORS
%   referenceSystem:invertQuaternion:wrongQuaternionSize
%   referenceSystem:invertQuaternion:zeroQuaternion
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   M. D. Shuster (1993), A Survey of Attitude Representations, JAS 41(4).
%
% EXAMPLE
%   qNavigationToBody = [cos(0.4); 0; 0; sin(0.4)];   % 0.8 rad about z
%   qBodyToNavigation = referenceSystem.invertQuaternion(qNavigationToBody);
%
% KEYWORDS
%   quaternion, inverse, conjugate, attitude, Hamilton, Shuster
%
% See also MULTIPLYQUATERNIONS, NORMALIZEQUATERNION, INVERTROTATION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 03:15 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        q double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "invertQuaternion", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    convention = referenceSystem.attitudeConvention(data.Convention);

    if size(q, 1) ~= 4 || ~ismatrix(q)
        error('referenceSystem:invertQuaternion:wrongQuaternionSize', ...
            'q must be 4xN, one column per quaternion; it is %s.', ...
            mat2str(size(q)));
    end

    % Below this norm the components are rounding noise and their direction
    % means nothing; the threshold is shared by every function that refuses
    % a zero-norm quaternion or axis.
    zeroNorm = zeroNormThreshold();
    norms = sqrt(sum(q.^2, 1));
    if any(norms < zeroNorm)
        bad = find(norms < zeroNorm, 1);
        error('referenceSystem:invertQuaternion:zeroQuaternion', ...
            'Quaternion %d has norm %.3e and has no inverse.', bad, norms(bad));
    end

    if strcmp(convention.quaternionOrder, "scalarLast")
        vectorRow = [1 2 3];
    else
        vectorRow = [2 3 4];
    end

    q = q./norms;
    q(vectorRow, :) = -q(vectorRow, :);
    q = referenceSystem.normalizeQuaternion(q, 'Convention', convention);
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = "geodetic"
end
end
