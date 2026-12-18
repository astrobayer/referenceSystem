function interpolant = earthOrientationInterpolant(epoch, varargin)
%EARTHORIENTATIONINTERPOLANT Chebyshev panels for the ITRS to GCRS chain.
%
%   interpolant = earthOrientationInterpolant(epoch, 'Eop', eop)
%   interpolant = earthOrientationInterpolant(epoch, 'Eop', eop, Name, Value)
%
%   Fits the quantities the terrestrial-to-celestial rotation and its rate
%   need - the CIP X and Y, the CIO locator s, the two pole coordinates and
%   UT1 minus UTC - over the span covered by epoch, and returns them as
%   Chebyshev coefficients on consecutive panels, one channel per entry of
%   .quantity.
%
%   The result is accepted by rotationItrsToGcrs through its 'Interpolant'
%   option, and it is the same object the public C API evaluates, so an
%   integrator written in C can obtain the rotation with no MATLAB in its loop.
%
% INPUT ARGUMENTS
%   Name    Size   Type     Units  Description
%   ----    ----   ----     -----  -----------
%   epoch   1x1    struct   -      Epoch struct, N entries, scale UTC. Only the
%                                  earliest and latest entries are read: they
%                                  bound the span to be covered. N = 2 is the
%                                  usual call and N = 1 is refused, because a
%                                  single instant does not describe a span.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type     Default  Description
%   ----        ----   ----     -------  -----------
%   Eop         1x1    struct   none     Series from readEop. Required: the
%                                        pole and UT1 are measured and cannot
%                                        be modelled.
%   Degree      1x1    double   20       Chebyshev degree per panel. The
%                                        default is measured, not assumed -
%                                        see METHOD.
%   PanelSpan   1x1    double   1        Panel length in whole days. A
%                                        fraction of a day is refused with
%                                        nonIntegerPanelSpan: boundaries lie
%                                        on UTC midnight, where the EOP rows
%                                        change and leap seconds fall.
%   ApplySubdailyCorrection
%               1x1    logical  true     Whether the sub-daily ocean tide and
%                                        libration terms of
%                                        subdailyEopCorrection are folded into
%                                        the fitted pole and UT1. The zonal
%                                        tides are not governed by this: they
%                                        are always removed and restored by
%                                        interpolateEop. MUST MATCH the setting
%                                        the consumer uses; an interpolant
%                                        built without them is wrong by tens of
%                                        microarcseconds for a caller that
%                                        wants them, which is why the choice is
%                                        recorded in .meta rather than assumed.
%   Tolerance   1x1    double   0.5      Residual the fit must achieve, in
%                                        microarcseconds. Checked against
%                                        samples the fit has NOT seen. A fit
%                                        that misses it raises toleranceNotMet
%                                        rather than returning quietly. The
%                                        same number gates every channel, as
%                                        microarcseconds of rotation: dut1's
%                                        residual is converted at the ERA
%                                        rate, 15.04 uas per us.
%
% OUTPUT ARGUMENTS
%   Name              Size          Type     Units  Description
%   ----              ----          ----     -----  -----------
%   interpolant       1x1           struct   -      The panels. Fields below.
%   .panelStartMjd    Px1           double   d      UTC MJD at which each panel
%                                                   begins. Consecutive and
%                                                   equally spaced.
%   .panelSpan        1x1           double   d      Panel length.
%   .degree           1x1           double   -      Chebyshev degree.
%   .taiMinusUtc      Px1           double   s      TAI - UTC on each panel
%                                                   (37 s from 2017). The public C
%                                                   interface needs it to reach
%                                                   TT from UTC without a leap
%                                                   second table of its own, and
%                                                   a per-panel scalar is EXACT
%                                                   rather than approximate
%                                                   because a leap second may
%                                                   only fall on a panel
%                                                   boundary; one inside a
%                                                   panel is refused (see
%                                                   LEAP SECONDS).
%   .quantity         1xQ           string   -      Channel names, in column
%                                                   order. THE SINGLE AUTHORITY
%                                                   for the count Q and the
%                                                   order; no caller may assume
%                                                   either.
%   .coefficient      (D+1)xQxP     double   mixed  Chebyshev coefficients,
%                                                   D = degree, one column per
%                                                   entry of .quantity. Units
%                                                   by name: radians for X, Y,
%                                                   s, xp and yp; seconds for
%                                                   dut1.
%   .meta             1x1           struct   -      Provenance. Fields below.
%   .meta.residual    1xQ           double   mixed  Worst error against the
%                                                   direct chain at samples the
%                                                   fit did not see, one entry
%                                                   per entry of .quantity:
%                                                   microarcseconds for the
%                                                   five angles, microseconds
%                                                   for dut1.
%   .meta.tolerance   1x1           double   uas    Tolerance that was met (see
%                                                   Tolerance).
%   .meta.cipModel    1x1           string   -      Precession-nutation model
%                                                   the CIP offsets refer to.
%   .meta.eopFile     1x1           string   -      Series the fit was built on.
%   .meta.method      1x1           string   -      interpolateEop
%                                                   InterpolationMethod used.
%   .meta.zonalTides  1x1           string   -      interpolateEop ZonalTides
%                                                   setting used.
%   .meta.spanMjd     1x2           double   d      Span actually covered,
%                                                   which is the requested span
%                                                   rounded outward to whole
%                                                   panels.
%   .meta.tidalCorrections
%                     1x1           logical  -      Whether the sub-daily terms
%                                                   are in the fit: the
%                                                   ApplySubdailyCorrection
%                                                   setting. The field keeps
%                                                   its pre-7.0.0 name because
%                                                   it is the key
%                                                   writeInterpolant stores, so
%                                                   files written by earlier
%                                                   releases still read.
%   .meta.builtOn     1x1           string   -      Toolbox version and date.
%
% METHOD
%   ITRS is the terrestrial frame commonly called ECEF, here realized by the
%   ITRF consistent with the supplied EOP series; GCRS is commonly called ECI.
%
%   One panel per PanelSpan days, aligned to whole days so that panel
%   boundaries fall where the EOP series changes row. Inside a panel each
%   quantity is a Chebyshev expansion on Gauss-Lobatto nodes.
%
%   THE FITTED CHAIN IS THE DIRECT PATH'S. Each node is evaluated exactly as
%   rotationItrsToGcrs evaluates an epoch: interpolateEop with its defaults,
%   the sub-daily corrections when requested, and cipCoordinates with the
%   series' offsets. The length of day is not fitted; the rotation takes its
%   rate from the UT1 panels.
%
%   THE FIT IS NOT PERFORMED HERE. The nodes, the fit and the evaluation are
%   the C routines in mex/rsCheb.c, reached through the gateway. A second
%   implementation in MATLAB would be a second authority for the same
%   arithmetic, and the MATLAB path and the C API would then agree only by
%   inspection. They now share one fit by construction.
%
%   DEGREE 20 OVER ONE DAY IS MEASURED. The binding quantity is not the CIP,
%   which reaches its double-precision floor at degree 8 over a day, but the
%   sub-daily ocean tide and libration, whose semi-diurnal terms need degree 20
%   to reach 2.6e-7 uas. Degree 16 reaches 3.6e-4 uas and degree 12 only
%   0.2 uas.
%
%   THE RESIDUAL IS COMPUTED AT POINTS THE FIT HAS NOT SEEN. Evaluating at the
%   nodes returns the node values to roundoff by construction and would report
%   a residual of zero for any degree, which is worse than reporting none. The
%   check therefore samples the midpoints between nodes, where a Chebyshev fit
%   is at its weakest, and compares against the same direct chain
%   rotationItrsToGcrs would have evaluated.
%
%   LEAP SECONDS. A panel carries one TAI-UTC, so a leap second may fall on a
%   panel boundary and nowhere else. One-day panels always meet that; a
%   longer PanelSpan with a leap second strictly inside a panel is refused
%   with leapSecondInsidePanel. The panel that ENDS in a leap second takes its
%   last node at 23:59:60, the instant its own linear time reaches, with
%   UT1-UTC continued in that day's convention, so a span may cross a leap
%   second. The one second 23:59:60 has no MJD of its own, so
%   rotationItrsToGcrs refuses a sample inside it (insideLeapSecond) and the
%   C API returns RS_API_OUT_OF_RANGE for a difference shoulder that lands in
%   it.
%
% ACCURACY
%   With the default degree and panel span, against the direct chain:
%     CIP X, Y, s              better than 1e-4 uas
%     pole xp, yp              better than 1e-3 uas
%     UT1 - UTC                better than 1e-4 us
%   Measured on six spans of tests/data/eop20c04.txt between MJD 57655 and
%   57853: the worst readings were 6.8e-5 uas (Y), 4.9e-7 uas (xp) and
%   3.2e-8 us (dut1).
%   These are fit errors only. They do not improve on the EOP series itself,
%   whose own formal errors are tens of microarcseconds, and they are not a
%   claim about the accuracy of the rotation - only that interpolating it costs
%   nothing measurable against evaluating it directly.
%
%   The interpolant is C-infinity inside a panel and continuous but not
%   differentiable across a panel boundary, where the interpolated EOP rows
%   change slope - as they do on the direct path.
%
% ERRORS
%   referenceSystem:earthOrientationInterpolant:missingEop
%   referenceSystem:earthOrientationInterpolant:nonIntegerPanelSpan
%   referenceSystem:earthOrientationInterpolant:wrongScale
%   referenceSystem:earthOrientationInterpolant:singleEpoch
%   referenceSystem:earthOrientationInterpolant:spanNotCovered
%   referenceSystem:earthOrientationInterpolant:leapSecondInsidePanel
%   referenceSystem:earthOrientationInterpolant:toleranceNotMet
%   referenceSystem:earthOrientationInterpolant:rowsOffMidnight
%       The tolerance was not met and the EOP rows are not at midnight (EOP
%       20 C04 dPsiDEpsilon is sampled at 12h): the slope change at each row
%       lies inside a panel, which no Degree or PanelSpan can fit.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, chapter 5.
%
% EXAMPLE
%   file = fullfile(fileparts(which("setup_referenceSystem")), "data", "eopc04.1962-now");
%   eop = referenceSystem.readEop(file);
%   % Expected warning interpolateEop:preUtcRowsIgnored: this bundled series
%   % begins in 1962, and rows before 1972 are not UTC and are skipped.
%   span = referenceSystem.daySecondToEpoch([57754 0; 57764 0], "UTC");
%   ip = referenceSystem.earthOrientationInterpolant(span, 'Eop', eop);
%   utc = referenceSystem.daySecondToEpoch([57758 43200], "UTC");
%   R = referenceSystem.rotationItrsToGcrs(utc, 'Interpolant', ip);
%
% KEYWORDS
%   Chebyshev, interpolation, Earth orientation, CIP, polar motion, UT1,
%   ITRS, GCRS, ECEF, ECI, precise orbit determination
%
% See also ROTATIONITRSTOGCRS, CIPCOORDINATES, INTERPOLATEEOP, READEOP,
%   EVALUATEINTERPOLANT, WRITEINTERPOLANT.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-27 10:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        epoch (1,1) struct
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "earthOrientationInterpolant", ["Eop"], varargin);
    data = dataArguments(dataPairs{:});
    for dataName = string(fieldnames(data))'
        options.(dataName) = data.(dataName);
    end
    if ~isfield(options, 'Eop')
        error('referenceSystem:earthOrientationInterpolant:missingEop', ...
            ['An EOP series is required. The pole coordinates and UT1 are ', ...
            'measured quantities and there is no model to fall back on.']);
    end
    % A FRACTION OF A DAY IS REFUSED BY NAME. Before this check PanelSpan 0.5
    % or 1.5 failed inside the leap-second lookup with
    % normalizeEpoch:nonIntegerDay, an error that names neither this function
    % nor the option. Supporting it would put boundaries off midnight, where
    % neither the EOP rows nor the leap seconds change, and degree 20 over a
    % whole day already reaches 2.6e-7 uas: nothing measured asks for less.
    if options.PanelSpan ~= floor(options.PanelSpan)
        error('referenceSystem:earthOrientationInterpolant:nonIntegerPanelSpan', ...
            ['PanelSpan is %g days. Panels are whole UTC days, so that every ', ...
            'boundary falls on midnight, where the EOP series changes row and ', ...
            'a leap second can fall; use a whole number of days.'], ...
            options.PanelSpan);
    end
    epoch = referenceSystem.normalizeEpoch(epoch);
    if epoch.scale ~= "UTC"
        error('referenceSystem:earthOrientationInterpolant:wrongScale', ...
            ['The span is given in UTC, not %s. It is not converted for you, ', ...
            'because a span silently reinterpreted in another scale is a ', ...
            'panel grid that no longer aligns with the EOP series rows.'], ...
            epoch.scale);
    end

    requestedMjd = epoch.day + epoch.sec / 86400;
    if numel(requestedMjd) < 2
        error('referenceSystem:earthOrientationInterpolant:singleEpoch', ...
            ['A single instant does not describe a span. Supply at least ', ...
            'two epochs; the earliest and the latest are what is read.']);
    end

    % Panels are aligned to whole days rather than to the requested start, so
    % that a boundary falls where the EOP series changes row and two callers
    % asking for overlapping spans get the SAME panels rather than two grids
    % offset by an arbitrary fraction of a day.
    firstStart = floor(min(requestedMjd) / options.PanelSpan) * options.PanelSpan;
    lastStart = floor(max(requestedMjd) / options.PanelSpan) * options.PanelSpan;
    panelStartMjd = (firstStart:options.PanelSpan:lastStart)';
    panelCount = numel(panelStartMjd);

    % A PANEL CARRIES ONE TAI-UTC, SO A LEAP SECOND MAY FALL ON A PANEL BOUNDARY
    % AND NOWHERE ELSE. One-day panels always meet that, because leap seconds
    % start a UTC day. A longer PanelSpan can put one strictly inside a
    % panel, and that is refused here by name - without this check it
    % surfaced as toleranceNotMet, with advice to raise Degree that could not
    % help.
    taiMinusUtcAtStart = localTaiMinusUtc(panelStartMjd);
    for k = 1:panelCount
        panelEnd = panelStartMjd(k) + options.PanelSpan;
        interiorDay = (floor(panelStartMjd(k)) + 1:ceil(panelEnd) - 1)';
        interiorDay = interiorDay(interiorDay > panelStartMjd(k) & interiorDay < panelEnd);
        if isempty(interiorDay)
            continue
        end
        changed = localTaiMinusUtc(interiorDay) ~= taiMinusUtcAtStart(k);
        if any(changed)
            error('referenceSystem:earthOrientationInterpolant:leapSecondInsidePanel', ...
                ['A leap second starts MJD %d, which lies inside panel %d ', ...
                '(MJD %g to %g). A panel carries one TAI-UTC and cannot straddle ', ...
                'a leap second. Choose a PanelSpan that puts a panel boundary on ', ...
                'that day; PanelSpan 1 always does.'], ...
                interiorDay(find(changed, 1)), k, panelStartMjd(k), panelEnd);
        end
    end

    % All nodes of all panels in one column, so the chain below is evaluated
    % once for the whole interpolant rather than once per panel. At a ten-day
    % span that is one call of 210 epochs instead of ten calls of 21.
    nodeCount = options.Degree + 1;
    nodeMjd = zeros(nodeCount, panelCount);
    for k = 1:panelCount
        nodeMjd(:, k) = mexGateway('chebnodes', panelStartMjd(k), ...
            options.PanelSpan, options.Degree);
    end
    [value, cipModel, interpolation] = localEvaluateChain(nodeMjd(:), ...
        options.Eop, options.ApplySubdailyCorrection);

    % THE LAST NODE OF A PANEL THAT ENDS IN A LEAP SECOND IS TAKEN AT 23:59:60,
    % AS THE LEFT LIMIT OF ITS OWN PANEL. Taken at 0h of the next day, as it
    % once was, it falls where the series has already stepped:
    % with the sub-daily terms, UT1-UTC read +0.591313 s at 2017-01-01 0h
    % against -0.408687 s one second before 23:59:60, so the panel fitted a
    % one-second step and the build failed at 3.58e5. At 23:59:60 the TT, the
    % CIP, the pole and UT1-UTC all continue the panel smoothly. The node is
    % row 1 of its panel: rsChebNodes puts u = cos(0) = 1, the panel's end,
    % first.
    %
    % THE STEP IN TAI-UTC IS NOT SUBTRACTED HERE. It once was, because
    % interpolateEop reported UT1-UTC at 23:59:60 in the new day's
    % convention. That was interpolateEop's defect, not a property of the
    % second, and it also turned the Earth one second ahead on the direct path.
    % It is fixed there, so nothing is subtracted here: doing both would fit
    % the one-second step again.
    taiMinusUtcAtEnd = localTaiMinusUtc(panelStartMjd + options.PanelSpan);
    endsInLeap = find(taiMinusUtcAtEnd ~= taiMinusUtcAtStart);
    if ~isempty(endsInLeap)
        endRow = (endsInLeap - 1) * nodeCount + 1;
        leapDay = panelStartMjd(endsInLeap) + options.PanelSpan - 1;
        assert(all(nodeMjd(endRow) == leapDay + 1), ...
            'The end node of a panel is not the first node of its block.');
        value(endRow, :) = localEvaluateEpochs(referenceSystem.daySecondToEpoch( ...
            [leapDay, repmat(86400, numel(leapDay), 1)], "UTC"), ...
            options.Eop, options.ApplySubdailyCorrection);
    end

    % THE CHANNEL COUNT IS TAKEN FROM THE DATA, NOT WRITTEN DOWN A SECOND
    % TIME. localQuantityNames is the single authority for what the columns
    % are - six, since a length-of-day channel added for format 2 was removed
    % again - and everything else counts them.
    coefficient = zeros(nodeCount, size(value, 2), panelCount);
    for k = 1:panelCount
        rows = (k - 1) * nodeCount + (1:nodeCount);
        coefficient(:, :, k) = mexGateway('chebfit', value(rows, :));
    end

    interpolant = struct( ...
        'panelStartMjd', panelStartMjd, ...
        'panelSpan', options.PanelSpan, ...
        'degree', options.Degree, ...
        'quantity', localQuantityNames(), ...
        'taiMinusUtc', localTaiMinusUtc(panelStartMjd), ...
        'coefficient', coefficient, ...
        'meta', struct());

    residual = localResidual(interpolant, options.Eop, ...
        options.ApplySubdailyCorrection);
    % Every channel is gated as the angle it becomes: dut1's residual in
    % microseconds turns the Earth by the ERA rate, 15.04 uas per us.
    name = string(interpolant.quantity);
    constants = referenceSystem.iersConstants();
    asAngle = residual;
    isUt1 = name == "dut1";
    asAngle(isUt1) = residual(isUt1) * ...
        referenceSystem.earthRotationAngleRate() / constants.arcsecondsToRadians;
    if any(asAngle > options.Tolerance)
        [worst, worstIndex] = max(asAngle);
        % A SERIES WHOSE ROWS ARE NOT AT MIDNIGHT IS NAMED (since 7.2.0).
        % The interpolated EOP change slope at every row; panels are whole
        % UTC days bounded at midnight, where a leap second can fall, so a
        % series sampled at noon (EOP 20 C04 dPsiDEpsilon) puts that kink
        % inside every panel. No Degree and no PanelSpan removes it: 3.77 uas
        % against the default 0.5 uas, measured on the CI runner. The advice
        % "raise Degree or shorten PanelSpan" given until then could not help.
        rowFraction = mod(options.Eop.mjd, 1);
        if any(rowFraction ~= 0)
            error('referenceSystem:earthOrientationInterpolant:rowsOffMidnight', ...
                ['The fit reached %.4g uas of rotation in %s against a ', ...
                'tolerance of %.4g uas. The EOP rows lie at %g h UTC, not at ', ...
                'midnight, so the slope change of the interpolated series at ', ...
                'every row falls inside a panel, and neither Degree nor ', ...
                'PanelSpan can fit it. Use a series sampled at 0h (EOP 20 C04, ', ...
                'finals2000A), raise Tolerance above the figure reached, or ', ...
                'use rotationItrsToGcrs with ''Eop'' directly.'], worst, ...
                name(worstIndex), options.Tolerance, 24*rowFraction(find( ...
                rowFraction ~= 0, 1)));
        end
        error('referenceSystem:earthOrientationInterpolant:toleranceNotMet', ...
            ['The fit reached %.4g uas of rotation in %s against a tolerance ', ...
            'of %.4g uas (dut1 counted at 15.04 uas per us). Raise Degree or ', ...
            'shorten PanelSpan: over one day, degree 12 reaches about 0.2 uas, ', ...
            'degree 16 3.6e-4 uas and degree 20 2.6e-7 uas.'], worst, ...
            name(worstIndex), options.Tolerance);
    end

    versionInfo = referenceSystem.toolboxVersion();
    interpolant.meta = struct( ...
        'residual', residual, ...
        'tolerance', options.Tolerance, ...
        'cipModel', cipModel, ...
        'eopFile', options.Eop.meta.file, ...
        'method', interpolation.method, ...
        'zonalTides', interpolation.zonalTides, ...
        'spanMjd', [panelStartMjd(1), panelStartMjd(end) + options.PanelSpan], ...
        'tidalCorrections', options.ApplySubdailyCorrection, ...
        'builtOn', versionInfo.generator);
