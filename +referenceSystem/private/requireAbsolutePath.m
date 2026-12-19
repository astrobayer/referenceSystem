function requireAbsolutePath(candidate, functionName, argumentName)
%REQUIREABSOLUTEPATH Refuse a file or folder path that is not absolute.
%
%   requireAbsolutePath(candidate, functionName)
%   requireAbsolutePath(candidate, functionName, argumentName)
%
%   PACKAGE-PRIVATE. The single implementation of the rule "every function
%   takes absolute paths" (docs/DATA_POOL.md section 1): no function of the
%   toolbox resolves a file or a folder against the current folder, an
%   environment variable or a preference, so the result of a call never
%   depends on where MATLAB happens to stand. Every public function that
%   takes a path calls this first, before it asks whether the path exists, so
%   that a relative name is refused as relative and not as "not found".
%
% INPUT ARGUMENTS
%   Name           Size   Type     Units  Description
%   ----           ----   ----     -----  -----------
%   candidate      any    string   -      The path(s) to judge. Every element
%                                         must be absolute. An empty array
%                                         passes.
%   functionName   1x1    string   -      The public caller, for the
%                                         identifier.
%   argumentName   1x1    string   -      The caller's name for the argument,
%                                         for the message. Default "path".
%
% OUTPUT ARGUMENTS
%   (none)
%
% METHOD
%   Absolute means, on Windows, a drive root ("C:\..." or "C:/...") or a UNC
%   path ("\\server\share\..." or "//server/share/..."), and elsewhere a path
%   that starts with "/". The text is judged as written: nothing is looked up
%   on disk, and "." or ".." segments after the root are allowed. An empty
%   text, "\folder" and "C:folder" on Windows (relative to the current drive
%   or to its current folder) and "~" (which MATLAB's file functions do not
%   expand) are refused.
%
% ACCURACY
%   Not applicable; this function computes nothing.
%
% ERRORS
%   referenceSystem:<caller>:pathNotAbsolute
%
% REFERENCES
%   docs/DATA_POOL.md section 1, the organisation's convention.
%
% EXAMPLE
%   % Not called directly; see readEop and downloadData.
%
% KEYWORDS
%   absolute path, relative path, current folder, validation, private
%
% See also READEOP, READEPHEMERIS, DOWNLOADDATA, DATAPOOL.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    if nargin < 3
        argumentName = "path";
    end
    candidate = string(candidate);
    candidate = candidate(:);
    if ispc
        isAbsolute = ~cellfun(@isempty, regexp(cellstr(candidate), ...
            '^([A-Za-z]:[\\/]|\\\\[^\\/]|//[^\\/])', 'once'));
    else
        isAbsolute = startsWith(candidate, "/");
    end
    if ~all(isAbsolute)
        offending = candidate(find(~isAbsolute, 1));
        error(sprintf('referenceSystem:%s:pathNotAbsolute', functionName), ...
            ['%s "%s" is not an absolute path. The functions of ', ...
            'referenceSystem take absolute paths only and resolve nothing ', ...
            'against the current folder (docs/DATA_POOL.md section 1); build ', ...
            'one with fullfile(folder, name), where folder is absolute.'], ...
            argumentName, offending);
    end
end
