function rotation = pageFrameRotation(axis, angle)
%PAGEFRAMEROTATION Frame rotations about one coordinate axis, one page per angle.
%
%   rotation = pageFrameRotation(axis, angle)
%
%   PACKAGE-PRIVATE. rotationItrsToGcrsPartials and rotationIcrfToBodyFixed
%   both need stacks of elementary rotations with a sense that does NOT follow
%   attitudeConvention(), and each had its own copy of the matrices. They live
%   here so that the copies cannot drift apart.
%
% INPUT ARGUMENTS
%   Name    Size   Type     Units  Description
%   ----    ----   ----     -----  -----------
%   axis    1x1    char     -      'x', 'y' or 'z'.
%   angle   any    double   rad    Rotation angles, N of them in any shape;
%                                  page k uses angle(k).
%
% OUTPUT ARGUMENTS
%   Name       Size    Type     Units  Description
%   ----       ----    ----     -----  -----------
%   rotation   3x3xN   double   -      Frame (passive) rotations.
%
% METHOD
%   The SOFA sense of iauRx, iauRy and iauRz, the same as rsRotationX/Y/Z in
%   mex/rsCore.c: a frame rotation by +theta about z is
%
%     [ cos  sin  0 ; -sin  cos  0 ; 0  0  1 ]
%
%   and correspondingly about x and y. The sense is fixed here, independent of
%   attitudeConvention(), because the callers implement frames defined by
%   external conventions (IERS, WGCCRE) that no session setting may change.
%
% ACCURACY
%   Each element is cos or sin of the input, correctly rounded by the math
%   library; nothing is accumulated.
%
% ERRORS
%   None. Every caller passes a literal axis.
%
% REFERENCES
%   IAU SOFA release 20231011, iauRx, iauRy, iauRz.
%
% EXAMPLE
%   % Not called directly; see rotationItrsToGcrsPartials.
%
% KEYWORDS
%   rotation, elementary rotation, page, frame rotation, private
%
% See also ROTATIONX, ROTATIONY, ROTATIONZ.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 14:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    n = numel(angle);
    c = reshape(cos(angle), 1, 1, n);
    s = reshape(sin(angle), 1, 1, n);
    o = zeros(1, 1, n);
    one = ones(1, 1, n);

    switch axis
        case 'x'
            rotation = [one, o, o; o, c, s; o, -s, c];
        case 'y'
            rotation = [c, o, -s; o, one, o; s, o, c];
        otherwise % 'z'
            rotation = [c, s, o; -s, c, o; o, o, one];
    end
end
