function q = applyQuaternionSignRule(q, scalarRow, vectorRow)
%APPLYQUATERNIONSIGNRULE Canonical quaternion sign: scalar part non-negative.
%
%   q = applyQuaternionSignRule(q, scalarRow, vectorRow)
%
%   PACKAGE-PRIVATE, AND SHARED SO THAT ONE RULE HAS ONE HOME.
%   normalizeQuaternion and quaternionFromRotation both promise the same sign,
%   and while each held its own copy of the rule the two copies disagreed: only
%   one of them broke the tie at a scalar part of exactly zero, so an exact
%   180 degree rotation could come back with either sign.
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   q           4xN    double   -      Quaternions, one column each, in either
%                                      row order. Not rescaled.
%   scalarRow   1x1    double   -      Row holding the scalar part q0, 1 or 4.
%   vectorRow   1x3    double   -      Rows holding q1, q2, q3, in that order.
%
% OUTPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   q      4xN    double   -      The same quaternions, each column negated
%                                 where the rule asks for it.
%
% METHOD
%   A column is negated when its scalar part is negative. When the scalar part
%   is exactly zero - a rotation of exactly 180 degrees, where q and -q both
%   have q0 = 0 - the column is negated when the first nonzero component in the
%   order q1, q2, q3 is negative. The tie-break is documented rather than
%   arbitrary so that every function applying it agrees.
%
% ACCURACY
%   Exact: negating a double changes only its sign bit.
%
% ERRORS
%   None; the callers validate.
%
% REFERENCES
%   M. D. Shuster (1993), A Survey of Attitude Representations, JAS 41(4).
%
% EXAMPLE
%   % Not called directly; see normalizeQuaternion and quaternionFromRotation.
%
% KEYWORDS
%   quaternion, sign convention, double cover, private
%
% See also NORMALIZEQUATERNION, QUATERNIONFROMROTATION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 12:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    negate = q(scalarRow, :) < 0;
    tie = q(scalarRow, :) == 0;
    if any(tie)
        firstNonzero = zeros(1, sum(tie));
        vectorPart = q(vectorRow, tie);
        % Backwards over q3, q2, q1: the last write wins, so the component
        % that survives in firstNonzero is the FIRST nonzero one.
        for row = 3:-1:1
            firstNonzero(vectorPart(row, :) ~= 0) = vectorPart(row, ...
                vectorPart(row, :) ~= 0);
        end
        negate(tie) = firstNonzero < 0;
    end
    q(:, negate) = -q(:, negate);
end
