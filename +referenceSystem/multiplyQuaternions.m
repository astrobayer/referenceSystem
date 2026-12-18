function [q, convention] = multiplyQuaternions(first, second, varargin)
%MULTIPLYQUATERNIONS Product of two quaternion series, conventions compared.
%
%   q = multiplyQuaternions(first, second) returns the 4xN quaternion product.
%   Each operand is either a 4xN array or a tagged struct with fields
%   .quaternion and .convention; when both carry a convention the two are
%   compared and a mismatch is an error, never a silent composition. The
%   tagged operand's .quaternion is the 4xN array; the row order is
%   .convention.quaternionOrder, "scalarFirst" or "scalarLast". The product is
%   returned as a bare array; tag it again with the second output to keep the
%   convention with it.
%
%   [q, convention] = multiplyQuaternions(first, second) also returns the
%   convention the product is expressed in.
%
% INPUT ARGUMENTS
%   Name     Size        Type           Units  Description
%   ----     ----        ----           -----  -----------
%   first    4xN or 1x1  double|struct  -      Left operand. A struct must have
%                                              .quaternion (4xN) and .convention
%                                              (1x1 struct).
%   second   4xN or 1x1  double|struct  -      Right operand, same forms. One
%                                              operand may be 4x1 and is then
%                                              applied to every column of the
%                                              other.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default   Description
%   ----         ----   ----            -------   -----------
%   Convention   1x1    string|struct   absent    Preset name or convention
%                                                 struct for untagged operands.
%                                                 If omitted it is taken from
%                                                 the tagged operands, or
%                                                 defaults to "geodetic" when
%                                                 neither is tagged.
%
% OUTPUT ARGUMENTS
%   Name         Size   Type     Units  Description
%   ----         ----   ----     -----  -----------
%   q            4xN    double   -      Product, unit norm, scalar part >= 0.
%   convention   1x1    struct   -      The convention used, for tagging.
%
% METHOD
%   With a = [a0; av] and b = [b0; bv], both scalar first,
%
%       Hamilton   a*b = [a0*b0 - av.bv ;  a0*bv + b0*av + av x bv]
%       Shuster    a*b = [a0*b0 - av.bv ;  a0*bv + b0*av - av x bv]
%
%   The two differ only in the sign of the cross term, and the Shuster (JPL)
%   product is the Hamilton product with the operands exchanged. THIS IS WHY THE
%   COMPOSITION ORDER DIFFERS, and it is the single most common error in
%   attitude software:
%
%       sense       product     matrix of the product
%       -----       -------     ---------------------
%       frame       hamilton    R(a*b) = R(b) R(a)
%       frame       shuster     R(a*b) = R(a) R(b)
%       vector      hamilton    R(a*b) = R(a) R(b)
%       vector      shuster     R(a*b) = R(b) R(a)
%
%   All four rows are asserted as precision tests. Nothing here can detect a
%   caller who wanted the other order: every one of the four is a valid rotation
%   and none is distinguishable from the result.
%
%   The product is then passed through normalizeQuaternion: rescaled to unit
%   norm and given the canonical sign q0 >= 0. It may therefore be the negative
%   of the formula above, which is the same rotation.
%
%   CONVENTION COMPARISON IS THE STRUCTURAL PROTECTION, not the flag. The
%   fields compared are .quaternionOrder, .product, .sense and .localFrame.
%   The first three enter the arithmetic; .localFrame does not, but it changes
%   what the rotation means (ENU or NED axes), so two operands that disagree on
%   it are not the same kind of object either. The .sequence and .rotationType
%   fields are deliberately NOT compared: they do not enter a quaternion product
%   at all, and two quaternions legitimately derived through different Euler
%   sequences are the same kind of object.
%
% ACCURACY
%   Exact to machine precision, sixteen products and twelve sums per pair. The
%   result is renormalised, so composing a long chain does not drift off the
%   unit sphere: over 10000 successive products the norm stays within 4.4e-16 of
%   one, against 2e-12 of accumulated drift without the renormalisation.
%
% ERRORS
%   referenceSystem:multiplyQuaternions:wrongQuaternionSize
%       An operand is not 4xN, or it is 4xN but complex or has non-finite
%       entries.
%   referenceSystem:multiplyQuaternions:sizeMismatch
%   referenceSystem:multiplyQuaternions:conventionMismatch
%   referenceSystem:multiplyQuaternions:malformedOperand
%   referenceSystem:normalizeQuaternion:zeroQuaternion
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   M. D. Shuster (1993), A Survey of Attitude Representations, JAS 41(4).
%   J. Sola (2017), Quaternion Kinematics for the Error-State Kalman Filter,
%   arXiv:1711.02508, Sect. 1.4 on the Hamilton and JPL conventions.
%
% EXAMPLE
%   qa = [cos(0.2); 0; 0; sin(0.2)];           % 0.4 rad about z
%   qb = [cos(0.1); sin(0.1); 0; 0];           % 0.2 rad about x
%   q = referenceSystem.multiplyQuaternions(qa, qb);
%
%   Ra = referenceSystem.rotationZ(0.4);
%   [qa, ca] = referenceSystem.quaternionFromRotation(Ra);
%   taggedA = struct('quaternion', qa, 'convention', ca);
%   [qb, cb] = referenceSystem.quaternionFromRotation( ...
%       referenceSystem.rotationX(0.2));
%   taggedB = struct('quaternion', qb, 'convention', cb);
%   q = referenceSystem.multiplyQuaternions(taggedA, taggedB);
%
% KEYWORDS
%   quaternion, product, Hamilton, Shuster, JPL, composition, attitude,
%   convention mismatch
%
% See also INVERTQUATERNION, NORMALIZEQUATERNION, ATTITUDECONVENTION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 03:25 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

