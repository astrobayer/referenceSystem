function provider = resolveEphemeris(ephemeris, builtIn, functionName)
%RESOLVEEPHEMERIS Turn an 'Ephemeris' option value into the provider it selects.
%
%   provider = resolveEphemeris(ephemeris, builtIn, functionName)
%
%   PACKAGE-PRIVATE. Every ephemeris consumer takes ONE option, Ephemeris,
%   whose value selects the provider: the name of the bundled path, or the
%   struct readEphemeris returns, which selects the furnished SPICE kernels.
%   Two options that had to agree - a provider name and a kernel struct - let
%   a caller pass a struct that was then silently not read. Here the value is
%   checked once and refused under the caller's own name.
%
% INPUT ARGUMENTS
%   Name           Size   Type            Units  Description
%   ----           ----   ----            -----  -----------
%   ephemeris      1x1    string|struct   -      The caller's Ephemeris value:
%                                                a name (string or char row
%                                                vector) or a readEphemeris
%                                                struct.
%   builtIn        1x1    string          -      The one name the caller
%                                                accepts: "sofa" for the body
%                                                states, "iau" for the body
%                                                frames.
%   functionName   1x1    string          -      Public caller, for the
%                                                identifiers and messages.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type     Units  Description
%   ----       ----   ----     -----  -----------
%   provider   1x1    string   -      builtIn, or "kernels" for a struct.
%
% METHOD
%   A struct selects the kernels and must carry the meta field every
%   readEphemeris result has; an empty struct or one without meta is refused
%   rather than read further in. A name is compared case-insensitively with
%   builtIn. Anything else is refused, and the message says that the kernel
%   path is chosen by passing the struct itself, because "mice" and "pck" were
%   provider names before 7.0.0 and are the likeliest wrong values. The
%   callers report the struct path as info.source "kernels", the same word
%   this function returns.
%
% ACCURACY
%   Not applicable; no arithmetic is performed.
%
% ERRORS
%   referenceSystem:<caller>:unknownEphemeris
%   referenceSystem:<caller>:ephemerisRequired
%
% REFERENCES
%   None.
%
% EXAMPLE
%   % Not called directly; see ephemerisBodies and bodyRotationElements.
%
% KEYWORDS
%   ephemeris, provider, option, validation, SPICE, private
%
% See also EPHEMERISBODIES, BODYROTATIONELEMENTS, READEPHEMERIS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-03 14:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    if isstruct(ephemeris)
        if isempty(ephemeris) || ~isfield(ephemeris, 'meta')
            error(sprintf('referenceSystem:%s:ephemerisRequired', functionName), ...
                ['Ephemeris is a struct but not one readEphemeris returned: ', ...
                'it is empty or has no meta field. The kernel path reads ', ...
                'the furnished set that struct names, so pass the result of ', ...
                'readEphemeris, or "%s" for the bundled path.'], builtIn);
        end
        provider = "kernels";
        return
    end

    isName = (isstring(ephemeris) && isscalar(ephemeris)) || ...
        (ischar(ephemeris) && (isrow(ephemeris) || isempty(ephemeris)));
    if isName && strcmpi(string(ephemeris), builtIn)
        provider = builtIn;
        return
    end

    if isName
        given = sprintf('"%s"', string(ephemeris));
    else
        given = sprintf('a %s', class(ephemeris));
    end
    error(sprintf('referenceSystem:%s:unknownEphemeris', functionName), ...
        ['Ephemeris is %s; it must be "%s" (the bundled path) or the struct ', ...
        'readEphemeris returns, which selects the furnished SPICE kernels. ', ...
        'There is no name for the kernel path: pass the struct itself.'], ...
        given, builtIn);
end
