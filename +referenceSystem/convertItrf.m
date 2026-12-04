function [cartesian, velocity] = convertItrf(cartesian, fromFrame, toFrame, ...
        decimalYear, options)
%CONVERTITRF Convert positions and velocities between ITRF realizations.
%
%   cartesian = convertItrf(cartesian, fromFrame, toFrame, decimalYear) converts
%   the Nx3 earth-fixed positions from one realization of the ITRS to another,
%   evaluated at the given decimal year.
%
%   [cartesian, velocity] = convertItrf(..., 'Velocity', v) also converts the
%   Nx3 velocities in metres per year.
%
% INPUT ARGUMENTS
%   Name          Size          Type     Units   Description
%   ----          ----          ----     -----   -----------
%   cartesian     Nx3           double   m       Positions, one point per ROW.
%   fromFrame     1x1           string   -       Source realization or IGS
%                                                alias; case and surrounding
%                                                blanks are ignored.
%   toFrame       1x1           string   -       Target realization or IGS
%                                                alias, likewise.
%   decimalYear   1x1 or Nx1    double   year    DECIMAL YEAR at which the
%                                                time-dependent parameters are
%                                                evaluated, for example 2020.5.
%                                                Not an epoch struct. The time
%                                                scale does not matter: the
%                                                69 s between UTC and TT move a
%                                                point by under 0.1 um.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name       Size   Type     Default      Description
%   ----       ----   ----     -------      -----------
%   Velocity   Nx3    double   zeros(0,3)   Station velocities in m/year,
%                                           converted with the exact time
%                                           derivative of the position model.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type     Units     Description
%   ----        ----   ----     -----     -----------
%   cartesian   Nx3    double   m         Positions in toFrame.
%   velocity    Nx3    double   m/year    Velocities in toFrame, or zeros(0,3)
%                                         when none was supplied.
%
% METHOD
%   Every realization here is a realization of the ITRS, the terrestrial frame
%   commonly called ECEF; the inertial frame commonly called ECI, the GCRS, is
%   not involved.
%
%   The published parameters go from ITRF2020 to each past realization, so
%   ITRF2020 IS THE PIVOT: a conversion between two past frames runs
%   fromFrame -> ITRF2020 -> toFrame, and either leg is skipped when one of the
%   frames is ITRF2020 itself. Chaining through the pivot rather than composing
%   parameter sets keeps every leg exactly the published transformation.
%
%       forward   XS = X + T + M*X
%       inverse   X  = (I + M)\(XS - T)
%
%   THE INVERSE IS SOLVED, NOT APPROXIMATED. The common first-order form
%   X = XS - T - M*XS is accurate to about 1e-9 relative for parameters this
%   small, but the exact solve costs one 3x3 factorisation for the whole array
%   and removes an approximation that would otherwise have to be documented and
%   re-argued every time the parameters grow. Measured on the ITRF93 entry, the
%   one with the largest rotations (milliarcsecond level, up to 4.33 mas), the
%   exact round trip closes to 1.0e-09 m.
%
%   VECTORISATION. A loop over points with a 3x3 solve inside it is unusable for
%   the million-point arrays this sees. The parameters depend only on the
%   decimal year, so for a scalar year M is formed once and applied as a single
%   matrix product over the whole array; for per-point years the points are
%   GROUPED BY UNIQUE YEAR and each group gets one matrix. A station list at
%   one year, which is the common case, costs two matrix products regardless
%   of N.
%
%   VELOCITY IS EXACT, including both cross terms:
%
%       VS = V + Tdot + Mdot*X + M*V
%
%   Mdot*X is the rotation and scale rates acting on the position, M*V the
%   parameters acting on the velocity. On a 6.4e6 m position Mdot*X reaches
%   about 6 mm/year for ITRF93 (rotation rates up to 0.19 mas/year) and under
%   1 mm/year elsewhere (scale rates up to 0.12 ppb/year); M*V stays below
%   1e-8 m/year. They cost nothing, and a truncated derivative would be an
%   approximation with no benefit. In the
%   inverse direction the position in ITRF2020 is needed first and is used,
%   never the input position.
%
%   IGS ALIASES ARE IDENTITIES, WITH A CAVEAT. IGS20, IGb14 and the rest are
%   constructed to have zero net Helmert transformation against the
%   corresponding ITRF, so they are resolved to it and no arithmetic is done.
%   They are not independent frames with their own published parameters. If a
%   separately published IGS-minus-ITRF difference must be accounted for, apply
%   it explicitly before or after this call; this function cannot know about it.
%   The alias table is a validated registry that errors on an unknown name
%   rather than passing anything unrecognised through as if it were a
%   canonical ITRF name. Names are matched ignoring case and surrounding
%   blanks; itrfParameters, which reads the table itself, matches exactly.
%
% ACCURACY
%   The arithmetic is exact to machine precision: agreement with an independent
%   PROJ 9.5.1 pipeline over ITRF2014, ITRF2008, ITRF2000 and ITRF93 at epochs
%   from 2000 to 2020 measures 1.0e-09 m, which is the accumulation of a few
%   roundings on coordinates of order 5e6 m.
%
%   The physical accuracy is set by the published parameters and by the frames
%   themselves, a few millimetres at best; see itrfParameters. Extrapolating far
%   from the 2015.0 parameter epoch is linear by construction and carries no
%   warning, because the published model IS linear - but the frames' agreement
%   is not, and a conversion evaluated decades away should be read as a
%   definition rather than a measurement.
%
% ERRORS
%   referenceSystem:convertItrf:wrongPointSize
%   referenceSystem:convertItrf:unknownFrame
%   referenceSystem:convertItrf:epochCountMismatch
%   referenceSystem:convertItrf:velocitySizeMismatch
%
% REFERENCES
%   IGN, Transformation parameters from ITRF2020 to past ITRFs,
%   https://itrf.ign.fr/docs/solutions/itrf2020/Transfo-ITRF2020_TRFs.txt
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 4.
%
% EXAMPLE
%   x2014 = [4027894.006 307045.600 4919474.910];
%   v = [-0.0152 0.0191 0.0115];
%   x2020 = referenceSystem.convertItrf(x2014, "ITRF2014", "ITRF2020", 2020.0);
%   x = x2014;
%   [x, v] = referenceSystem.convertItrf(x, "IGS14", "ITRF2020", 2020.0, ...
%       'Velocity', v);
%
% KEYWORDS
%   ITRF, ITRS, ECEF, ECI, realization, Helmert, datum, IGS, pivot, station
%   coordinates, plate motion
%
% See also ITRFPARAMETERS, APPLYHELMERT7, CARTESIANTOGEODETIC.
%
% -------------------------------------------------------------------------
% referenceSystem v7.2
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 06:00 (CEST, UTC+02:00) - session S4, prompt P10
% -------------------------------------------------------------------------

    arguments
        cartesian double {mustBeReal, mustBeFinite}
        fromFrame (1,1) string
        toFrame (1,1) string
        decimalYear double {mustBeReal, mustBeFinite}
        options.Velocity double {mustBeReal} = zeros(0, 3)
    end

    if ~ismatrix(cartesian) || (size(cartesian, 2) ~= 3 && ~isempty(cartesian))
        error('referenceSystem:convertItrf:wrongPointSize', ...
            'cartesian must be Nx3, one point per row; it is %s.', ...
            mat2str(size(cartesian)));
    end
    if isempty(cartesian)
        % [] means no points, as 0x3 does; left 0x0 it failed further down
        % with a MATLAB-internal error (R-018, fixed in 7.2.0).
        cartesian = zeros(0, 3);
    end
    nPoint = size(cartesian, 1);

    velocity = options.Velocity;
    hasVelocity = ~isempty(velocity);
    if hasVelocity && ~isequal(size(velocity), size(cartesian))
        error('referenceSystem:convertItrf:velocitySizeMismatch', ...
            'Velocity must be the same size as cartesian, %s; it is %s.', ...
            mat2str(size(cartesian)), mat2str(size(velocity)));
    end

    decimalYear = decimalYear(:);
    if ~isscalar(decimalYear) && numel(decimalYear) ~= nPoint
        error('referenceSystem:convertItrf:epochCountMismatch', ...
            ['%d decimal years for %d points: supply one decimal year or one ', ...
            'per point.'], numel(decimalYear), nPoint);
    end

    canonicalFrom = canonicalFrame(fromFrame);
    canonicalTo = canonicalFrame(toFrame);
    if strcmp(canonicalFrom, canonicalTo)
        if ~hasVelocity
            velocity = zeros(0, 3);
        end
        return
    end

    if isscalar(decimalYear)
        [cartesian, velocity] = convertGroup(cartesian, velocity, ...
            hasVelocity, canonicalFrom, canonicalTo, decimalYear);
        return
    end

    % Per-point years: the parameters depend only on the year, so each
    % distinct year costs one matrix rather than each point costing one.
    [uniqueYear, ~, groupOfPoint] = unique(decimalYear);
    for k = 1:numel(uniqueYear)
        inGroup = groupOfPoint == k;
        if hasVelocity
            [cartesian(inGroup, :), velocity(inGroup, :)] = convertGroup( ...
                cartesian(inGroup, :), velocity(inGroup, :), true, ...
                canonicalFrom, canonicalTo, uniqueYear(k));
        else
            cartesian(inGroup, :) = convertGroup(cartesian(inGroup, :), ...
                zeros(0, 3), false, canonicalFrom, canonicalTo, uniqueYear(k));
        end
    end
