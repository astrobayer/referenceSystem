function resolved = resolveFilePath(candidate, functionName, argumentName)
%RESOLVEFILEPATH The full path of a data file: absolute as given, or a bare name found on the MATLAB path.
%
%   resolved = resolveFilePath(candidate, functionName)
%   resolved = resolveFilePath(candidate, functionName, argumentName)
%
%   PACKAGE-PRIVATE. The rule for FILES a reader is given (docs/DATA_POOL.md
%   section 1, amended 2026-12-11 by the owner: "A filename on the Matlab path
%   shall be fine"). Each element is either
%     - an absolute path, returned as given (requireAbsolutePath's test), or
%     - a BARE file name, without any folder part, that which() finds: on the
%       MATLAB path, the current folder included (MATLAB searches it first).
%       It is returned as the full path which() names, so the reader works on
%       that one file from then on.
%   Anything else - a name with a folder part ("sub/x.txt", "./x.txt"), a
%   drive-relative name ("C:x.txt"), "~/...", "" and a bare name which() does
%   not find - is refused by requireAbsolutePath with the caller's
%   pathNotAbsolute. FOLDERS and files to WRITE stay absolute only
%   (requireAbsolutePath directly).
%
% INPUT ARGUMENTS
%   Name           Size   Type     Units  Description
%   ----           ----   ----     -----  -----------
%   candidate      any    string   -      The file name(s). An empty array
%                                         passes.
%   functionName   1x1    string   -      The public caller, for the
%                                         identifier.
%   argumentName   1x1    string   -      The caller's name for the argument,
%                                         for the message. Default "file".
%
% OUTPUT ARGUMENTS
%   Name           Size   Type     Units  Description
%   ----           ----   ----     -----  -----------
%   resolved       Nx1    string   -      The absolute path of each element,
%                                         in the order given.
%
% METHOD
%   A bare name contains no slash or backslash and none of ":", "~", "*", "?",
%   and is not "." or "..". which() returns the first file of that name in MATLAB's search
%   order; an element that is not a file there is left as given and refused.
%
% ACCURACY
%   Not applicable; this function computes nothing.
%
% ERRORS
%   referenceSystem:<caller>:pathNotAbsolute (through requireAbsolutePath)
%
% REFERENCES
%   docs/DATA_POOL.md section 1, the organisation's convention.
%
% EXAMPLE
%   % Not called directly; see readEop, readEphemeris, readImu1b,
%   % readInterpolant.
%
% KEYWORDS
%   absolute path, bare file name, MATLAB path, which, validation, private
%
% See also REQUIREABSOLUTEPATH, READEOP, READEPHEMERIS, READIMU1B,
% READINTERPOLANT.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5.5 (Anthropic)
% Created: 2026-12-11 22:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    if nargin < 3
        argumentName = "file";
    end
    resolved = string(candidate);
    resolved = resolved(:);
    for k = 1:numel(resolved)
        name = resolved(k);
        if ismissing(name) || strlength(name) == 0 || any(name == [".", ".."]) ...
                || ~isempty(regexp(char(name), '[/\\:~*?]', 'once'))
            continue
        end
        found = which(char(name));
        if ~isempty(found) && isfile(found)
            resolved(k) = string(found);
        end
    end
    requireAbsolutePath(resolved, functionName, argumentName);
end