end

function [value, cipModel, interpolation] = localEvaluateChain(mjd, eop, applyTidal)
%LOCALEVALUATECHAIN The fitted quantities at a column of UTC MJD.
%   One place, called by both the fit and the residual check, so that the
%   thing being fitted and the thing it is compared against cannot drift
%   apart. The sub-daily corrections are applied here when requested: they
%   are the physics that decides the degree.

    utc = referenceSystem.daySecondToEpoch( ...
        [floor(mjd), (mjd - floor(mjd)) * 86400], "UTC");
    [value, cipModel, interpolation] = localEvaluateEpochs(utc, eop, applyTidal);
end

function [value, cipModel, interpolation] = localEvaluateEpochs(utc, eop, applyTidal)
%LOCALEVALUATEEPOCHS The fitted quantities at a UTC epoch struct.
%   Takes the epoch itself so that the one instant an MJD cannot name,
%   23:59:60 of a leap-second day, can be evaluated by the same chain.

    if applyTidal
        correction = referenceSystem.subdailyEopCorrection(utc);
        eopAt = referenceSystem.interpolateEop(eop, utc, ...
            'Correction', correction);
    else
        eopAt = referenceSystem.interpolateEop(eop, utc);
    end
    tt = referenceSystem.convertTimeScale(utc, "TT");
    [X, Y, s] = referenceSystem.cipCoordinates(tt, 'EopAtEpoch', eopAt);

    value = [X, Y, s, eopAt.xp, eopAt.yp, eopAt.dut1];
    assert(size(value, 2) == numel(localQuantityNames()), ...
        'localEvaluateEpochs and localQuantityNames disagree on the columns.');
    cipModel = eopAt.meta.cipModel;
    interpolation = struct('method', eopAt.meta.interpolationMethod, ...
        'zonalTides', eopAt.meta.zonalTides);
