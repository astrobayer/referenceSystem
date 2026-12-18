function [q, convention] = normalizeQuaternion(q, varargin)
%NORMALIZEQUATERNION Unit norm and a consistent sign for a quaternion series.
%
%   q = normalizeQuaternion(q) scales each of the 4xN quaternions to unit norm
%   and fixes the sign so that the scalar part is non-negative.
%
%   [q, convention] = normalizeQuaternion(q) also returns the convention.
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
%   q            4xN    double   -      Unit quaternions with scalar part >= 0.
%   convention   1x1    struct   -      The convention used.
%
% METHOD
%   Two separate jobs, both of which have to be done somewhere and neither of
%   which is arithmetic on the rotation.
%
%   UNIT NORM. A quaternion drifts off the unit sphere through integration or
%   through interpolation. The rotation it then represents is scaled by the
%   square of the norm, so the matrix is no longer orthogonal and its transpose
%   is no longer its inverse.
%
%   CONSISTENT SIGN. q and -q are the same rotation, so nothing downstream that
%   only builds a matrix can tell them apart - but everything that treats the
%   quaternion as a point in R4 can. A sign flip in the middle of a series is a
%   jump to the opposite point of the unit sphere: it sends an interpolation
%   the long way round (up to 360 degrees of fictitious rotation, see
%   interpolateQuaternions) and corrupts any difference and any filter
%   innovation, while it is invisible in the attitude itself. The rule
%   applied here is q0 >= 0, the same rule quaternionFromRotation applies; both
%   call one package-private helper, tie-break included, so the two agree by
%   construction.
%
%   The rule cannot fix a series that is already discontinuous in a different
%   way; it makes every quaternion lie in the same half of the sphere, which is
%   what an interpolator needs. It is applied per column and is exact: negating
%   a double changes only the sign bit.
%
% ACCURACY
%   The norm after scaling differs from unity by at most one unit in the last
%   place, measured 2.2e-16. The direction is unchanged to the same order; the
%   rotation the quaternion represents is not touched.
%
%   A quaternion with q0 exactly zero is a rotation of exactly 180 degrees and
%   is the one case where the sign rule cannot choose. The tie is broken on the
%   first nonzero component in the order q1, q2, q3, which is documented rather
%   than arbitrary so that two callers agree.
%
% ERRORS
%   referenceSystem:normalizeQuaternion:wrongQuaternionSize
%   referenceSystem:normalizeQuaternion:zeroQuaternion
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   M. D. Shuster (1993), A Survey of Attitude Representations, JAS 41(4).
%
% EXAMPLE
%   qFromFile = [-0.7; 0.1; 0.1; 0.75];     % off unit norm, negative q0
%   q = referenceSystem.normalizeQuaternion(qFromFile);
%
% KEYWORDS
%   quaternion, normalisation, unit norm, sign convention, double cover,
%   attitude series
%
% See also QUATERNIONFROMROTATION, INVERTQUATERNION, MULTIPLYQUATERNIONS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 03:10 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        q double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "normalizeQuaternion", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    convention = referenceSystem.attitudeConvention(data.Convention);

    if size(q, 1) ~= 4 || ~ismatrix(q)
        error('referenceSystem:normalizeQuaternion:wrongQuaternionSize', ...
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
        error('referenceSystem:normalizeQuaternion:zeroQuaternion', ...
            'Quaternion %d has norm %.3e and cannot be normalised.', ...
            bad, norms(bad));
    end
    q = q./norms;

    if strcmp(convention.quaternionOrder, "scalarLast")
        scalarRow = 4;
        vectorRow = [1 2 3];
    else
        scalarRow = 1;
        vectorRow = [2 3 4];
    end

    q = applyQuaternionSignRule(q, scalarRow, vectorRow);
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = "geodetic"
end
end
