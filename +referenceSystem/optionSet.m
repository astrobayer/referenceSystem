function varargout = optionSet(target, varargin)
%OPTIONSET Complete, check and stamp the options of a function.
%
%   targets = optionSet() lists the options targets: one per function that
%   takes name-value options, named after it.
%
%   opts = optionSet(target) returns every option of TARGET with its default,
%   checked against the target's schema and stamped (opts.meta).
%
%   opts = optionSet(target, partial, Name, Value, ...) completes a struct of
%   options given so far; name-value pairs win over the struct.
%
%   T = optionSet(target, "-doc") returns the table of the options; with no
%   output it is printed.
%
%   Every function of the toolbox completes and checks its options in the same
%   way on entry (the options standard, ci-admin docs/OPTIONS_STANDARD.md), so
%   this function is needed only to prepare, inspect, save or reuse them:
%       o = referenceSystem.optionSet("rotationX", "AngleUnit", "deg");
%       R = referenceSystem.rotationX(30, o);
%   What a function takes as data (an epoch struct, a convention struct, an
%   EOP struct) is no option and is not in opts.
%
% INPUT ARGUMENTS
%   Name      Size   Type     Units  Description
%   ----      ----   ----     -----  -----------
%   target    1x1    string   -      A target; omitted: the list of targets.
%   partial   1x1    struct   -      Options given so far, possibly stamped.
%   Name      1x1    string   -      An option of the target, exact and
%                                    case-sensitive, or a flag: "-doc",
%                                    "-save" file, "-load" file, "-preset"
%                                    name, "-check" "static"|"resources".
%   Value     any    any      -      Its value.
%
% OUTPUT ARGUMENTS
%   Name      Size   Type     Units  Description
%   ----      ----   ----     -----  -----------
%   opts      1x1    struct   -      Every option in the schema's order, and
%                                    .meta: target, schemaVersion, engine,
%                                    level, assumed (the options taken from
%                                    defaults), hash (SHA-256).
%   targets   1xn    string   -      The targets.
%   T         nx6    table    -      Name, Class, Size, Default, Kind,
%                                    Description.
%
% METHOD
%   The common options engine of the astrobayer toolboxes
%   (private/optionsEngine.m, carried word for word; its version is in
%   opts.meta.engine) resolves, highest first: name-value pairs, the struct, a
%   preset, a derived default, the static default. It checks class, size,
%   range, admitted values and rules, and stamps the result with a SHA-256 of
%   its canonical text. A stamped struct passes unchecked.
%
% ACCURACY
%   Not applicable: values are passed on unchanged; a number of another class
%   is converted only when the conversion is exact.
%
% ERRORS
%   referenceSystem:options:unknownTarget
%   referenceSystem:options:unknownName
%   referenceSystem:options:badType
%   referenceSystem:options:badSize
%   referenceSystem:options:badRange
%   referenceSystem:options:notAllowed
%   referenceSystem:options:badValue
%   referenceSystem:options:badCall
%       The engine's kinds; several problems of one call are one error, each
%       a cause (ME.cause{k}).
%
% REFERENCES
%   ci-admin docs/OPTIONS_STANDARD.md, the options standard of the astrobayer
%   toolboxes.
%
% EXAMPLE
%   targets = referenceSystem.optionSet();
%   referenceSystem.optionSet("rotationX", "-doc")
%   o = referenceSystem.optionSet("rotationX", "AngleUnit", "deg");
%
% KEYWORDS
%   options, name-value arguments, defaults, validation, schema
%
% See also ROTATIONX, CONVERTTIMESCALE.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-18 22:55 (CET, UTC+01:00), by Claude Opus 5.5 (Anthropic)
% -------------------------------------------------------------------------

    arguments
        target = ""
    end
    arguments (Repeating)
        varargin
    end
    out = optionsEngine(optionsSchemas(), "referenceSystem", target, varargin{:});
    if nargout == 0 && istable(out)
        referenceSystem.internal.logbook(formattedDisplayText(out));   % R8
    else
        varargout{1} = out;
    end
end
