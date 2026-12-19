function [dRdXp, dRdYp, dRdDut1, info] = eopPartialsConstantAxis(epoch, varargin)
%EOPPARTIALSCONSTANTAXIS Approximate EOP partials of the ITRS-to-GCRS rotation, constant-axis.
%
%   [dRdXp, dRdYp, dRdDut1] = eopPartialsConstantAxis(epoch, 'Eop', eop)
%   [dRdXp, dRdYp, dRdDut1] = eopPartialsConstantAxis(epoch, 'Interpolant', ip)
%   [dRdXp, dRdYp, dRdDut1] = eopPartialsConstantAxis(epoch, 'Rotation', R)
%   [..., info] = eopPartialsConstantAxis(...)
%
%   Returns the partial derivatives of the terrestrial-to-celestial rotation
%   R with respect to the two pole coordinates xp, yp and to dut1 = UT1 - UTC,
%   formed as R times a constant generator. These are the columns a
%   least-squares adjustment needs when the Earth orientation parameters are
%   estimated rather than held fixed - in precise orbit determination, in
%   terrestrial frame realisation, and wherever an observation residual has
%   to be differentiated with respect to the pole.
%
%   WHICH PARTIAL FUNCTION TO USE. rotationItrsToGcrsPartials is the exact
%   one: analytic, exact to roundoff, with the rate partials dRdot/dp and the
%   CipModel, ApplySubdailyCorrection and InterpolationMethod options of
%   rotationItrsToGcrs. This function is the cheap approximate one: its
%   relative error is of order the pole offset, below 5e-6 (see ACCURACY),
%   but it accepts a rotation already computed ('Rotation') or an
%   'Interpolant', and with 'Rotation' it
%   costs three matrix products. Use rotationItrsToGcrsPartials unless R is
%   already at hand or the interpolated path is in use.
%
% INPUT ARGUMENTS
%   Name    Size   Type     Units  Description
%   ----    ----   ----     -----  -----------
%   epoch   1x1    struct   -      Epoch struct, N entries, any scale that
%                                  rotationItrsToGcrs accepts.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name          Size   Type     Default  Description
%   ----          ----   ----     -------  -----------
%   Eop           1x1    struct   none     Series from readEop, as
%                                          rotationItrsToGcrs takes it.
%   Interpolant   1x1    struct   []       Panels from
%                                          earthOrientationInterpolant. Give
%                                          Eop or Interpolant, not both
%                                          (conflictingEopSource).
%   ApplySubdailyCorrection
%                 1x1    logical  true     Passed to rotationItrsToGcrs, with
%                                          its default. Must match an
%                                          Interpolant's setting, or the call
%                                          is refused with tidalMismatch - set
%                                          it false for an interpolant built
%                                          without the sub-daily terms.
%   CipModel      1x1    string   "auto"   Passed to rotationItrsToGcrs, with
%                                          its default; see there.
%   Rotation      3x3xN   double  []       A rotation ITRS to GCRS already
%                                          computed for these epochs, in the
%                                          "pages" layout. Supply it and the
%                                          chain is not evaluated again; the
%                                          partials are three matrix products,
%                                          and Eop, Interpolant,
%                                          ApplySubdailyCorrection and
%                                          CipModel are not read.
%
% OUTPUT ARGUMENTS
%   Name      Size     Type     Units    Description
%   ----      ----     ----     -----    -----------
%   dRdXp     3x3xN    double   1/rad    dR/dxp.
%   dRdYp     3x3xN    double   1/rad    dR/dyp.
%   dRdDut1   3x3xN    double   1/s      dR/d(UT1-UTC), the eop field dut1.
%   info      1x1      struct   -        Fields below.
%   .generatorAxis     3x3  double  -,rad/s  The three terrestrial axes used,
%                                        one column per output, in output
%                                        order; the dut1 column carries omega.
%   .rotationSupplied  1x1  logical  -   Whether the caller provided R.
%
% METHOD
%   ITRS is the terrestrial frame commonly called ECEF, here realized by the
%   ITRF consistent with the supplied EOP series; GCRS is commonly called ECI.
%
%   Every one of the three has the same shape:
%
%       dR/dp = R * skew(a_p)
%
%   with a_p a CONSTANT axis in the terrestrial frame. Each parameter enters
%   the product W*R3(theta)*Q through exactly one factor, and with the
%   identity skew(R*v) = R*skew(v)*R' its derivative is R times a skew
%   generator. That generator is constant only to first order in the pole
%   offset - the exact axis is turned by W itself - which is the
%   approximation ACCURACY quantifies. The axes are
%
%       xp        a = ( 0, -1,  0)
%       yp        a = (-1,  0,  0)
%       UT1-UTC   a = ( 0,  0,  omega)      omega from earthRotationAngleRate
%
%   xp ROTATES ABOUT MINUS Y AND yp ABOUT MINUS X, not the other way round.
%   iauPom00 builds W = R1(-yp)*R2(-xp)*R3(s'), the transpose of TN36
%   equation 5.3, so xp enters through the SECOND-axis factor and yp through
%   the first, each with a negated argument. The natural reading of "the x
%   pole coordinate" is a rotation about x, and it is wrong; the
%   finite-difference test holds the assignment.
%
%   omega is earthRotationAngleRate(), which agrees with
%   iersConstants().eraRatePerUt1Second, the value rotationItrsToGcrsPartials
%   uses, to 6.8e-19 rad/s.
%
%   THE SIGNS WERE MEASURED, NOT DERIVED FROM THE FACTOR ORDER OF iauPom00.
%   The generators were finite-differenced against rsRotationItrsToGcrs
%   itself, so the code being differentiated is the authority for its own
%   derivative. A sign error in a partial does not announce itself - it slows
%   a least-squares convergence or biases an estimate, and it looks like a
%   modelling problem rather than a defect. The measurement also produced a
%   free check: all three generators came out SKEW-SYMMETRIC, which the
%   generator of a rotation must be and which a finite difference has no way
%   to satisfy by accident.
%
% ACCURACY
%   The constant-axis form neglects the turn of each axis by the polar motion
%   matrix W, an angle of at most sqrt(xp^2 + yp^2) in radians. The relative
%   error of a partial, against its largest element, is of that order and at
%   most 1/cos(45 deg) times it: about 1e-6 to 2e-6 at 2017 (yp = 0.263
%   arcsec), and below 5e-6 for every pole the C04 series records
%   (|xp| < 0.33 and |yp| < 0.60 arcsec). The yp partial is exact to roundoff, because yp
%   enters W through its outermost factor. A test holds these partials to
%   rotationItrsToGcrsPartials at that bound. The exact form would carry the
%   pole through each generator; it is not used here because
%   rotationItrsToGcrsPartials already provides it.
%
%   The partials are derivatives of the rotation they are formed from: of the
%   direct path with 'Eop', of the interpolated rotation with 'Interpolant',
%   which differs from the direct one by the fit residual in
%   interpolant.meta, and of the caller's R with 'Rotation'.
%
% ERRORS
%   referenceSystem:eopPartialsConstantAxis:sizeMismatch
%   referenceSystem:rotationItrsToGcrs:eopRequired
%   referenceSystem:rotationItrsToGcrs:conflictingEopSource
%       Both Eop and Interpolant were given.
%   referenceSystem:rotationItrsToGcrs:tidalMismatch
%       ApplySubdailyCorrection differs from the Interpolant's setting.
%   referenceSystem:rotationItrsToGcrs:cipModelMismatch
%   referenceSystem:rotationItrsToGcrs:unknownCipModel
%   referenceSystem:rotationItrsToGcrs:badInterpolant
%   referenceSystem:rotationItrsToGcrs:outsideInterpolant
%   referenceSystem:rotationItrsToGcrs:gatewayMissing
%       Raised on this function's behalf by rotationItrsToGcrs when no
%       Rotation is supplied; see there for its EOP errors as well.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, chapter 5.
%
% EXAMPLE
%   file = fullfile(fileparts(which("setup_referenceSystem")), "data", "eopc04.1962-now");
%   eop = referenceSystem.readEop(file);
%   % Expected warning interpolateEop:preUtcRowsIgnored: this bundled series
%   % begins in 1962, and rows before 1972 are not UTC and are skipped.
%   utc = referenceSystem.daySecondToEpoch([57754 0], "UTC");
%   [dRdXp, dRdYp, dRdDut1] = referenceSystem.eopPartialsConstantAxis(utc, ...
%       'Eop', eop);
%
% KEYWORDS
%   partial derivative, Earth orientation, polar motion, UT1, least squares,
%   precise orbit determination, ITRS, GCRS, ECEF, ECI
%
% See also ROTATIONITRSTOGCRSPARTIALS, ROTATIONITRSTOGCRS,
%   EARTHROTATIONANGLERATE, INTERPOLATEEOP.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-27 20:10 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        epoch (1,1) struct
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "eopPartialsConstantAxis", ["Eop" "Interpolant"], varargin);
    data = dataArguments(dataPairs{:});
    if isempty(options.Rotation)
        % The two options are always passed on; their defaults are
        % rotationItrsToGcrs's own, so a call that omits them is unchanged.
        forwarded = {'ApplySubdailyCorrection', options.ApplySubdailyCorrection, ...
            'CipModel', options.CipModel};
        if ~isempty(data.Eop)
            forwarded = [forwarded, {'Eop', data.Eop}];
        end
        if ~isempty(data.Interpolant)
            forwarded = [forwarded, {'Interpolant', data.Interpolant}];
        end
        rotation = referenceSystem.rotationItrsToGcrs(epoch, forwarded{:});
        rotationSupplied = false;
    else
        % A caller in an estimation loop already has R and should not pay for
        % it twice; the partials are then three matrix products. The size is
        % checked against the epoch rather than trusted, because a rotation
        % from a different arc would give partials that are individually
        % well-formed and collectively meaningless.
        epochCount = numel(epoch.day);
        % size() of a 3-by-3-by-1 returns [3 3], because MATLAB drops trailing
        % singleton dimensions - so isequal against [3 3 1] failed for every
        % single-epoch call. size(x,3) returns 1 for a 3-by-3, which is the
        % right question to ask.
        if size(options.Rotation, 1) ~= 3 || size(options.Rotation, 2) ~= 3 ...
                || size(options.Rotation, 3) ~= epochCount
            error('referenceSystem:eopPartialsConstantAxis:sizeMismatch', ...
                ['The supplied rotation is %s and the epoch has %d entries, ', ...
                'so it must be 3-by-3-by-%d.'], ...
                mat2str([size(options.Rotation, 1), size(options.Rotation, 2), ...
                size(options.Rotation, 3)]), epochCount, epochCount);
        end
        rotation = options.Rotation;
        rotationSupplied = true;
    end

    omega = referenceSystem.earthRotationAngleRate();

    % Columns are the three outputs, in the order they are returned. One place,
    % so the help text, the info struct and the arithmetic cannot disagree
    % about which axis belongs to which parameter.
    generatorAxis = [0, -1, 0; -1, 0, 0; 0, 0, omega]';

    dRdXp = localApplyGenerator(rotation, generatorAxis(:, 1));
    dRdYp = localApplyGenerator(rotation, generatorAxis(:, 2));
    dRdDut1 = localApplyGenerator(rotation, generatorAxis(:, 3));

    if nargout >= 4
        info = struct('generatorAxis', generatorAxis, ...
            'rotationSupplied', rotationSupplied);
    end
end

function product = localApplyGenerator(rotation, generator)
%LOCALAPPLYGENERATOR R * skew(generator), page by page.
%   pagemtimes rather than a loop: the generator is one 3-by-3 and broadcasts
%   across every page, so an arc of 86400 epochs is one call.

    skew = [0, -generator(3), generator(2); ...
            generator(3), 0, -generator(1); ...
            -generator(2), generator(1), 0];
    product = pagemtimes(rotation, skew);
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Eop struct = struct([])
    data.Interpolant = []
end
end
