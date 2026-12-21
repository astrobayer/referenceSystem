function ellipsoid = resolveEllipsoid(specification, requiredField, functionName)
%RESOLVEELLIPSOID Turn an 'Ellipsoid' option value into a checked parameter struct.
%
%   ellipsoid = resolveEllipsoid(specification, requiredField, functionName)
%
%   PACKAGE-PRIVATE. Every coordinate function takes 'Ellipsoid' as either a
%   name accepted by ellipsoidParameters or the struct that function returns.
%   The same five lines were repeated in seven files, and a hand-built struct
%   that lacked a field failed with MATLAB's bare "unrecognized field" error
%   naming no toolbox function. Here the struct is checked once, for exactly
%   the fields the caller reads, and refused under the caller's own name.
%
% INPUT ARGUMENTS
%   Name            Size   Type            Units  Description
%   ----            ----   ----            -----  -----------
%   specification   1x1    string|struct   -      Ellipsoid name (string or char
%                                                 row vector), or a struct as
%                                                 returned by ellipsoidParameters.
%   requiredField   1xK    cell            -      Field names the caller reads,
%                                                 as char row vectors, for
%                                                 example {'a', 'e2'}.
%   functionName    1x1    string          -      Public caller, for the
%                                                 identifier and the message.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   ellipsoid   1x1    struct   -      The struct as given, or the one
%                                      ellipsoidParameters returns for the name.
%
% METHOD
%   A struct is returned unchanged after two checks. First, the fields the
%   caller reads must be present; only those are required, so a minimal
%   struct such as struct('a', a, 'e2', e2) is accepted. Second, every shape
%   field that is present (a, b, f, e2, ep2, n), read or not, must hold an
%   ellipsoid value: a finite real scalar, a and b positive, f, e2 and n in
%   [0, 1), ep2 non-negative. Without the second check e2 = 1.2 gave complex
%   coordinates without a word. A name is passed to ellipsoidParameters,
%   which validates it against its own list. Anything else is refused.
%
% ACCURACY
%   Not applicable; no arithmetic is performed.
%
% ERRORS
%   referenceSystem:<caller>:invalidEllipsoid
%       Under the caller's name: a required field is missing, a shape field
%       holds no ellipsoid value, or the value is neither a name nor a
%       struct.
%   MATLAB:validators:mustBeMember
%       From ellipsoidParameters, for a name it does not support.
%
% REFERENCES
%   None.
%
% EXAMPLE
%   % Not called directly; see geodeticToCartesian.
%
% KEYWORDS
%   ellipsoid, option, validation, private
%
% See also ELLIPSOIDPARAMETERS, GEODETICTOCARTESIAN, CARTESIANTOGEODETIC.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 10:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    if isstruct(specification)
        for k = 1:numel(requiredField)
            if ~isfield(specification, requiredField{k})
                error(sprintf('referenceSystem:%s:invalidEllipsoid', functionName), ...
                    ['The ellipsoid struct has no field "%s". Pass a name such ', ...
                    'as "GRS80", or the struct ellipsoidParameters returns, which ', ...
                    'carries a, b, f, e2, ep2 and n.'], requiredField{k});
            end
        end
        % THE VALUES ARE CHECKED, NOT ONLY THE NAMES (since 7.2.0):
        % with e2 = 1.2 geodeticToCartesian returned complex coordinates
        % without a word. Every shape field present must be a finite real
        % scalar, a and b positive, and f, e2 and n in [0, 1).
        localCheckValues(specification, functionName);
        ellipsoid = specification;
        return
    end
    if ~(isstring(specification) || ischar(specification))
        error(sprintf('referenceSystem:%s:invalidEllipsoid', functionName), ...
            ['The ellipsoid must be a name such as "GRS80" or a struct from ', ...
            'ellipsoidParameters; it is a %s.'], class(specification));
    end
    ellipsoid = referenceSystem.ellipsoidParameters(string(specification));
end

function localCheckValues(specification, functionName)
%LOCALCHECKVALUES Refuse an ellipsoid struct whose numbers are no ellipsoid.
    field = {'a', 'b', 'f', 'e2', 'ep2', 'n'};
    lowerBound = [0, 0, 0, 0, 0, 0];
    upperBound = [Inf, Inf, 1, 1, Inf, 1];
    for k = 1:numel(field)
        if ~isfield(specification, field{k})
            continue
        end
        value = specification.(field{k});
        positive = k <= 2;
        valid = isnumeric(value) && isscalar(value) && isreal(value) && ...
            isfinite(value) && value >= lowerBound(k) && value < upperBound(k) && ...
            (~positive || value > 0);
        if ~valid
            if isnumeric(value) && isscalar(value)
                shown = num2str(value, 17);
            else
                shown = sprintf('a %s of size %s', class(value), mat2str(size(value)));
            end
            error(sprintf('referenceSystem:%s:invalidEllipsoid', functionName), ...
                ['The ellipsoid field "%s" is %s; it must be a finite real ', ...
                'scalar, a and b positive, f, e2 and n in [0, 1) and ep2 ', ...
                'non-negative.'], field{k}, shown);
        end
    end
end