end

function residual = localResidual(interpolant, eop, applyTidal)
%LOCALRESIDUAL Worst error at samples the fit has not seen, per quantity.
%   The midpoints between nodes, where a Chebyshev fit is at its weakest.
%   Evaluating at the nodes themselves would return the node values to
%   roundoff for any degree and report a residual of zero, which is a worse
%   answer than reporting none.
%
%   Units: microarcseconds for the five angles, microseconds for dut1. The
%   two are not mixed in one number because a tolerance that meant different
%   things in different columns would be a tolerance nobody could reason about.

    nodeCount = interpolant.degree + 1;
    panelCount = numel(interpolant.panelStartMjd);

    sampleMjd = zeros(nodeCount - 1, panelCount);
    fitted = zeros((nodeCount - 1) * panelCount, ...
        size(interpolant.coefficient, 2));
    for k = 1:panelCount
        node = mexGateway('chebnodes', interpolant.panelStartMjd(k), ...
            interpolant.panelSpan, interpolant.degree);
        midpoint = 0.5 * (node(1:end-1) + node(2:end));
        sampleMjd(:, k) = midpoint;
        rows = (k - 1) * (nodeCount - 1) + (1:nodeCount - 1);
        fitted(rows, :) = mexGateway('chebeval', ...
            interpolant.coefficient(:, :, k), interpolant.panelStartMjd(k), ...
            interpolant.panelSpan, midpoint);
    end

    truth = localEvaluateChain(sampleMjd(:), eop, applyTidal);
    difference = abs(fitted - truth);

    % Radians to microarcseconds for the angles; seconds to microseconds for
    % dut1. The conversion is spelled out rather than taken from
    % iersConstants.arcsecondsToRadians inverted, because inverting a constant
    % named for the other direction is how a factor of pi goes missing.
    % THE SCALE IS BUILT FROM THE QUANTITY NAMES: dut1 is seconds and the
    % other five are angles.
    name = string(interpolant.quantity);
    radiansToMicroarcseconds = 648000 / pi * 1e6;
    scale = repmat(radiansToMicroarcseconds, 1, numel(name));
    scale(name == "dut1") = 1e6;
    residual = max(difference, [], 1) .* scale;
end

function name = localQuantityNames()
%LOCALQUANTITYNAMES The fitted channels, in column order. THE ONE AUTHORITY.
%   Everything else counts these or looks them up by name: the coefficient
%   array is sized from the data, the residual scale is built from the names,
%   and the tolerance gate selects the angular ones by name. Adding a channel
%   means editing this list and localEvaluateChain, and an assertion there
%   refuses the two to disagree.

    name = ["X", "Y", "s", "xp", "yp", "dut1"];
end

function taiMinusUtc = localTaiMinusUtc(panelStartMjd)
%LOCALTAIMINUSUTC TAI minus UTC at the start of each panel, in seconds.
%   Obtained by converting and differencing rather than by reading the leap
%   second table directly, so that this function and every other consumer of
%   TAI in the toolbox agree by construction about what the offset is.

    utc = referenceSystem.daySecondToEpoch( ...
        [panelStartMjd, zeros(numel(panelStartMjd), 1)], "UTC");
    tai = referenceSystem.convertTimeScale(utc, "TAI");
    taiMinusUtc = (tai.day - utc.day) * 86400 + (tai.sec - utc.sec);
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Eop (1,1) struct
end
end
