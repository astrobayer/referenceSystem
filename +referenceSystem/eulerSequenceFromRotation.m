function [angles, info] = eulerSequenceFromRotation(R, varargin)
%EULERSEQUENCEFROMROTATION Euler angles of a rotation, all twelve sequences.
%
%   angles = eulerSequenceFromRotation(R) extracts the 3xN Euler angles of the
%   3x3xN rotation for the sequence and rotation type named by the convention.
%
%   [angles, info] = eulerSequenceFromRotation(R) also reports the convention
%   that was used and which pages were at gimbal lock.
%
% INPUT ARGUMENTS
%   Name   Size     Type     Units  Description
%   ----   ----     ----     -----  -----------
%   R      3x3xN    double   -      Rotation matrices, one page per angle set.
%                                   Orthogonality is assumed, not checked; see
%                                   METHOD.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name            Size   Type            Default      Description
%   ----            ----   ----            -------      -----------
%   AngleUnit       1x1    string          "rad"        Unit of the output.
%   Convention      1x1    string|struct   "geodetic"   .sequence,
%                                                       .rotationType, .sense.
%   LockTolerance   1x1    double          1e-7         Gimbal-lock threshold,
%                                                       dimensionless: compared
%                                                       with the cosine
%                                                       (Tait-Bryan) or sine
%                                                       (proper Euler) of the
%                                                       second angle. Not an
%                                                       angle; AngleUnit does
%                                                       not apply to it.
%
% OUTPUT ARGUMENTS
%   Name            Size   Type      Units    Description
%   ----            ----   ----      -----    -----------
%   angles          3xN    double    rad|deg  Angles in the order the sequence
%                                             names the axes. The second angle
%                                             lies in [-pi/2, pi/2] for a
%                                             Tait-Bryan sequence and in [0, pi]
%                                             for a proper Euler sequence; the
%                                             other two lie in (-pi, pi]. With
%                                             AngleUnit "deg" the ranges are
%                                             [-90, 90], [0, 180] and
%                                             (-180, 180].
%   info            1x1    struct    -        Diagnostics.
%   .convention     1x1    struct    -        The convention actually used.
%   .gimbalLock     1xN    logical   -        True where the page was singular.
%   .lockCount      1x1    double    -        Number of pages at gimbal lock.
%   .lockTolerance  1x1    double    -        Threshold that was applied,
%                                             dimensionless as LockTolerance.
%
% METHOD
%   ONE ALGORITHM COVERS ALL TWELVE SEQUENCES, driven by three integers: the
%   axis indices i and j of the first two rotations (iAxis and jAxis in the
%   code), and the parity p of the permutation (i,j,k) (paritySign in the
%   code), which is +1 when (i,j,k) is a cyclic permutation of (1,2,3) and -1
%   otherwise. Writing the extrinsic case, R = A_i(a1) A_j(a2) A_k(a3), the
%   extraction is
%
%     Tait-Bryan (i,j,k all different)      proper Euler (i,j,i)
%       a2 = atan2(-p*R(i,k), c)              a2 = atan2(s, R(i,i))
%       a1 = atan2( p*R(j,k), R(k,k))         a1 = atan2(R(j,i),  p*R(k,i))
%       a3 = atan2( p*R(i,j), R(i,i))         a3 = atan2(R(i,j), -p*R(i,k))
%       c  = hypot(R(j,k), R(k,k))            s  = hypot(R(j,i), R(k,i))
%
%   with k the remaining axis in the proper-Euler case. At gimbal lock to
%   rounding, c or s at or below 4*eps, a3 is set to zero and a1 is replaced by
%
%       a1 = atan2(b*R(j,i), R(j,j))          a1 = atan2(p*b*R(j,k), R(j,j))
%
%   where b is the sign of sin(a2) (Tait-Bryan) or of cos(a2) (proper Euler),
%   taken as +1 where that is exactly zero. The intrinsic case is
%   the same extraction on the reversed sequence with the angles reversed, which
%   is the exact identity used by rotationFromEulerSequence. Both branches and
%   both parities were verified against an independent Python implementation
%   over 400 random angle sets per sequence per rotation type before this
%   function was written; that check found a sign error in the proper-Euler
%   singular branch that no round-trip test would have exposed, because the
%   matrix it rebuilt was still orthogonal.
%
%   GIMBAL LOCK IS DETECTED, NOT SMOOTHED OVER. At the singular second angle -
%   plus or minus 90 degrees for a Tait-Bryan sequence, 0 or 180 degrees for a
%   proper Euler one - the first and third rotation axes coincide and only their
%   sum or difference is determined by R. Where c or s is zero to rounding
%   (at or below 4*eps) the conventional resolution is applied in the
%   extrinsic order above: a3 is set to zero and the whole of the determined
%   combination is assigned to a1. Between that and LockTolerance the page is
%   flagged and warned about but keeps the generic angles, whose split is
%   ill-determined (sensitive as eps/c) and whose rebuild is exact; until 7.1.0
%   it took the zero assignment there too, which rebuilt R only to 2*c. FOR AN
%   INTRINSIC SEQUENCE, THE DEFAULT, THE ANGLES ARE THEN REVERSED, so it is the
%   FIRST returned angle that is zero and the third that carries the
%   combination; for intrinsic ZYX
%   that is yaw = 0 with the combination in roll. The rebuilt matrix is exactly
%   the input either way, so a round trip through this function is still
%   correct; what is lost is only the split, and the loss is reported rather
%   than hidden. One warning is raised per call, never one per page, naming how
%   many pages were affected and the first of them, and naming the zeroed and
%   the carrying angle by position AND by axis letter (for intrinsic ZYX: the
%   first angle, about Z, is zero), so that a caller who reorders the rows can
%   still tell which one is meant.
%
%   Orthogonality is assumed. Every atan2 pair is scale-free, so a matrix that
%   is nearly a rotation yields nearly the right angles and one that is not a
%   rotation at all yields angles without warning. Use invertRotation with
%   'Verify' if the matrix came from anywhere but this toolbox.
%
% ACCURACY
%   Away from the singularity the round trip R -> angles -> R reproduces the
%   matrix to a few units in the last place, measured 8.9e-16 over the sweep of
%   all twelve sequences, and the angles themselves to 4.4e-16 rad.
%
%   Approaching the singularity the split of the two coincident rotations is
%   conditioned by 1/c, where c is the cosine (Tait-Bryan) or sine (proper
%   Euler) of the second angle: at the default threshold of 1e-7 the individual
%   first and third angles carry about 1e-9 rad of error while their combination
%   and the rebuilt matrix stay at machine precision. Lowering the threshold
%   does not improve the angles; it merely stops the function telling you that
%   they are no longer separately meaningful.
%
% ERRORS
%   referenceSystem:eulerSequenceFromRotation:wrongMatrixSize
%   referenceSystem:eulerSequenceFromRotation:sequenceRequired
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% WARNINGS
%   referenceSystem:eulerSequenceFromRotation:gimbalLock
%
% REFERENCES
%   J. Diebel (2006), Representing Attitude: Euler Angles, Unit Quaternions,
%   and Rotation Vectors, Stanford University, Sect. 5.
%   E. Bernardes and S. Viollet (2022), Quaternion to Euler angles conversion:
%   a direct, general and computationally efficient method, PLoS ONE 17(11).
%
% EXAMPLE
%   R = referenceSystem.rotationFromEulerSequence([0.3; 0.1; -0.05]);
%   angles = referenceSystem.eulerSequenceFromRotation(R);
%
%   Rlock = referenceSystem.rotationFromEulerSequence([0.3; pi/2; -0.05]);
%   [angles, info] = referenceSystem.eulerSequenceFromRotation(Rlock);
%   if info.lockCount > 0
%       fprintf('%d pages at gimbal lock\n', info.lockCount);
%   end
%
% KEYWORDS
%   Euler angles, extraction, gimbal lock, singularity, Tait-Bryan, attitude,
%   rotation matrix
%
% See also ROTATIONFROMEULERSEQUENCE, ROLLPITCHYAWFROMROTATION, ATTITUDECONVENTION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 02:30 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        R double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "eulerSequenceFromRotation", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    convention = referenceSystem.attitudeConvention(data.Convention);

    if size(R, 1) ~= 3 || size(R, 2) ~= 3 || ndims(R) > 3
        error('referenceSystem:eulerSequenceFromRotation:wrongMatrixSize', ...
            'R must be 3x3 or 3x3xN; it is %s.', mat2str(size(R)));
    end
    if strlength(convention.sequence) ~= 3
        error('referenceSystem:eulerSequenceFromRotation:sequenceRequired', ...
            ['The convention names no Euler sequence. Set .sequence to one ', ...
            'of the twelve, for example "ZYX".']);
    end

    if strcmp(convention.sense, "vector")
        R = pagetranspose(R);
    end

    sequence = char(convention.sequence);
    reversed = strcmp(convention.rotationType, "intrinsic");
    if reversed
        sequence = sequence(end:-1:1);
    end

    [angles, atLock] = extractExtrinsic(R, sequence, options.LockTolerance);

    if reversed
        angles = angles(end:-1:1, :);
    end
    if strcmp(options.AngleUnit, "deg")
        angles = rad2deg(angles);
    end

    lockCount = sum(atLock);
    if lockCount > 0
        firstLock = find(atLock, 1);
        % extractExtrinsic zeroes its third angle; the intrinsic order is that
        % order reversed, so there the FIRST reported angle is the zero one.
        % Each is also named by its axis letter, because a caller that
        % reorders the rows (rollPitchYawFromRotation) would otherwise read
        % "first" as its own first row.
        namedSequence = char(convention.sequence);
        if reversed
            zeroAngle = ['first angle (about ', namedSequence(1), ')'];
            carryingAngle = ['third angle (about ', namedSequence(3), ')'];
        else
            zeroAngle = ['third angle (about ', namedSequence(3), ')'];
            carryingAngle = ['first angle (about ', namedSequence(1), ')'];
        end
        warning('referenceSystem:eulerSequenceFromRotation:gimbalLock', ...
            ['%d of %d rotations are at gimbal lock for the %s %s sequence, ', ...
            'first at page %d. The first and third angles are not separately ', ...
            'well determined there: only their combination is. Where the ', ...
            'second angle is singular to rounding the %s is reported as zero ', ...
            'and the combination is carried by the %s; elsewhere both keep ', ...
            'their extracted values. Either way the matrix rebuilt from these ', ...
            'angles reproduces the input to rounding.'], lockCount, size(R, 3), ...
            convention.rotationType, convention.sequence, firstLock, ...
            zeroAngle, carryingAngle);
    end

    if nargout >= 2
        info = struct( ...
            'convention', convention, ...
            'gimbalLock', atLock, ...
            'lockCount', lockCount, ...
            'lockTolerance', options.LockTolerance);
    end
