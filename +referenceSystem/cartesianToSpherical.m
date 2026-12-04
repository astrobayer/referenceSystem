function spherical = cartesianToSpherical(cartesian, options)
%CARTESIANTOSPHERICAL Cartesian to geocentric spherical coordinates.
%
%   spherical = cartesianToSpherical(cartesian) converts the Nx3 Cartesian
%   coordinates to the Nx3 spherical coordinates
%   [geocentricLatitude longitude radius].
%
%   spherical = cartesianToSpherical(cartesian, 'AngleUnit', "deg")
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   cartesian   Nx3    double   m      One point per ROW: X, Y, Z.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type     Default   Description
%   ----        ----   ----     -------   -----------
%   AngleUnit   1x1    string   "rad"     Unit of the output angles.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type     Units      Description
%   ----        ----   ----     -----      -----------
%   spherical   Nx3    double   rad|deg,m  Column 1 GEOCENTRIC latitude, the
%                                          angle from the equatorial plane, in
%                                          [-pi/2, pi/2]; column 2 longitude in
%                                          (-pi, pi]; column 3 geocentric radius.
%
% METHOD
%   Frame-agnostic: in the terrestrial frame commonly called ECEF (the ITRS)
%   the result is earth-fixed, in the inertial frame commonly called ECI (the
%   GCRS) it is celestial; the arithmetic is the same.
%
%       radius    = sqrt(X^2 + Y^2 + Z^2)
%       latitude  = asin(Z/radius)
%       longitude = atan2(Y, X)
%
%   THE LATITUDE IS GEOCENTRIC AND NOT GEODETIC, and the difference is large:
%   up to 11.5 arcminutes, that is 21 km along the meridian, at 45 degrees
%   latitude. The two are equal only on the equator and at the poles. Use
%   cartesianToGeodetic for the geodetic latitude, which is the one meant by
%   "latitude" without qualification in every geodetic product. The longitude is
%   identical in the two systems; the radius is not a height.
%
%   No ellipsoid enters and none is accepted: spherical coordinates are a
%   representation of the Cartesian triple, so this function works unchanged
%   in a body-fixed frame of any body and needs no planetary variant.
%
% ACCURACY
%   The latitude is formed with atan2 from z and the distance to the polar
%   axis, so it is exact to a few ulp everywhere, including next to the axis,
%   where asin(z/r) would lose the offset (a test holds 0.01 m to 10 km from
%   the axis at 6400 km). Round trip through sphericalToCartesian reproduces
%   the position to 2.4e-16 relative over radii from 1 m to 1e12 m.
%
%   At the geocentre, radius 0, the latitude is NaN and the longitude 0. This is
%   undefined but valid rather than an error, since the origin is a legitimate
%   point of the frame; the radius, which carries the information, is exactly
%   0.
%
% ERRORS
%   referenceSystem:cartesianToSpherical:wrongPointSize
%
% REFERENCES
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 4.1.
%
% EXAMPLE
%   xyz = [4075532.477 931770.219 4801623.421];
%   sph = referenceSystem.cartesianToSpherical(xyz, 'AngleUnit', "deg");
%
% KEYWORDS
%   spherical, geocentric latitude, radius, longitude, cartesian, ECEF, ECI,
%   ITRS
%
% See also SPHERICALTOCARTESIAN, CARTESIANTOGEODETIC, GEODETICTOCARTESIAN.
%
% -------------------------------------------------------------------------
% referenceSystem v7.3
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 05:26 (CEST, UTC+02:00) - session S4, prompt P12
% -------------------------------------------------------------------------

%#codegen

    arguments
        cartesian double {mustBeReal, mustBeFinite}
        options.AngleUnit (1,1) string {mustBeMember(options.AngleUnit, ...
            ["rad", "deg"])} = "rad"
    end

    if ~ismatrix(cartesian) || (size(cartesian, 2) ~= 3 && ~isempty(cartesian))
        error('referenceSystem:cartesianToSpherical:wrongPointSize', ...
            'cartesian must be Nx3, one point per row; it is %s.', ...
            mat2str(size(cartesian)));
    end
    if isempty(cartesian)
        % [] means no points, as 0x3 does; left 0x0 it failed further down
        % with a MATLAB-internal error (R-018, fixed in 7.2.0).
        cartesian = zeros(0, 3);
    end

    radius = sqrt(sum(cartesian.^2, 2));
    % atan2, NOT asin(z/r): near the polar axis z/r rounds to 1 and asin
    % magnifies that rounding by 1/sqrt(1 - (z/r)^2); 0.05 m from the axis the
    % whole offset was lost (fixed in 7.0.2). atan2 keeps the horizontal
    % distance as it is. It gives 0 at the origin, where the latitude does not
    % exist, so NaN is set there explicitly.
    latitude = atan2(cartesian(:, 3), hypot(cartesian(:, 1), cartesian(:, 2)));
    latitude(radius == 0) = NaN;
    longitude = atan2(cartesian(:, 2), cartesian(:, 1));

    if strcmp(options.AngleUnit, "deg")
        latitude = rad2deg(latitude);
        longitude = rad2deg(longitude);
    end
    spherical = [latitude, longitude, radius];
end
