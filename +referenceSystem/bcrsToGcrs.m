function [rGcrs, vGcrs, info] = bcrsToGcrs(rGeocentricBcrs, vGeocentricBcrs, epoch, varargin)
%BCRSTOGCRS Express a barycentric-coordinate vector in the GCRS.
%
%   rGcrs = bcrsToGcrs(rGeocentricBcrs, [], epoch, CoordinateScale = "tdbCompatible")
%   [rGcrs, vGcrs] = bcrsToGcrs(rGeocentricBcrs, vGeocentricBcrs, epoch, ...
%       CoordinateScale = "tdbCompatible")
%   [rGcrs, vGcrs, info] = bcrsToGcrs(rGeocentricBcrs, vGeocentricBcrs, epoch, ...
%       Name, Value)
%
%   The spatial part of IAU 2000 Resolution B1.3, in the direction it is
%   written, and the inverse of gcrsToBcrs; on request the velocity, with the
%   resolution's time part.
%
%   THE INPUT IS A SEPARATION VECTOR FROM THE GEOCENTRE EXPRESSED IN BCRS
%   COORDINATES, NOT A BARYCENTRIC POSITION. Subtract the Earth's barycentric
%   position first; see METHOD in gcrsToBcrs.
%
% INPUT ARGUMENTS
%   Name              Size   Type      Units  Description
%   ----              ----   ----      -----  -----------
%   rGeocentricBcrs   3xN    double    m      Geocentric vector in BCRS
%                                             coordinates, one column per
%                                             epoch, or one column for all.
%   vGeocentricBcrs   3xN    double    m/s    Its rate per second of BCRS
%                                             coordinate time, or [] for
%                                             position only.
%   epoch             1x1    struct    -      Epoch struct, N entries, any
%                                             scale but UT1.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default    Description
%   ----         ----   ----            -------    -----------
%   CoordinateScale
%                1x1    string          required   "tdbCompatible" (GCRS in
%                                                  TT-compatible and BCRS in
%                                                  TDB-compatible units) or
%                                                  "tcbCompatible" (GCRS in
%                                                  TCG-compatible and BCRS
%                                                  in TCB-compatible units,
%                                                  no L_C scaling). See
%                                                  ERRORS.
%   Ephemeris    1x1    string|struct   "sofa"     Provider for U, V and A:
%                                                  "sofa", or the struct
%                                                  readEphemeris returns; see
%                                                  gcrsToBcrs. "iau", the
%                                                  name of the body-frame
%                                                  functions' table, is
%                                                  refused.
%
% OUTPUT ARGUMENTS
%   Name    Size   Type     Units  Description
%   ----    ----   ----     -----  -----------
%   rGcrs   3xN    double   m      The vector in GCRS coordinates.
%   vGcrs   3xN    double   m/s    Its rate per second of GCRS coordinate
%                                  time, or [] when vGeocentricBcrs was [].
%   info    1x1    struct   -      As gcrsToBcrs; .externalPotential is
%                                  Nx1.
%
% METHOD
%   The GCRS is the geocentric celestial frame commonly called ECI.
%
%   The map is applied in closed form, X = r + (1/c^2)[ ... ] as gcrsToBcrs
%   writes it, and the velocity is dX/dt divided by dT/dt, with dT/dt from the
%   resolution's time part; see gcrsToBcrs for both equations.
%
% ACCURACY
%   The Conventions' own stated uncertainty, below 1 mm, exactly as gcrsToBcrs.
%   The round trip through both functions closes to 9.3e-10 m at a
%   mid-latitude station, which is roundoff at the 6.4e6 m scale.
%
%   THE VELOCITY IS HELD TO THE RESOLUTION ITSELF: a straight BCRS trajectory
%   is mapped at t - h and t + h, and the difference of the two GCRS vectors
%   is divided by the GCRS time elapsed between the two events, formed from
%   the time part of Resolution B1.3 - 2h less the integral of
%   |V|^2/2 + U and the change in V.r, over c^2. Measured on a 7.6 km/s
%   trajectory at h = 50 s: 1.8e-10 m/s under "tcbCompatible" and 1.9e-10 m/s
%   under "tdbCompatible". Without the dT/dt factor the velocity missed the
%   same oracle by 1.3e-4 m/s and 2.0e-5 m/s.
%
% ERRORS
%   referenceSystem:bcrsToGcrs:coordinateScaleRequired
%   referenceSystem:bcrsToGcrs:unknownCoordinateScale
%   referenceSystem:bcrsToGcrs:sizeMismatch
%   referenceSystem:barycentricBodyState:wrongScale
%       Raised for a UT1 epoch.
%   referenceSystem:barycentricBodyState:gatewayMissing
%   referenceSystem:barycentricBodyState:miceUnavailable
%   referenceSystem:barycentricBodyState:staleEphemeris
%   referenceSystem:geocentricBodyState:gatewayMissing
%   referenceSystem:geocentricBodyState:miceUnavailable
%   referenceSystem:geocentricBodyState:staleEphemeris
%   referenceSystem:ephemerisBodies:unknownEphemeris
%   referenceSystem:ephemerisBodies:ephemerisRequired
%       From the Earth, Sun and Moon states that supply U, V and A; see
%       barycentricBodyState for when each is raised.
%
% WARNINGS
%   referenceSystem:barycentricBodyState:outsideModelRange
%   referenceSystem:geocentricBodyState:outsideModelRange
%   referenceSystem:geocentricBodyState:seriesNotConverged
%       From the same body states.
%
% REFERENCES
%   Soffel, M. et al., 2003, AJ 126, 2687, Appendix A (IAU 2000 Resolution
%       B1.3, space and time parts).
%   IERS Conventions (2010), IERS Technical Note 36, Eq. (11.18) and (11.19),
%       Section 11.2; Table 1.1.
%
% EXAMPLE
%   t = referenceSystem.datetimeToEpoch(datetime(2023, 3, 1), "TT");
%   station = [4517590; 837897; 4442892];
%   b = referenceSystem.gcrsToBcrs(station, [], t, ...
%       CoordinateScale = "tdbCompatible");
%   back = referenceSystem.bcrsToGcrs(b, [], t, ...
%       CoordinateScale = "tdbCompatible");
%   fprintf('round trip %.3e m\n', norm(back - station));
%
% KEYWORDS
%   BCRS, GCRS, ECI, barycentric, Lorentz, L_C, velocity, Resolution B1.3
%
% See also GCRSTOBCRS, BARYCENTRICBODYSTATE, GEOCENTRICBODYSTATE, IERSCONSTANTS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-28 15:45 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        rGeocentricBcrs (3,:) double {mustBeReal, mustBeFinite}
        vGeocentricBcrs (:,:) double {mustBeReal, mustBeFinite}
        epoch (1,1) struct
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "bcrsToGcrs", ["Ephemeris"], varargin);
    data = dataArguments(dataPairs{:});
    for dataName = string(fieldnames(data))'
        options.(dataName) = data.(dataName);
    end
    if ~isempty(vGeocentricBcrs) && size(vGeocentricBcrs, 1) ~= 3
        error('referenceSystem:bcrsToGcrs:sizeMismatch', ...
            'vGeocentricBcrs must have three rows or be empty; it has %d.', ...
            size(vGeocentricBcrs, 1));
    end

    ingredient = bcrsTransform(epoch, options, options.CoordinateScale, "bcrsToGcrs");

    % INFO CARRIES ONLY THE DOCUMENTED FIELDS. bcrsTransform's struct also
    % holds earthVelocity, earthAcceleration and cSquared, which are
    % internal ingredients and not part of the help's field list.
    info = struct( ...
        'scale', ingredient.scale, ...
        'scaleTerm', ingredient.scaleTerm, ...
        'externalPotential', ingredient.externalPotential(:), ...
        'potentialBodies', ingredient.potentialBodies, ...
        'reference', ingredient.reference, ...
        'statedUncertainty', ingredient.statedUncertainty);

    epochCount = size(ingredient.earthVelocity, 2);
    rGeocentricBcrs = broadcastVectors(rGeocentricBcrs, epochCount, ...
        "rGeocentricBcrs", "bcrsToGcrs");
    if ~isempty(vGeocentricBcrs)
        vGeocentricBcrs = broadcastVectors(vGeocentricBcrs, epochCount, ...
            "vGeocentricBcrs", "bcrsToGcrs");
    end

    [rGcrs, vGcrs] = applyBcrsToGcrs(ingredient, rGeocentricBcrs, vGeocentricBcrs);
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ephemeris = "sofa"
end
end