% Not marked %#codegen: the convention handling below grows a cell array of
% structs, which is MATLAB only.

    arguments
        first
        second
        % No default: an omitted 'Convention' is absent from options, which
        % is how "not supplied" is told apart from the default convention.
        % A preset name or a struct; attitudeConvention resolves either.
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "multiplyQuaternions", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    for name = string(fieldnames(data))'
        options.(name) = data.(name);
    end
    [qFirst, conventionFirst, taggedFirst] = unpackOperand(first, "first");
    [qSecond, conventionSecond, taggedSecond] = unpackOperand(second, "second");
    convention = resolveConvention(options, conventionFirst, taggedFirst, ...
        conventionSecond, taggedSecond);

    nFirst = size(qFirst, 2);
    nSecond = size(qSecond, 2);
    if nFirst ~= nSecond && nFirst ~= 1 && nSecond ~= 1
        error('referenceSystem:multiplyQuaternions:sizeMismatch', ...
            ['first has %d quaternions and second has %d; one of them must ', ...
            'be a single quaternion or the counts must agree.'], nFirst, nSecond);
    end

    if strcmp(convention.quaternionOrder, "scalarLast")
        qFirst = qFirst([4 1 2 3], :);
        qSecond = qSecond([4 1 2 3], :);
    end

    % cross does not expand implicitly, so the single operand is expanded here
    % rather than relying on a broadcast that only two of the four terms have.
    if nFirst == 1 && nSecond > 1
        qFirst = repmat(qFirst, 1, nSecond);
    elseif nSecond == 1 && nFirst > 1
        qSecond = repmat(qSecond, 1, nFirst);
    end

    crossSign = 1;
    if strcmp(convention.product, "shuster")
        crossSign = -1;
    end

    a0 = qFirst(1, :);
    av = qFirst(2:4, :);
    b0 = qSecond(1, :);
    bv = qSecond(2:4, :);

    q = [a0.*b0 - sum(av.*bv, 1); ...
        a0.*bv + b0.*av + crossSign*cross(av, bv, 1)];

    if strcmp(convention.quaternionOrder, "scalarLast")
        q = q([2 3 4 1], :);
    end
    q = referenceSystem.normalizeQuaternion(q, 'Convention', convention);
