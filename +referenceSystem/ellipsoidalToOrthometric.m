function orthometricHeight = ellipsoidalToOrthometric(ellipsoidalHeight, ...
        undulation)
%ELLIPSOIDALTOORTHOMETRIC Ellipsoidal height to orthometric height.
%
%   orthometricHeight = ellipsoidalToOrthometric(ellipsoidalHeight,
%   undulation) computes H = h - N elementwise.
%
% INPUT ARGUMENTS
%   Name                Size   Type     Units  Description
%   ----                ----   ----     -----  -----------
%   ellipsoidalHeight   any    double   m      h, height above the ellipsoid.
%   undulation          any    double   m      N, height of the geoid above the
%                                              ellipsoid, positive where the
%                                              geoid is above it. Same size as h,
%                                              or scalar.
%
% OUTPUT ARGUMENTS
%   Name                Size   Type     Units  Description
%   ----                ----   ----     -----  -----------
%   orthometricHeight   any    double   m      H, height above the geoid.
%
% METHOD
%   H = h - N. One line, and the value of the function is not the arithmetic but
%   the three things around it: the name states the direction, so no flag can be
%   set the wrong way; the sign of N is documented, positive where the geoid is
%   above the ellipsoid, which is the IAG convention and the one every published
%   geoid model uses; and the sizes are checked, so a column of heights and a
%   row of undulations cannot expand implicitly into a matrix of every
%   combination.
%
%   That last one is a real hazard rather than a hypothetical: MATLAB's implicit
%   expansion turns a 1000x1 and a 1x1000 into a 1000x1000 array without a word,
%   and the result is plausible until it is plotted.
%
%   THE ARGUMENT IS NAMED undulation AND NOT geoidUndulation, which reads worse
%   and is nevertheless right: geoidUndulation is a sibling function in this
%   namespace, and a local variable of that name is indistinguishable, to a
%   reader and to a static scan of the namespace alike, from an unqualified
%   call to it.
%
%   The relation is a definition and not an approximation, but H is only as good
%   as N. The two heights refer to different surfaces and to different physics -
%   h is geometric, H is a levelled height along the plumb line - so the
%   difference is the geoid model's error, not a rounding.
%
%   WITH A QUASIGEOID THE RESULT IS A NORMAL HEIGHT. If the second argument
%   comes from a quasigeoid model (GCG2016, for example) it is the height
%   anomaly zeta, not N, and h - zeta is the normal height H*, not the
%   orthometric height H. The arithmetic is the same; the name of the result is
%   not.
%
% ACCURACY
%   Exact: one subtraction, error at most half an ulp, below 1e-12 m for any
%   terrestrial height.
%
%   The accuracy of H is that of N. EGM2008 is quoted at about 0.1 m globally
%   and better than 0.05 m over well surveyed regions; a regional quasigeoid
%   such as GCG2016 reaches 0.01 m for the normal height. Interpolating a grid
%   adds the error stated in geoidUndulation. Nothing here can improve on that,
%   and the millimetre claims made elsewhere in this toolbox do not extend to
%   orthometric heights.
%
% ERRORS
%   referenceSystem:ellipsoidalToOrthometric:sizeMismatch
%
% REFERENCES
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 3.4.
%   N. K. Pavlis et al. (2012), The development and evaluation of EGM2008,
%   Journal of Geophysical Research 117, B04406.
%
% EXAMPLE
%   geoidGrid = struct('latitude', 48:0.25:51, 'longitude', 10:0.25:16, ...
%       'undulation', 47 + zeros(13, 25));      % stand-in for a loaded model
%   latLon = [49.14 12.88];                     % degrees
%   h = 665.0;                                  % metres above the ellipsoid
%   N = referenceSystem.geoidUndulation(latLon, geoidGrid, 'AngleUnit', "deg");
%   H = referenceSystem.ellipsoidalToOrthometric(h, N);
%
% KEYWORDS
%   orthometric height, ellipsoidal height, geoid undulation, levelling, EGM2008
%
% See also ORTHOMETRICTOELLIPSOIDAL, GEOIDUNDULATION, CARTESIANTOGEODETIC.
%
% -------------------------------------------------------------------------
% referenceSystem v7.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 07:25 (CEST, UTC+02:00) - session S4, prompt P13
% -------------------------------------------------------------------------

%#codegen

    arguments
        ellipsoidalHeight double {mustBeReal}
        undulation double {mustBeReal}
    end

    if ~isequal(size(ellipsoidalHeight), size(undulation)) && ...
            ~isscalar(ellipsoidalHeight) && ~isscalar(undulation)
        error('referenceSystem:ellipsoidalToOrthometric:sizeMismatch', ...
            ['ellipsoidalHeight is %s and undulation is %s. They must ', ...
            'match or one must be scalar; implicit expansion of a column ', ...
            'against a row would silently build every combination.'], ...
            mat2str(size(ellipsoidalHeight)), mat2str(size(undulation)));
    end

    orthometricHeight = ellipsoidalHeight - undulation;
end
