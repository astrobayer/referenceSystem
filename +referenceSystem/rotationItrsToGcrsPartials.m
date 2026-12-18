function [dRdXp, dRdYp, dRdDut1, info, dRdotdXp, dRdotdYp, ...
        dRdotdDut1] = rotationItrsToGcrsPartials(epoch, varargin)
%ROTATIONITRSTOGCRSPARTIALS Exact analytic EOP partials of the ITRS-to-GCRS rotation and rate.
%
%   [dRdXp, dRdYp, dRdDut1] = rotationItrsToGcrsPartials(epoch, 'Eop', eop)
%   [..., info] = rotationItrsToGcrsPartials(...)
%   [..., info, dRdotdXp, dRdotdYp, dRdotdDut1] = rotationItrsToGcrsPartials(...)
%
%   For estimating Earth orientation parameters alongside an orbit, or for
%   propagating their formal errors into a state. All three rotation partials
%   are ANALYTIC and cost about as much as one extra matrix product each.
%
%   WHICH PARTIAL FUNCTION TO USE. This function is the exact one: analytic,
%   exact to roundoff, with the rate partials dRdot/dp and the CipModel,
%   ApplySubdailyCorrection and InterpolationMethod options of
%   rotationItrsToGcrs. eopPartialsConstantAxis
%   is the cheap approximate one: constant-axis generators with a relative
%   error below 5e-6, but it accepts a rotation already computed ('Rotation')
%   or an 'Interpolant'. Use this function unless R is already at hand or the
%   interpolated path is in use.
%
%   THE EOP COME FROM AN Eop SERIES ONLY. Unlike rotationItrsToGcrs, this
%   function takes no EopFile, EopFormat or Interpolant: read the file with
%   readEop first, and use eopPartialsConstantAxis on the Interpolant path.
%
% INPUT ARGUMENTS
%   Name    Size   Type     Units  Description
%   ----    ----   ----     -----  -----------
%   epoch   1x1    struct   -      Epoch struct, N entries, UTC or any scale
%                                  convertTimeScale can take to UTC.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name              Size   Type      Default  Description
%   ----              ----   ----      -------  -----------
%   Eop               1x1    struct    none     Series from readEop. Required.
%   CipModel          1x1    string    "auto"   Precession-nutation model the
%                                               pole offsets dX and dY refer
%                                               to: "IAU2006/2000A" or
%                                               "IAU2000A". "auto" takes it
%                                               from the series' own metadata,
%                                               which is the right default
%                                               because the series declares it.
%                                               Any other value is refused by
%                                               cipCoordinates (unknownCipModel).
%   DifferenceStep    1x1    double    200      Half-offset h of the central
%                                               difference in seconds, for the
%                                               RATE partials only: they sample
%                                               at t-h and t+h and divide by
%                                               2h, EXACTLY the meaning the
%                                               same option has in
%                                               rotationItrsToGcrs.
%                                               Ignored when the rate partials
%                                               are not requested.
%   ApplySubdailyCorrection
%                     1x1    logical   true     Add the sub-daily ocean tide
%                                               and libration terms of
%                                               subdailyEopCorrection, as
%                                               rotationItrsToGcrs does. The
%                                               zonal tides are always removed
%                                               and restored by interpolateEop.
%   InterpolationMethod
%                     1x1    string    ""       Passed to interpolateEop
%                                               ("lagrange", "linear" or
%                                               "spline"), as in
%                                               rotationItrsToGcrs; "" leaves
%                                               interpolateEop's own default.
%
% OUTPUT ARGUMENTS
%   Name              Size    Type     Units      Description
%   ----              ----    ----     -----      -----------
%   dRdXp             3x3xN   double   1/rad      d R / d xp.
%   dRdYp             3x3xN   double   1/rad      d R / d yp.
%   dRdDut1           3x3xN   double   1/s        d R / d dut1, dut1 = UT1 - UTC.
%   info              1x1     struct   -          Fields below.
%   .cipModel         1x1     string   -          Model actually used.
%   .differenceStep   1x1     double   s          Step used for the rate
%                                                 partials, NaN if not asked for.
%   .rateConstruction 1x1     string   -          How the rate partials were
%                                                 formed. See METHOD.
%   .polarMotionUnits 1x1     string   -          "radian", stated because the
%                                                 series is published in arcsec.
%   dRdotdXp          3x3xN   double   1/(rad s)  d Rdot / d xp.
%   dRdotdYp          3x3xN   double   1/(rad s)  d Rdot / d yp.
%   dRdotdDut1        3x3xN   double   1/s^2      d Rdot / d dut1.
%
%   OUTPUTS ARE nargout-GATED AND ORDERED BY COST, the package's rule for
%   multi-output functions. The
%   three rotation partials are analytic and nearly free, info is free, and the
%   three rate partials each need two more evaluations - so asking for FIVE
%   outputs is where the cost changes.
%
%   info SITS FOURTH AND NOT LAST, WHICH DEPARTS FROM rotationItrsToGcrs ON
%   PURPOSE. There, the outputs are one series of increasing derivative order
%   and info is genuinely last and free. Here there are two GROUPS, and burying
%   info behind the expensive one makes the cheap path unable to report itself:
%   with info seventh, asking for provenance would trip the gate and compute
%   all three rate partials, and info.differenceStep = NaN - the value that
%   says no rate was computed - would be unreachable. The rule orders by
%   increasing cost, and info costs nothing.
%
% METHOD
%   ITRS is the terrestrial frame commonly called ECEF, here realized by the
%   ITRF consistent with the supplied EOP series; GCRS is commonly called ECI.
%
%   The rotation is assembled as R = (W Z Q)' - polar motion, then Earth
%   rotation, then precession-nutation, transposed because rsCore stores the
%   celestial-to-terrestrial product. Each EOP enters exactly one factor, which
%   is why the partials are analytic and cheap:
%
%     W = Rx(-yp) Ry(-xp) Rz(s')        [SOFA iauPom00, read from pom00.c]
%     Z = Rz(ERA)
%     Q = C2I(X, Y, s)
%
%     dR/dxp        = ( Rx(-yp) * (-Ry'(-xp)) * Rz(s') * Z * Q )'
%     dR/dyp        = ( (-Rx'(-yp)) * Ry(-xp) * Rz(s') * Z * Q )'
%     dR/ddut1      = ( W * Z'(ERA) * omega_ERA * Q )'
%
%   The minus signs are not decoration: iauPom00 applies Ry and Rx with NEGATED
%   arguments, so the chain rule contributes a factor of -1 to each of the two
%   polar-motion partials and to neither of the others.
%
%   omega_ERA IS iersConstants().eraRatePerUt1Second AND NOT earthRotationRate.
%   The two differ by 2.0e-8 relative, and iersConstants' help forbids using
%   its earthRotationRate to propagate an angle: it is a nominal mean rate,
%   while ERA is
%   exactly linear in UT1 with the slope 2*pi*1.00273781191135448/86400. Using
%   the wrong one biases every dut1 partial by 2e-8, systematically and
%   invisibly. earthRotationAngleRate() measures the same slope from iauEra00
%   and agrees with eraRatePerUt1Second to 6.8e-19 rad/s. Length of day does
%   not enter: LOD relates UT1 to TAI, not ERA to UT1.
%
%   THE RATE PARTIALS ARE THE DIFFERENCE OF TWO ANALYTIC PARTIALS, not the
%   derivative of a differenced quantity:
%
%     dRdot/dp  =  [ dR/dp (t+h) - dR/dp (t-h) ] / (2h),   h = DifferenceStep
%
%   Differentiate with respect to the parameter first, difference in time
%   second. h here IS the h of rotationItrsToGcrs's Rdot - the half-offset,
%   samples at t-h and t+h, divisor 2h - and the default 200 s is that
%   function's measured default, so with the defaults the rate partial is the
%   partial of the Rdot the rotation actually returns.
%   The other order - differentiating the already-differenced Rdot -
%   would agree only to the differencing error and would drift from Rdot as
%   the step changed. info.rateConstruction records which was done, because
%   the two are not interchangeable and a reader cannot tell from the numbers.
%
% ACCURACY
%   The rotation partials are exact to roundoff: they are closed-form products
%   of the same factors the rotation itself is built from, with one elementary
%   rotation replaced by its derivative. Verified against a central difference
%   of rotationItrsToGcrs with a perturbed EOP value; the derivation was
%   checked in an independent implementation before this file was written, with
%   residuals of 5.2e-11, 5.1e-11 and 4.0e-13 at the difference's own roundoff
%   floor.
%
%   THE RATE PARTIALS CARRY THE DIFFERENCING ERROR AND NOTHING BETTER. They are
%   O(h^2) accurate like Rdot, and the default h = 200 s is the measured
%   optimum rotationItrsToGcrs uses for Rdot itself; a smaller step trades
%   truncation for cancellation and the convergence block in the test report
%   shows where the floor is.
%
%   THERE ARE NO PARTIALS OF Rddot, AND THAT IS A DECISION. This function
%   delivers dR/dp and dRdot/dp; the second derivative is untouched.
%   Rddot exists because Qddot reaches 1.4e-10 m/s^2, the GRACE accelerometer
%   noise floor, which is a FORCE-MODEL argument: it matters to an integrator
%   propagating a state, not to an estimator solving for EOP. A normal matrix
%   is built from partials of the OBSERVED quantities, and no observation in
%   this toolbox's scope is a function of Rddot. Adding them would cost two
%   further evaluations per epoch, following the same ordering a second time, to
%   populate a block nothing multiplies. Recorded rather than left ambiguous:
%   the question was asked and answered, not overlooked. If an estimator ever
%   does need them, the construction is the one already used here and the
%   decision is cheap to reverse.
%
%   THE PARTIALS ARE PER RADIAN, NOT PER ARCSECOND. Polar motion is published
%   in arcseconds and dut1 in seconds; xp and yp reach this function in
%   RADIANS, as everywhere else in the toolbox, so a caller building a normal
%   matrix from an arcsecond-parameterised estimate must scale by
%   iersConstants().arcsecondsToRadians. info.polarMotionUnits says so on every
%   call, because a factor of 206265 in a partial is not visible in the answer.
%
% ERRORS
%   referenceSystem:rotationItrsToGcrsPartials:eopRequired
%   referenceSystem:rotationItrsToGcrsPartials:gatewayMissing
%   referenceSystem:cipCoordinates:unknownCipModel
%   referenceSystem:cipCoordinates:cipModelRequired
%       Raised on this function's behalf by cipCoordinates: CipModel is not a
%       known model, or is "auto" and the series declares none.
%   referenceSystem:interpolateEop:outOfRange
%   referenceSystem:interpolateEop:beforeUtcEpoch
%   referenceSystem:interpolateEop:missingValue
%   referenceSystem:interpolateEop:tooFewUsableRows
%       Raised on this function's behalf by interpolateEop.
%
% WARNINGS
%   referenceSystem:interpolateEop:preUtcRowsIgnored
%   referenceSystem:interpolateEop:predictedEop
%   referenceSystem:interpolateEop:extrapolatedEop
%       Raised on this function's behalf by interpolateEop; see there.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 5.
%   IAU SOFA release 20231011, iauPom00, iauC2ixys, iauEra00, iauSp00.
%
% EXAMPLE
%   file = fullfile(fileparts(which("setup_referenceSystem")), "data", "eopc04.1962-now");
%   eop = referenceSystem.readEop(file);
%   % Expected warning interpolateEop:preUtcRowsIgnored: this bundled series
%   % begins in 1962, and rows before 1972 are not UTC and are skipped.
%   utc = referenceSystem.daySecondToEpoch([57754 43200], "UTC");
%   [dRdXp, dRdYp, dRdDut1] = referenceSystem.rotationItrsToGcrsPartials(utc, ...
%       'Eop', eop);
%
% KEYWORDS
%   partial derivative, EOP, polar motion, UT1, estimation, POD, Jacobian,
%   ITRS, GCRS, ECEF, ECI
%
% See also ROTATIONITRSTOGCRS, EOPPARTIALSCONSTANTAXIS, INTERPOLATEEOP,
%   IERSCONSTANTS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-08-05 09:30 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        epoch (1,1) struct
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "rotationItrsToGcrsPartials", ["Eop"], varargin);
    data = dataArguments(dataPairs{:});
    for dataName = string(fieldnames(data))'
        options.(dataName) = data.(dataName);
    end
    if isempty(options.Eop)
        error('referenceSystem:rotationItrsToGcrsPartials:eopRequired', ...
            ['An Earth orientation series is required: pass Eop with the ', ...
            'output of readEop. There is no built-in default and no zero ', ...
            'fallback, for the reason rotationItrsToGcrs gives - a rotation ', ...
            'built from zero EOP is wrong by several metres and looks ', ...
            'entirely healthy, and so is its Jacobian.']);
    end

    wantRate = nargout > 4;
    [dRdXp, dRdYp, dRdDut1, resolvedModel] = localPartials(epoch, options);

    if wantRate
        % DifferenceStep is the HALF-OFFSET h, the meaning it has in
        % rotationItrsToGcrs: samples at t-h and t+h, divisor 2h.
        h = options.DifferenceStep;
        [beforeXp, beforeYp, beforeUt1] = localPartials( ...
            localShift(epoch, -h), options);
        [afterXp, afterYp, afterUt1] = localPartials( ...
            localShift(epoch, h), options);
        dRdotdXp = (afterXp - beforeXp)/(2*h);
        dRdotdYp = (afterYp - beforeYp)/(2*h);
        dRdotdDut1 = (afterUt1 - beforeUt1)/(2*h);
    else
        dRdotdXp = [];
        dRdotdYp = [];
        dRdotdDut1 = [];
    end

    step = options.DifferenceStep;
    if ~wantRate
        step = NaN;
    end
    % info REPORTS THE MODEL ACTUALLY USED, NOT THE OPTION AS GIVEN. With the
    % default "auto" the series decides, so echoing the
    % option back would answer a different question than the field name asks.
    % It comes from the first localPartials call, so the cheap path pays for
    % no extra evaluation.
    info = struct( ...
        'cipModel', resolvedModel, ...
        'differenceStep', step, ...
        'rateConstruction', "difference of two analytic partials", ...
        'polarMotionUnits', "radian");
end

% =========================== local functions ===========================

function shifted = localShift(epoch, offsetSeconds)
%LOCALSHIFT Move an epoch by offsetSeconds, keeping the split form.

    shifted = referenceSystem.normalizeEpoch(epoch);
    shifted.sec = shifted.sec + offsetSeconds;
    shifted = referenceSystem.normalizeEpoch(shifted);
end

function [dRdXp, dRdYp, dRdDut1, cipModel] = localPartials(epoch, options)
%LOCALPARTIALS The three analytic partials at one set of epochs.
%
%   Each EOP enters exactly one factor of R = (W Z Q)', so each partial is that
%   product with one elementary rotation replaced by its derivative. See METHOD.

    constants = referenceSystem.iersConstants();
    utc = referenceSystem.convertTimeScale( ...
        referenceSystem.normalizeEpoch(epoch), "UTC");

    % The same EOP sampling as rotationItrsToGcrs: interpolateEop takes the
    % sub-daily terms as a 'Correction' struct from subdailyEopCorrection;
    % ApplySubdailyCorrection is this function's switch for building it.
    % InterpolationMethod is passed on only when given, so that "" keeps
    % interpolateEop's own default, as in rotationItrsToGcrs.
    interpolation = {};
    if options.InterpolationMethod ~= ""
        interpolation = {'InterpolationMethod', options.InterpolationMethod};
    end
    correction = struct([]);
    if options.ApplySubdailyCorrection
        correction = referenceSystem.subdailyEopCorrection(utc);
    end
    if isempty(correction)
        sampled = referenceSystem.interpolateEop(options.Eop, utc, ...
            interpolation{:});
    else
        sampled = referenceSystem.interpolateEop(options.Eop, utc, ...
            interpolation{:}, 'Correction', correction);
    end
    tt = referenceSystem.convertTimeScale(utc, "TT");
    ut1 = referenceSystem.convertTimeScale(utc, "UT1", ...
        'Dut1', sampled.dut1);

    % Q comes from cipCoordinates and c2ixys. The gateway's dcmcip returns the
    % WHOLE rotation for a supplied CIP and is not a way to obtain Q alone.
    cipModel = options.CipModel;
    if cipModel == "auto" && isfield(sampled, 'meta') && ...
            isfield(sampled.meta, 'cipModel')
        cipModel = string(sampled.meta.cipModel);
    end

    try
        era = mexGateway('era00', ut1.day, ut1.sec);
        sPrime = mexGateway('sp00', tt.day, tt.sec);
        % THE MODEL IS RESOLVED FROM THE SERIES, EXACTLY AS rotationItrsToGcrs
        % DOES IT, AND THE OFFSETS COME FROM THE SAMPLE. The model is passed
        % by name ("IAU2006/2000A" or "IAU2000A", checked by cipCoordinates),
        % not as the C layer's integer code. The interpolated offsets are
        % passed as DX and DY rather than the sample as 'EopAtEpoch': the
        % model is already resolved above, so cipCoordinates is given both
        % halves explicitly and resolves nothing a second time.
        [cipX, cipY, cipS] = referenceSystem.cipCoordinates(tt, ...
            'DX', sampled.dX, 'DY', sampled.dY, ...
            'CipModel', cipModel);
        q = mexGateway('c2ixys', cipX, cipY, cipS);
    catch cause
        if strcmp(cause.identifier, 'MATLAB:UndefinedFunction')
            error('referenceSystem:rotationItrsToGcrsPartials:gatewayMissing', ...
                ['The rotation factors are evaluated in C through the MEX ', ...
                'gateway, which is not built. Run referenceSystem.buildMex.']);
        end
        rethrow(cause);
    end

    z = pageFrameRotation('z', era(:).');
    zDot = localPageRotationZDerivative(era(:).');

    xp = sampled.xp(:).';
    yp = sampled.yp(:).';
    sPrimeRow = sPrime(:).';

    % W = Rx(-yp) Ry(-xp) Rz(s'). THE NEGATED ARGUMENTS ARE WHY EACH POLAR
    % MOTION PARTIAL PICKS UP A FACTOR OF -1 and the dut1 one does not.
    rzSPrime = pageFrameRotation('z', sPrimeRow);
    ryXp = pageFrameRotation('y', -xp);
    rxYp = pageFrameRotation('x', -yp);
    w = pagemtimes(rxYp, pagemtimes(ryXp, rzSPrime));

    dWdXp = pagemtimes(rxYp, ...
        pagemtimes(-localPageRotationYDerivative(-xp), rzSPrime));
    dWdYp = pagemtimes(-localPageRotationXDerivative(-yp), ...
        pagemtimes(ryXp, rzSPrime));

    zq = pagemtimes(z, q);
    dRdXp = pagetranspose(pagemtimes(dWdXp, zq));
    dRdYp = pagetranspose(pagemtimes(dWdYp, zq));
    dRdDut1 = pagetranspose(pagemtimes(w, ...
        pagemtimes(zDot*constants.eraRatePerUt1Second, q)));
end

function m = localPageRotationZDerivative(angle)
%LOCALPAGEROTATIONZDERIVATIVE d/dtheta of pageFrameRotation('z', theta).
%   Matches rsRotationZFirstDerivative in mex/rsCore.c element for element.
%   THIS IS NOT A ROTATION - it is singular - which is exactly why rsCore
%   writes it out rather than calling iauRz on an identity.

    n = numel(angle);
    c = reshape(cos(angle), 1, 1, n);
    s = reshape(sin(angle), 1, 1, n);
    o = zeros(1, 1, n);
    m = [-s, c, o; -c, -s, o; o, o, o];
end

function m = localPageRotationYDerivative(angle)
%LOCALPAGEROTATIONYDERIVATIVE d/dtheta of pageFrameRotation('y', theta).

    n = numel(angle);
    c = reshape(cos(angle), 1, 1, n);
    s = reshape(sin(angle), 1, 1, n);
    o = zeros(1, 1, n);
    m = [-s, o, -c; o, o, o; c, o, -s];
end

function m = localPageRotationXDerivative(angle)
%LOCALPAGEROTATIONXDERIVATIVE d/dtheta of pageFrameRotation('x', theta).

    n = numel(angle);
    c = reshape(cos(angle), 1, 1, n);
    s = reshape(sin(angle), 1, 1, n);
    o = zeros(1, 1, n);
    m = [o, o, o; o, -s, c; o, -c, -s];
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Eop struct = struct([])
end
end