end

% -------------------------------------------------------------------------

function [angles, atLock] = extractExtrinsic(R, sequence, lockTolerance)
%EXTRACTEXTRINSIC The one algorithm, for the extrinsic sequence given.

    axisIndex = double(sequence) - double('W');   % 'X'->1, 'Y'->2, 'Z'->3
    iAxis = axisIndex(1);
    jAxis = axisIndex(2);
    proper = sequence(1) == sequence(3);
    if proper
        kAxis = 6 - iAxis - jAxis;
    else
        kAxis = axisIndex(3);
    end
    paritySign = 1;
    if mod(jAxis - iAxis, 3) ~= 1 || mod(kAxis - jAxis, 3) ~= 1
        paritySign = -1;
    end

    nPage = size(R, 3);
    angles = zeros(3, nPage);
    % THE LOCK ASSIGNMENT IS FOR THE DEGENERATE CASE ONLY. The generic atan2
    % pairs rebuild R to rounding even 1e-14 from the singularity, because
    % the rounding of the two small elements of each pair is correlated with
    % the matrix they rebuild; they fail only where both elements are zero.
    % Setting a3 = 0 at any other lock-flagged page costs 2*c in the rebuild
    % (1.87e-7 at c = 9.9e-8 before 7.1.0). So the conventional assignment is
    % made only where c (or s) is within four ulp of zero, and a page between
    % that and LockTolerance is flagged but keeps its generic angles.
    degenerateThreshold = 4*eps;

    if ~proper
        sinSecond = -paritySign*reshape(R(iAxis, kAxis, :), 1, nPage);
        cosSecond = hypot(reshape(R(jAxis, kAxis, :), 1, nPage), ...
            reshape(R(kAxis, kAxis, :), 1, nPage));
        angles(2, :) = atan2(sinSecond, cosSecond);
        atLock = cosSecond <= lockTolerance;

        angles(1, :) = atan2(paritySign*reshape(R(jAxis, kAxis, :), 1, nPage), ...
            reshape(R(kAxis, kAxis, :), 1, nPage));
        angles(3, :) = atan2(paritySign*reshape(R(iAxis, jAxis, :), 1, nPage), ...
            reshape(R(iAxis, iAxis, :), 1, nPage));

        degenerate = cosSecond <= degenerateThreshold;
        if any(degenerate)
            branch = sign(sinSecond(degenerate));
            branch(branch == 0) = 1;
            angles(1, degenerate) = atan2( ...
                branch.*reshape(R(jAxis, iAxis, degenerate), 1, []), ...
                reshape(R(jAxis, jAxis, degenerate), 1, []));
            angles(3, degenerate) = 0;
        end
        return
    end

    cosSecond = reshape(R(iAxis, iAxis, :), 1, nPage);
    sinSecond = hypot(reshape(R(jAxis, iAxis, :), 1, nPage), ...
        reshape(R(kAxis, iAxis, :), 1, nPage));
    angles(2, :) = atan2(sinSecond, cosSecond);
    atLock = sinSecond <= lockTolerance;

    angles(1, :) = atan2(reshape(R(jAxis, iAxis, :), 1, nPage), ...
        paritySign*reshape(R(kAxis, iAxis, :), 1, nPage));
    angles(3, :) = atan2(reshape(R(iAxis, jAxis, :), 1, nPage), ...
        -paritySign*reshape(R(iAxis, kAxis, :), 1, nPage));

    degenerate = sinSecond <= degenerateThreshold;
    if any(degenerate)
        branch = sign(cosSecond(degenerate));
        branch(branch == 0) = 1;
        angles(1, degenerate) = atan2( ...
            paritySign*branch.*reshape(R(jAxis, kAxis, degenerate), 1, []), ...
            reshape(R(jAxis, jAxis, degenerate), 1, []));
        angles(3, degenerate) = 0;
    end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = "geodetic"
end
end