end

% -------------------------------------------------------------------------

function [q, convention, tagged] = unpackOperand(operand, name)
%UNPACKOPERAND Accept a bare quaternion array or a convention-tagged struct.

    convention = referenceSystem.attitudeConvention();
    tagged = false;

    if isstruct(operand)
        if ~isscalar(operand) || ~isfield(operand, 'quaternion') || ...
                ~isfield(operand, 'convention')
            error('referenceSystem:multiplyQuaternions:malformedOperand', ...
                ['Operand %s is a struct but not a tagged quaternion. A ', ...
                'tagged quaternion is a 1x1 struct with fields .quaternion ', ...
                '(4xN double) and .convention (1x1 struct).'], name);
        end
        q = operand.quaternion;
        convention = referenceSystem.attitudeConvention(operand.convention);
        tagged = true;
    elseif isnumeric(operand)
        q = double(operand);
    else
        error('referenceSystem:multiplyQuaternions:malformedOperand', ...
            'Operand %s must be a 4xN double or a tagged struct; it is a %s.', ...
            name, class(operand));
    end

    if size(q, 1) ~= 4 || ~ismatrix(q) || ~isreal(q) || ~all(isfinite(q), 'all')
        % The size is printed in every case, with what else is wrong after
        % it, so a complex or NaN 4xN operand is not reported as a bare
        % "[4 N]" that reads like the size it was asked for.
        defect = "";
        if ~isreal(q)
            defect = defect + ", complex";
        end
        if ~all(isfinite(q), 'all')
            defect = defect + ", with non-finite entries";
        end
        error('referenceSystem:multiplyQuaternions:wrongQuaternionSize', ...
            ['Operand %s must be a real finite 4xN array of quaternions; ', ...
            'it is %s%s.'], name, mat2str(size(q)), defect);
    end
end

function convention = resolveConvention(options, conventionFirst, ...
        taggedFirst, conventionSecond, taggedSecond)
%RESOLVECONVENTION The convention every stated source agrees on.
%   The sources are the 'Convention' option and the tagged operands, in that
%   order; all that are present must agree. With none, the default
%   attitudeConvention() is used.

    convention = referenceSystem.attitudeConvention();
    stated = {};
    sourceName = strings(1, 0);
    if isfield(options, 'Convention')
        stated{end+1} = referenceSystem.attitudeConvention(options.Convention);
        sourceName(end+1) = "the 'Convention' option";
    end
    if taggedFirst
        stated{end+1} = conventionFirst;
        sourceName(end+1) = "operand first";
    end
    if taggedSecond
        stated{end+1} = conventionSecond;
        sourceName(end+1) = "operand second";
    end
    if ~isempty(stated)
        convention = stated{1};
        for k = 2:numel(stated)
            requireAgreement(convention, sourceName(1), stated{k}, ...
                sourceName(k));
        end
    end
end

function requireAgreement(reference, referenceName, candidate, candidateName)
%REQUIREAGREEMENT Refuse to compose across a convention mismatch.
%   .localFrame is compared with the three arithmetic fields because it
%   changes what the rotation means, not because it changes the product.

    compared = ["quaternionOrder", "product", "sense", "localFrame"];
    for k = 1:numel(compared)
        field = compared(k);
        if ~strcmp(reference.(field), candidate.(field))
            error('referenceSystem:multiplyQuaternions:conventionMismatch', ...
                ['The convention of %s and that of %s disagree on .%s: ', ...
                '"%s" against "%s". Composing across it would give an ', ...
                'orthogonal matrix that is silently the wrong rotation, so ', ...
                'it is refused. Convert one operand first.'], ...
                referenceName, candidateName, field, reference.(field), ...
                candidate.(field));
        end
    end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention
end
end
