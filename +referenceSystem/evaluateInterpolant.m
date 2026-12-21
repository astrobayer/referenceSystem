function value = evaluateInterpolant(interpolant, mjd, panelIndex)
%EVALUATEINTERPOLANT Evaluate one panel of an Earth orientation interpolant.
%
%   value = evaluateInterpolant(interpolant, mjd, panelIndex)
%
%   Returns the fitted quantities at the given UTC MJD, one column per entry
%   of interpolant.quantity, read from the panel at panelIndex.
%
%   This is the low-level reader. rotationItrsToGcrs selects the panel and
%   assembles the rotation itself when given 'Interpolant'; this function is
%   how the panels are reached directly, and it is what the C API exposes.
%
% INPUT ARGUMENTS
%   Name          Size   Type     Units  Description
%   ----          ----   ----     -----  -----------
%   interpolant   1x1    struct   -      Output of earthOrientationInterpolant.
%   mjd           Nx1    double   d      UTC Modified Julian Dates, all inside
%                                        the named panel.
%   panelIndex    1x1    double   -      Index into interpolant.panelStartMjd.
%
% OUTPUT ARGUMENTS
%   Name    Size   Type     Units  Description
%   ----    ----   ----     -----  -----------
%   value   NxQ    double   mixed  One column per entry of interpolant.quantity,
%                                  Q = numel(interpolant.quantity), in that
%                                  order. Units by name: radians for X, Y, s,
%                                  xp and yp; seconds for dut1. A file of
%                                  format 2 may also carry lod, in seconds.
%
% METHOD
%   Clenshaw evaluation in mex/rsCheb.c, reached through the gateway, so this
%   function and the public C API share one evaluator rather than agreeing by
%   inspection. The panel is not searched for here: the caller names it,
%   because in an integrator hot loop the panel changes once per day and
%   searching for it at every step would cost more than the evaluation.
%
%   THE TIME IS A DECIMAL UTC MJD, NOT AN EPOCH STRUCT, DELIBERATELY. This is
%   the MATLAB twin of the public C API (mex/rsApi.h), which takes a decimal
%   MJD, and it sits in an integrator's hot loop where building an epoch
%   struct per call would cost more than the Clenshaw sum. The price is
%   resolution: a double near MJD 60000 resolves about 7e-12 d, roughly
%   0.6 microseconds. The fitted channels move by a negligible amount in that
%   time, but a caller forming the Earth rotation angle from the same decimal
%   MJD carries up to about 5e-11 rad (10 uas) from it. A sample inside a
%   leap second (23:59:60) has no decimal MJD of its own; rotationItrsToGcrs,
%   which takes an epoch struct, refuses it there by name.
%
% ACCURACY
%   Exact to roundoff against the coefficients it is given. The accuracy of
%   those coefficients against the direct chain is earthOrientationInterpolant's
%   claim and is recorded in interpolant.meta.residual.
%
% ERRORS
%   referenceSystem:evaluateInterpolant:badPanel
%   referenceSystem:evaluateInterpolant:outOfPanel   An mjd outside
%       [panelStartMjd(k), panelStartMjd(k) + panelSpan]; the message names
%       the panel's range.
%   referenceSystem:evaluateInterpolant:gatewayMissing
%
% REFERENCES
%   mex/rsApi.h and mex/rsCheb.h for the same evaluation on the C side.
%
% EXAMPLE
%   file = fullfile(fileparts(which("setup_referenceSystem")), "data", "eopc04.1962-now");
%   eop = referenceSystem.readEop(file);
%   % Expected warning interpolateEop:preUtcRowsIgnored: this bundled series
%   % begins in 1962, and rows before 1972 are not UTC and are skipped.
%   span = referenceSystem.daySecondToEpoch([57754 0; 57755 0], "UTC");
%   ip = referenceSystem.earthOrientationInterpolant(span, 'Eop', eop);
%   value = referenceSystem.evaluateInterpolant(ip, 57754.5, 1);
%
% KEYWORDS
%   Chebyshev, evaluation, Earth orientation, interpolation
%
% See also EARTHORIENTATIONINTERPOLANT, ROTATIONITRSTOGCRS, READINTERPOLANT.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-27 10:40 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        interpolant (1,1) struct
        mjd (:,1) double {mustBeFinite}
        panelIndex (1,1) double {mustBeInteger, mustBePositive}
    end

    if panelIndex > numel(interpolant.panelStartMjd)
        error('referenceSystem:evaluateInterpolant:badPanel', ...
            ['Panel %d was asked for and the interpolant holds %d. The ', ...
            'panel is named by the caller rather than searched for, so an ', ...
            'index past the end is a caller error and not an extrapolation.'], ...
            panelIndex, numel(interpolant.panelStartMjd));
    end

    try
        value = mexGateway('chebeval', interpolant.coefficient(:, :, panelIndex), ...
            interpolant.panelStartMjd(panelIndex), interpolant.panelSpan, mjd);
    catch cause
        if strcmp(cause.identifier, 'MATLAB:UndefinedFunction')
            error('referenceSystem:evaluateInterpolant:gatewayMissing', ...
                ['The panels are evaluated in C through the MEX gateway, ', ...
                'which is not built. Run referenceSystem.buildMex once.']);
        end
        if strcmp(cause.identifier, 'referenceSystem:mex:outOfPanel')
            % The gateway knows only that some epoch missed its panel; the
            % range and the remedy are added here, under this function's name.
            panelStart = interpolant.panelStartMjd(panelIndex);
            error('referenceSystem:evaluateInterpolant:outOfPanel', ...
                ['The epochs span MJD %.6f to %.6f and panel %d covers MJD ', ...
                '%.6f to %.6f. Chebyshev panels diverge outside their ', ...
                'interval, so this is refused. Name the panel of each epoch, ', ...
                'e.g. with discretize against interpolant.panelStartMjd and ', ...
                'its end, or use rotationItrsToGcrs, which selects panels.'], ...
                min(mjd), max(mjd), panelIndex, panelStart, ...
                panelStart + interpolant.panelSpan);
        end
        rethrow(cause);
    end
end
