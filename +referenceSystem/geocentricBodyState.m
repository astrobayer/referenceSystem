function [position, velocity, info] = geocentricBodyState(body, epoch, varargin)
%GEOCENTRICBODYSTATE Position and velocity of a solar-system body from the Earth.
%
%   position = geocentricBodyState(body, epoch)
%   [position, velocity] = geocentricBodyState(body, epoch)
%   [position, velocity, info] = geocentricBodyState(body, epoch, Name, Value)
%
%   The state is the BCRS coordinate difference between the body and the Earth's
%   centre of mass. READ THE ACCURACY BLOCK BEFORE CALLING IT A GCRS STATE: it
%   is not one, and the difference is stated there with its size.
%
% INPUT ARGUMENTS
%   Name     Size   Type            Units  Description
%   ----     ----   ----            -----  -----------
%   body     1x1    string | char   -      Body name, any case, e.g. "moon".
%   epoch    1x1    struct          -      Epoch struct, N entries, any scale
%                                          except UT1.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default   Description
%   ----         ----   ----            -------   -----------
%   Ephemeris    1x1    string|struct   "sofa"    Provider: "sofa" for the
%                                                 bundled models, or the
%                                                 struct readEphemeris returns
%                                                 for the furnished kernels.
%                                                 "iau" is the name the
%                                                 body-frame functions use
%                                                 for their bundled table
%                                                 and is refused here.
%
% OUTPUT ARGUMENTS
%   Name                Size   Type     Units  Description
%   ----                ----   ----     -----  -----------
%   position            3xN    double   m      Body minus Earth, one column per epoch.
%   velocity            3xN    double   m/s    Its time derivative.
%   info                1x1    struct   -      As barycentricBodyState, with
%                                              .origin "Earth centre of
%                                              mass", .frame "BCRS" (see the
%                                              caveat below) and
%                                              .positionError and
%                                              .velocityError NaN for
%                                              "kernels".
%
% METHOD
%   Both states are evaluated at the same TDB instant and differenced. For the
%   Moon under the "sofa" provider this returns iauMoon98 exactly, because the
%   Moon's barycentric vector was built as the Earth's plus iauMoon98 and the
%   subtraction removes what the addition put there - a round trip that a
%   precision test asserts to 1e-5 m, which is the roundoff of an addition and
%   subtraction at the 1e11 m scale and not a tolerance chosen to pass.
%
% ACCURACY
%   THIS IS A COORDINATE DIFFERENCE IN THE BCRS, NOT A GCRS STATE, AND THE TWO
%   ARE NOT THE SAME VECTOR. The transformation to GCRS spatial coordinates
%   carries a Lorentz term and a scale term of combined relative size about
%   1.5e-8 (the constant L_C), so the GCRS distance exceeds this one by
%
%     body      distance      omitted term
%     -------   ----------    ------------
%     Moon      3.8e8 m       about 6 m
%     Sun       1.5e11 m      about 2.2 km
%     Jupiter   7.8e11 m      about 12 km
%
%   For the "sofa" provider every one of those is far below the model error
%   tabulated by ephemerisBodies - 6 m against 10700 m for the Moon - so the
%   distinction cannot be observed. FOR THE FURNISHED KERNELS IT IS THE
%   DOMINANT ERROR, and 6 m on the Moon is well above the 1 m tier the toolbox
%   adopts as its design target.
%
%   NO 'Frame' OPTION IS OFFERED AND THAT IS A DECISION, NOT AN OMISSION. The
%   BCRS-to-GCRS transformation of IERS Conventions Ch. 10 is an expansion in
%   the distance from the Earth and is valid only in its vicinity; applying it
%   to Jupiter's geocentric vector would be using a formula outside its domain
%   and getting a smooth, plausible, wrong answer - this domain's signature
%   failure. A caller who needs rigorous GCRS coordinates for a near-Earth body
%   applies bcrsToGcrs to this result and reads that function's own stated
%   validity limit.
%
%   Everything ephemerisBodies says about the provider tiers applies unchanged;
%   info.positionError carries the number for the body asked for.
%
% ERRORS
%   referenceSystem:geocentricBodyState:unknownBody
%   referenceSystem:geocentricBodyState:wrongScale
%   referenceSystem:geocentricBodyState:gatewayMissing
%   referenceSystem:geocentricBodyState:miceUnavailable
%       An Ephemeris struct with MICE (cspice_spkezr) not on the path.
%   referenceSystem:geocentricBodyState:staleEphemeris
%       An Ephemeris struct: the SPICE pool does not hold exactly the kernels
%       the struct names - a later readEphemeris replaced them, or other code
%       loaded an SPK beside them. Call readEphemeris again.
%   referenceSystem:ephemerisBodies:unknownEphemeris
%       Ephemeris is neither "sofa" nor a struct.
%   referenceSystem:ephemerisBodies:ephemerisRequired
%       Ephemeris is an empty struct or not a readEphemeris result.
%
% WARNINGS
%   referenceSystem:geocentricBodyState:outsideModelRange
%       Once per call, whatever N is: at least one epoch lies outside the
%       interval over which the model's stated accuracy holds.
%   referenceSystem:geocentricBodyState:seriesNotConverged
%       Once per call: the bundled planetary series failed to converge at
%       one or more epochs. Treat those states as unusable, not degraded.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 10, Eq. (10.12).
%   IAU 2000 Resolution B1.3 and B1.5 (L_C and the BCRS/GCRS relation).
%   IAU SOFA release 20231011, iauEpv00, iauPlan94, iauMoon98.
%
% EXAMPLE
%   t = referenceSystem.datetimeToEpoch(datetime(2023, 3, 1), "TT");
%   rMoon = referenceSystem.geocentricBodyState("moon", t);
%   fprintf('geocentric lunar distance %.1f km\n', vecnorm(rMoon)/1000);
%
% KEYWORDS
%   geocentric, GCRS, BCRS, ephemeris, third body, Moon, Sun, TDB
%
% See also BARYCENTRICBODYSTATE, EPHEMERISBODIES, READEPHEMERIS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-28 10:50 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        body (1,1) string
        epoch (1,1) struct
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "geocentricBodyState", ["Ephemeris"], varargin);
    data = dataArguments(dataPairs{:});
    for dataName = string(fieldnames(data))'
        options.(dataName) = data.(dataName);
    end
    [position, velocity, info] = bodyState(body, epoch, options, ...
        "geocentre", "geocentricBodyState");
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ephemeris = "sofa"
end
end
