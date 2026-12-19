function file = writeInterpolant(interpolant, file)
%WRITEINTERPOLANT Write an Earth orientation interpolant to a portable file.
%
%   file = writeInterpolant(interpolant, file)
%
%   Writes the panels produced by earthOrientationInterpolant in the format
%   mex/rsApi.h reads, so an orbit integrator written in C can obtain the
%   rotation with no MATLAB in its loop.
%
% INPUT ARGUMENTS
%   Name          Size   Type     Units  Description
%   ----          ----   ----     -----  -----------
%   interpolant   1x1    struct   -      Output of earthOrientationInterpolant.
%   file          1x1    string   -      ABSOLUTE destination path.
%
% OUTPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   file   1x1    string   -      The path written, for chaining.
%
% METHOD
%   TEXT, NOT BINARY, AND THE COEFFICIENTS CARRY %.17g. Seventeen significant
%   decimal digits round-trip an IEEE-754 double EXACTLY, so nothing is lost
%   while the file stays inspectable, diffable, and free of endianness and
%   struct padding. A binary format would be shorter and would make a byte-order
%   defect look like an accuracy problem in an integrator days later, which is
%   the characteristic failure of this domain.
%
%   Coefficients are panel-major and quantity-major within a panel, the layout
%   rsApi.h documents: one panel is contiguous, because an integrator stays
%   inside one for a whole day.
%
%   ONE VALUE PER LINE. Wider rows would be shorter, but a reader that lost
%   count would resynchronise silently on the next line; one per line makes a
%   truncated file a parse failure rather than a shifted array.
%
%   The tidal setting is written because A READER MUST BE ABLE TO REFUSE A
%   MISMATCH: an interpolant built without the sub-daily terms differs by tens
%   of microarcseconds and the resulting rotation gives no sign of it. The
%   interpolation method and zonal-tide treatment the panels were fitted
%   through are written as provenance when the interpolant carries them.
%
% ACCURACY
%   Exact. Every coefficient survives the round trip bit for bit, and the test
%   asserts it with AbsTol 0 rather than a tolerance.
%
% ERRORS
%   referenceSystem:writeInterpolant:pathNotAbsolute
%       file is a relative path (refused since 9.0).
%   referenceSystem:writeInterpolant:badInterpolant
%   referenceSystem:writeInterpolant:cannotOpen
%
% REFERENCES
%   mex/rsApi.h for the same layout on the C side.
%
% EXAMPLE
%   file = fullfile(fileparts(which("setup_referenceSystem")), "data", "eopc04.1962-now");
%   eop = referenceSystem.readEop(file);
%   % Expected warning interpolateEop:preUtcRowsIgnored: this bundled series
%   % begins in 1962, and rows before 1972 are not UTC and are skipped.
%   span = referenceSystem.daySecondToEpoch([57754 0; 57757 0], "UTC");
%   ip = referenceSystem.earthOrientationInterpolant(span, 'Eop', eop);
%   written = referenceSystem.writeInterpolant(ip, fullfile(tempdir, "arc.eopi"));
%
% KEYWORDS
%   interpolant, serialisation, Chebyshev, C interface, Earth orientation
%
% See also EARTHORIENTATIONINTERPOLANT, READINTERPOLANT, EVALUATEINTERPOLANT.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-27 21:10 (CEST, UTC+02:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        interpolant (1,1) struct
        file (1,1) string
    end

    requireAbsolutePath(file, "writeInterpolant", "file");
    required = ["panelStartMjd", "panelSpan", "degree", "quantity", ...
        "coefficient", "taiMinusUtc", "meta"];
    missing = required(~isfield(interpolant, required));
    if isempty(missing)
        % The meta keys the header needs are checked BEFORE the file is
        % opened, so a bad struct never leaves a truncated file behind.
        metaRequired = ["cipModel", "tidalCorrections"];
        missing = "meta." + metaRequired(~isfield(interpolant.meta, metaRequired));
    end
    if ~isempty(missing)
        error('referenceSystem:writeInterpolant:badInterpolant', ...
            'The interpolant is missing %s.', strjoin(missing, ", "));
    end

    fileId = fopen(file, 'w');
    if fileId < 0
        error('referenceSystem:writeInterpolant:cannotOpen', ...
            'Could not open %s for writing.', file);
    end
    cleanup = onCleanup(@() fclose(fileId));

    panelCount = numel(interpolant.panelStartMjd);
    % FORMAT 2. Introduced for a seventh channel, lod, which
    % earthOrientationInterpolant no longer fits; the header
    % stays 2 and the channel count is whatever the quantity line lists. BOTH
    % readers accept 1 and 2: the committed arc.eopi fixture is format 1 and
    % is the end-to-end evidence that the C side reads what MATLAB wrote.
    fprintf(fileId, 'referenceSystemInterpolant 2\n');
    fprintf(fileId, 'degree %d\n', interpolant.degree);
    fprintf(fileId, 'panelCount %d\n', panelCount);
    fprintf(fileId, 'panelSpan %.17g\n', interpolant.panelSpan);
    fprintf(fileId, 'firstPanelMjd %.17g\n', interpolant.panelStartMjd(1));
    fprintf(fileId, 'cipModel %s\n', interpolant.meta.cipModel);
    fprintf(fileId, 'tidalCorrections %d\n', interpolant.meta.tidalCorrections);
    for key = ["method", "zonalTides"]
        if isfield(interpolant.meta, key)
            fprintf(fileId, '%s %s\n', key, interpolant.meta.(key));
        end
    end
    fprintf(fileId, 'quantity %s\n', strjoin(interpolant.quantity, " "));
    fprintf(fileId, 'taiMinusUtc');
    fprintf(fileId, ' %.17g', interpolant.taiMinusUtc);
    fprintf(fileId, '\ncoefficient\n');

    for panelIndex = 1:panelCount
        for quantityIndex = 1:numel(interpolant.quantity)
            fprintf(fileId, '%.17g\n', ...
                interpolant.coefficient(:, quantityIndex, panelIndex));
        end
    end
    clear cleanup
end
