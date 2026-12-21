function threshold = zeroNormThreshold()
%ZERONORMTHRESHOLD Norm below which a quaternion or a rotation axis is refused.
%
%   threshold = zeroNormThreshold() returns 1e-12, the norm below which the
%   components of a quaternion or of a rotation axis are taken to be rounding
%   noise whose direction means nothing.
%
%   PACKAGE-PRIVATE, AND SHARED SO THAT ONE THRESHOLD HAS ONE HOME.
%   rotationFromQuaternion, invertQuaternion, normalizeQuaternion and
%   rotationFromAxisAngle each refuse a zero-norm input; they read the value
%   here instead of each holding its own copy of the literal.
%
% INPUT ARGUMENTS
%   None.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   threshold   1x1    double   -      1e-12. Dimensionless for a quaternion,
%                                      the unit of the axis for an axis.
%
% METHOD
%   A constant. It is far below the norm of any real attitude record or axis
%   (unit to about 1e-9 when read from a file or produced by an integrator),
%   and far above the norm that rounding alone can leave behind, so an input
%   below it is an uninitialised or gap-filled record, not a rotation.
%
% ACCURACY
%   Not applicable; a threshold, not a computed value.
%
% ERRORS
%   None.
%
% REFERENCES
%   None; see normalizeQuaternion.
%
% EXAMPLE
%   % Not called directly; see normalizeQuaternion and rotationFromAxisAngle.
%
% KEYWORDS
%   quaternion, norm, threshold, zero rotation, private
%
% See also NORMALIZEQUATERNION, ROTATIONFROMQUATERNION, INVERTQUATERNION,
%   ROTATIONFROMAXISANGLE.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 12:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    threshold = 1e-12;
end