end

% -------------------------------------------------------------------------

function [cartesian, velocity] = convertGroup(cartesian, velocity, ...
        hasVelocity, canonicalFrom, canonicalTo, decimalYear)
%CONVERTGROUP One realization change for points sharing a single decimal year.

    if ~strcmp(canonicalFrom, "ITRF2020")
        [cartesian, velocity] = applyLeg(cartesian, velocity, hasVelocity, ...
            canonicalFrom, decimalYear, true);
    end
    if ~strcmp(canonicalTo, "ITRF2020")
        [cartesian, velocity] = applyLeg(cartesian, velocity, hasVelocity, ...
            canonicalTo, decimalYear, false);
    end
end

function [cartesian, velocity] = applyLeg(cartesian, velocity, hasVelocity, ...
        frameName, decimalYear, inverse)
%APPLYLEG One published transformation, forward from ITRF2020 or back to it.

    frameParameters = referenceSystem.itrfParameters(frameName);
    elapsed = decimalYear - frameParameters.epoch;

    translation = frameParameters.translation + ...
        frameParameters.translationRate*elapsed;
    scale = frameParameters.scale + frameParameters.scaleRate*elapsed;
    rotation = frameParameters.rotation + frameParameters.rotationRate*elapsed;
    M = deformation(scale, rotation);

    if hasVelocity
        Mrate = deformation(frameParameters.scaleRate, ...
            frameParameters.rotationRate);
    end

    if ~inverse
        if hasVelocity
            velocity = velocity + frameParameters.translationRate + ...
                cartesian*Mrate.' + velocity*M.';
        end
        cartesian = cartesian + translation + cartesian*M.';
    else
        cartesian = (cartesian - translation)/(eye(3) + M).';
        if hasVelocity
            velocity = (velocity - frameParameters.translationRate - ...
                cartesian*Mrate.')/(eye(3) + M).';
        end
    end
end

function M = deformation(scale, rotation)
%DEFORMATION The published 3x3 matrix M, position vector convention.

    M = [scale, -rotation(3), rotation(2); ...
        rotation(3), scale, -rotation(1); ...
        -rotation(2), rotation(1), scale];
end

function canonical = canonicalFrame(name)
%CANONICALFRAME Resolve an IGS alias, validate, and refuse anything else.
%   A validated registry, not a lookup that passes the unknown through: an
%   earlier version returned upper(name) for anything it did not recognise, so
%   a typo became a frame name and failed later, somewhere else.

    itrfName = ["ITRF2020", "ITRF2014", "ITRF2008", "ITRF2005", "ITRF2000", ...
        "ITRF97", "ITRF96", "ITRF94", "ITRF93", "ITRF92", "ITRF91", ...
        "ITRF90", "ITRF89", "ITRF88"];
    aliasName = ["IGS20", "IGS14", "IGB14", "IGS08", "IGB08", "IGS05", ...
        "IGS00", "IGB00"];
    aliasTarget = ["ITRF2020", "ITRF2014", "ITRF2014", "ITRF2008", ...
        "ITRF2008", "ITRF2005", "ITRF2000", "ITRF2000"];

    requested = upper(strtrim(name));
    isItrf = strcmp(requested, upper(itrfName));
    if any(isItrf)
        canonical = itrfName(isItrf);
        return
    end
    isAlias = strcmp(requested, aliasName);
    if any(isAlias)
        canonical = aliasTarget(isAlias);
        return
    end

    error('referenceSystem:convertItrf:unknownFrame', ...
        ['"%s" is not a supported frame. Realizations: %s. IGS aliases, ', ...
        'each identical to its underlying ITRF: %s.'], name, ...
        strjoin(itrfName, ", "), strjoin(aliasName, ", "));
end
