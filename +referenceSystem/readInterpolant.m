function interpolant = readInterpolant(file)
%READINTERPOLANT Read an interpolant written by writeInterpolant.
%
%   interpolant = readInterpolant(file)
%
%   Reconstructs the struct earthOrientationInterpolant produced, so a file
%   written on one machine can be used on another and so the round trip is
%   testable from MATLAB.
%
% INPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   file   1x1    string   -      ABSOLUTE path written by writeInterpolant,
%                                 or a bare file name which() finds on the
%                                 MATLAB path (9.1).
%
% OUTPUT ARGUMENTS
%   Name          Size   Type     Units  Description
%   ----          ----   ----     -----  -----------
%   interpolant   1x1    struct   -      As earthOrientationInterpolant returns
%                                        it, except that .meta carries only
%                                        what the file holds: cipModel,
%                                        tidalCorrections and, where written,
%                                        method and zonalTides.
%
% METHOD
%   Header keys are read BY NAME, not by position, so a field added to the
%   writer does not shift everything after it. Every key the writer always
%   writes - degree, panelCount, panelSpan, firstPanelMjd, cipModel,
%   tidalCorrections, quantity, taiMinusUtc - is required, and a missing one
%   is refused with badFormat naming it rather than read as NaN. The key
%   tidalCorrections records the ApplySubdailyCorrection setting and keeps its
%   pre-7.0.0 name, so files written by earlier releases still read.
%
%   AN UNKNOWN VERSION IS REFUSED rather than read hopefully. A format that
%   changed and a reader that guessed would produce coefficients that are
%   plausible and wrong, which is how every silent failure in this project has
%   presented itself.
%
%   THE RESIDUAL IS NOT CARRIED. earthOrientationInterpolant measures it
%   against samples the fit did not see; a number copied through a file is no
%   longer a measurement of anything. A caller who needs it rebuilds.
%
% ACCURACY
%   Exact. Every coefficient is recovered bit for bit from the %.17g written.
%
% ERRORS
%   referenceSystem:readInterpolant:pathNotAbsolute
%       file is neither absolute nor a bare file name on the MATLAB path
%       (since 9.0; bare names since 9.1).
%   referenceSystem:readInterpolant:fileNotFound
%   referenceSystem:readInterpolant:badFormat
%
% REFERENCES
%   mex/rsApi.h for the same layout on the C side.
%
% EXAMPLE
%   root = fileparts(which("setup_referenceSystem"));
%   ip = referenceSystem.readInterpolant(fullfile(root, "test", "fixtures", "arc.eopi"));
%   value = referenceSystem.evaluateInterpolant(ip, ip.panelStartMjd(1) + 0.5, 1);
%
% KEYWORDS
%   interpolant, deserialisation, Chebyshev, Earth orientation
%
% See also WRITEINTERPOLANT, EARTHORIENTATIONINTERPOLANT, EVALUATEINTERPOLANT.
%
% -------------------------------------------------------------------------
% referenceSystem v9.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-27 21:10 (CEST, UTC+02:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        file (1,1) string
    end

    file = resolveFilePath(file, "readInterpolant", "file");
    if ~isfile(file)
        error('referenceSystem:readInterpolant:fileNotFound', ...
            ['No interpolant file "%s". The path is taken as given.'], file);
    end
    fileLine = string(splitlines(strtrim(fileread(file))));

    % FORMATS 1 AND 2 ARE BOTH READ, AND THE CHANNEL COUNT COMES FROM THE
    % FILE'S OWN quantity LINE RATHER THAN FROM THE VERSION. Format 2 was
    % introduced for a lod channel that the fit no longer carries;
    % everything below sizes itself from numel(quantity), so the only thing
    % the version guards is that an UNKNOWN format is refused.
    knownFormat = "referenceSystemInterpolant " + ["1", "2"];
    if ~any(startsWith(fileLine(1), knownFormat))
        error('referenceSystem:readInterpolant:badFormat', ...
            ['%s is not a version 1 or 2 interpolant file; its first line ', ...
            'reads "%s". A reader that guessed at an unknown version would ', ...
            'return coefficients that are plausible and wrong.'], ...
            file, fileLine(1));
    end

    keyValue = @(key) localKeyValue(fileLine, key, file);
    degree = str2double(keyValue("degree"));
    panelCount = str2double(keyValue("panelCount"));
    panelSpan = str2double(keyValue("panelSpan"));
    quantity = split(keyValue("quantity"))';

    coefficientStart = find(fileLine == "coefficient", 1) + 1;
    if isempty(coefficientStart)
        error('referenceSystem:readInterpolant:badFormat', ...
            '%s has no coefficient block.', file);
    end
    expected = (degree + 1) * numel(quantity) * panelCount;
    body = str2double(fileLine(coefficientStart:end));
    if numel(body) ~= expected
        error('referenceSystem:readInterpolant:badFormat', ...
            ['%s holds %d coefficients and its header describes %d. A ', ...
            'truncated file is refused rather than padded.'], ...
            file, numel(body), expected);
    end

    interpolant = struct( ...
        'panelStartMjd', str2double(keyValue("firstPanelMjd")) + ...
            (0:panelCount-1)' * panelSpan, ...
        'panelSpan', panelSpan, ...
        'degree', degree, ...
        'quantity', string(quantity), ...
        'taiMinusUtc', str2double(split(keyValue("taiMinusUtc"))), ...
        'coefficient', reshape(body, degree + 1, numel(quantity), panelCount), ...
        'meta', struct('cipModel', keyValue("cipModel"), ...
            'tidalCorrections', ...
            logical(str2double(keyValue("tidalCorrections")))));
    % Provenance written by writeInterpolant when the panels carry it.
    for key = ["method", "zonalTides"]
        if any(startsWith(fileLine, key + " "))
            interpolant.meta.(key) = keyValue(key);
        end
    end
end

% =========================== local functions ===========================

function value = localKeyValue(fileLine, key, file)
%LOCALKEYVALUE The text after "key " on the first header line that has it.
%   A missing key is refused by name: read as an empty string it would
%   become NaN, and a NaN panelSpan or firstPanelMjd gives panels that are
%   wrong without any error.

    row = find(startsWith(fileLine, key + " "), 1);
    if isempty(row)
        error('referenceSystem:readInterpolant:badFormat', ...
            ['%s has no "%s" header line. writeInterpolant always writes it, ', ...
            'so the file is damaged or was not written by writeInterpolant.'], ...
            file, key);
    end
    value = strtrim(extractAfter(fileLine(row), strlength(key)));
end
