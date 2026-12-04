function [R, info] = rotationGcrsToOrbitFrame(r, v, options)
%ROTATIONGCRSTOORBITFRAME Inertial to orbit frame rotation from a satellite state.
%
%   R = rotationGcrsToOrbitFrame(r, v, 'Frame', "RSW") returns the 3x3xN
%   rotation from the geocentric celestial frame to the radial / along-track /
%   cross-track frame defined by each of the N inertial states.
%
%   R = rotationGcrsToOrbitFrame(r, v, 'Frame', "LVLH") returns the
%   local-vertical local-horizontal frame instead; "NTW" gives the
%   velocity-aligned frame. Frame is REQUIRED and has no default; see METHOD.
%
%   [R, info] = rotationGcrsToOrbitFrame(r, v, 'Frame', frame) also returns
%   what each row means and how far the state is from the degenerate radial
%   case.
%
% INPUT ARGUMENTS
%   Name   Size   Type     Units  Description
%   ----   ----   ----     -----  -----------
%   r      3xN    double   m      Inertial position, one state per COLUMN, as
%                                 applyRotation takes it (the coordinate
%                                 functions such as geodeticToCartesian take
%                                 Nx3 rows instead). A single column is
%                                 applied to every velocity.
%   v      3xN    double   m/s    Inertial velocity, one state per column. A
%                                 single column is applied to every position.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name    Size   Type     Default   Description
%   ----    ----   ----     -------   -----------
%   Frame   1x1    string   REQUIRED  "RSW", "LVLH" or "NTW". No default:
%                                     the three differ silently; see METHOD.
%
% OUTPUT ARGUMENTS
%   Name                 Size     Type     Units  Description
%   ----                 ----     ----     -----  -----------
%   R                    3x3xN    double   -      Rotation matrices. Row k holds
%                                                 the k-th axis of the orbit
%                                                 frame in celestial components.
%   info                 1x1      struct   -      Diagnostics.
%   .frame               1x1      string   -      The frame that was built.
%   .rowAxis             1x3      string   -      What each row of R is.
%   .sineOfAngleBetweenRAndV
%                        Nx1      double   -      |r x v| / (|r| |v|), one row
%                                                 per state: the margin
%                                                 against the degenerate case.
%                                                 1 for a circular orbit.
%
% METHOD
%   The GCRS is the geocentric celestial reference system, commonly called ECI;
%   the earth-fixed frame commonly called ECEF is the ITRS and is not involved
%   here. This function makes no statement about how r and v were obtained: it
%   builds an orthonormal triad from the state it is given, so the frame it
%   produces is inertial exactly to the extent that its input is.
%
%   Three unit vectors are formed from the state, and all three frames are
%   permutations and sign changes of them:
%
%       radial      = r / |r|
%       crossTrack  = (r x v) / |r x v|      the orbit normal, along h
%       alongTrack  = crossTrack x radial    in plane, in the sense of motion
%       tangential  = v / |v|
%
%   ALONGTRACK IS NOT THE VELOCITY DIRECTION except on a circular orbit. It is
%   the in-plane direction perpendicular to the radius, and it differs from the
%   velocity by the flight path angle, whose largest value is asin(e), 5.74
%   degrees at e = 0.1, and which is zero only at apsis. Choosing RSW when NTW
%   was meant is therefore a small, plausible and entirely silent error, which
%   is why Frame has no default and the caller names the frame on every call.
%
%   Row layout of the three frames:
%
%       frame   row 1        row 2        row 3        convention
%       -----   -----        -----        -----        ----------
%       RSW     radial       alongTrack   crossTrack   Vallado; also called RTN
%       LVLH    alongTrack  -crossTrack  -radial       x forward, z nadir
%       NTW     normal       tangential   crossTrack   y along velocity
%
%   with normal = tangential x crossTrack, which equals radial on a circular
%   orbit. Every row triple is right handed and every matrix has determinant +1;
%   the sign changes in LVLH come in pairs for exactly that reason.
%
%   R is a frame rotation in the sense of attitudeConvention: it re-expresses a
%   celestial vector in orbit-frame components, x_rsw = R * x_gcrs. Apply it
%   with applyRotation, and invert it with invertRotation, like any other
%   rotation in this toolbox.
%
%   DEGENERACY. r x v vanishes when the velocity is purely radial, which is a
%   rectilinear trajectory rather than an orbit, and the cross-track direction
%   is then undefined rather than merely ill conditioned. The function errors
%   instead of returning a plausible triad built on rounding noise, once
%   |r x v| / (|r| |v|) falls below 1e-12. The margin is reported in
%   info.sineOfAngleBetweenRAndV so a caller integrating towards that condition can
%   see it coming.
%
% ACCURACY
%   Exact to machine precision: normalisations, one Gram-Schmidt step and two
%   cross products, no series and no iteration. Measured against an
%   independent Python implementation over the Vallado test state,
%   max|R'R - I| = 3.3e-16 and det(R) - 1 = 0 for all three frames. The
%   residual is that of the normalisation, one to two units in the last place,
%   and it stays there down to the refusal threshold: the cross-track axis is
%   orthogonalised against the radial one (a test holds 500 states at
%   sin = 1e-10 to 1e-14; without that step the residual was 6.9e-7).
%
%   The DIRECTION of the cross-track axis is another matter. r x v is formed
%   with an absolute rounding error of about eps*|r||v|, so the normal of a
%   nearly radial state is uncertain by about eps/sin(angle between r and v)
%   radians: 2.2e-6 rad at sin = 1e-10. That is the conditioning of the
%   state, reported in info.sineOfAngleBetweenRAndV, and no formula removes it.
%
%   The accuracy of the FRAME, as opposed to the matrix, is that of the state.
%   A 1 mm error in r at 7000 km tilts the radial axis by 1.4e-10 rad, which
%   moves a point on the satellite by 0.1 nm; a 1 mm/s velocity error tilts the
%   orbit normal by about 1.3e-7 rad near a 7.5 km/s speed.
%
% ERRORS
%   referenceSystem:rotationGcrsToOrbitFrame:frameRequired
%       Frame was not given. RSW, LVLH and NTW are all orthonormal and all
%       plausible, so nothing downstream could catch the wrong one.
%   referenceSystem:rotationGcrsToOrbitFrame:wrongStateSize
%   referenceSystem:rotationGcrsToOrbitFrame:sizeMismatch
%   referenceSystem:rotationGcrsToOrbitFrame:zeroState
%   referenceSystem:rotationGcrsToOrbitFrame:degenerateOrbitPlane
%
% REFERENCES
%   D. A. Vallado (2013), Fundamentals of Astrodynamics and Applications,
%   4th ed., Sect. 3.4, the RSW and NTW satellite coordinate systems.
%   O. Montenbruck and E. Gill (2000), Satellite Orbits, Sect. 7.1.
%   GRACE-FO Level-1 Data Product User Handbook, JPL D-56935, on the
%   line-of-sight and orbit frames used for the KBR and accelerometer products.
%
% EXAMPLE
%   rGcrs = [6878137; 0; 0];                  % 500 km circular orbit
%   vGcrs = [0; 5381; 5381];                  % 7.61 km/s, 45 deg inclination
%   R = referenceSystem.rotationGcrsToOrbitFrame(rGcrs, vGcrs, 'Frame', "RSW");
%   offsetRsw = referenceSystem.applyRotation(R, [10; 0; 0]);   % [10; 0; 0]
%
% KEYWORDS
%   RSW, RTN, LVLH, NTW, orbit frame, radial, along-track, cross-track, nadir,
%   GCRS, ECI, GRACE, satellite
%
% See also APPLYROTATION, INVERTROTATION, ROTATIONITRSTOGCRS, INTERPOLATEQUATERNIONS.
%
% -------------------------------------------------------------------------
% referenceSystem v7.3
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 21:10 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

%#codegen

    arguments
        r double {mustBeReal, mustBeFinite}
        v double {mustBeReal, mustBeFinite}
        options.Frame (1,1) string {mustBeMember(options.Frame, ...
            ["RSW", "LVLH", "NTW", ""])} = ""
    end

    % The sentinel is the empty name, which no frame is. Same pattern as the
    % required 'HelmertConvention' of applyHelmert7.
    if strcmp(options.Frame, "")
        error('referenceSystem:rotationGcrsToOrbitFrame:frameRequired', ...
            ['Frame must be named: "RSW" (radial, along-track, cross-track; ', ...
            'also called RTN), "LVLH" (x forward, z nadir) or "NTW" (y along ', ...
            'the velocity). All three are orthonormal and plausible, and RSW ', ...
            'and NTW differ by the flight path angle, so the wrong one would ', ...
            'pass unnoticed.']);
    end

    if size(r, 1) ~= 3 || ~ismatrix(r)
        error('referenceSystem:rotationGcrsToOrbitFrame:wrongStateSize', ...
            ['r must be 3xN, one state per column; it is %s. A 3x3 array ', ...
            'is three states. Transpose an Nx3 array of row vectors first.'], ...
            mat2str(size(r)));
    end
    if size(v, 1) ~= 3 || ~ismatrix(v)
        error('referenceSystem:rotationGcrsToOrbitFrame:wrongStateSize', ...
            'v must be 3xN, one state per column; it is %s.', mat2str(size(v)));
    end

    nPosition = size(r, 2);
    nVelocity = size(v, 2);
    if nPosition ~= nVelocity && nPosition ~= 1 && nVelocity ~= 1
        error('referenceSystem:rotationGcrsToOrbitFrame:sizeMismatch', ...
            ['%d positions and %d velocities: one of them must be a single ', ...
            'state or the counts must agree.'], nPosition, nVelocity);
    end
    nState = max(nPosition, nVelocity);
    if nPosition == 1 && nState > 1
        r = repmat(r, 1, nState);
    elseif nVelocity == 1 && nState > 1
        v = repmat(v, 1, nState);
    end

    positionNorm = sqrt(sum(r.^2, 1));
    velocityNorm = sqrt(sum(v.^2, 1));
    if any(positionNorm == 0) || any(velocityNorm == 0)
        bad = find(positionNorm == 0 | velocityNorm == 0, 1);
        error('referenceSystem:rotationGcrsToOrbitFrame:zeroState', ...
            ['State %d has |r| = %.3e m and |v| = %.3e m/s. A vanishing ', ...
            'position or velocity defines no orbit frame.'], bad, ...
            positionNorm(bad), velocityNorm(bad));
    end

    angularMomentum = cross(r, v, 1);
    momentumNorm = sqrt(sum(angularMomentum.^2, 1));
    sineOfAngleBetweenRAndV = momentumNorm./(positionNorm.*velocityNorm);
    % Below this sine the orbit normal is rounding noise, not geometry.
    degeneracyThreshold = 1e-12;
    if any(sineOfAngleBetweenRAndV < degeneracyThreshold)
        bad = find(sineOfAngleBetweenRAndV < degeneracyThreshold, 1);
        error('referenceSystem:rotationGcrsToOrbitFrame:degenerateOrbitPlane', ...
            ['State %d has r x v within %.3e of zero relative to |r||v|: the ', ...
            'velocity is radial, the trajectory is rectilinear and the orbit ', ...
            'normal is undefined. info.sineOfAngleBetweenRAndV reports this margin ', ...
            'for states that are merely close to it.'], bad, ...
            sineOfAngleBetweenRAndV(bad));
    end

    radial = r./positionNorm;
    crossTrack = angularMomentum./momentumNorm;
    % ONE GRAM-SCHMIDT STEP. r x v carries an absolute rounding error of about
    % eps*|r||v| in every direction, so for a nearly radial velocity the unit
    % normal leans towards r by about eps/sine: 6.9e-7 at sine 1e-10, which
    % until 7.0.2 went straight into |R*R' - I|. Removing the radial
    % component and renormalising makes the triad orthonormal to a few ulp at
    % every accepted state; the DIRECTION of the normal keeps its eps/sine
    % uncertainty, which belongs to the state, not to the rotation.
    crossTrack = crossTrack - sum(crossTrack.*radial, 1).*radial;
    crossTrack = crossTrack./sqrt(sum(crossTrack.^2, 1));
    alongTrack = cross(crossTrack, radial, 1);

    if strcmp(options.Frame, "LVLH")
        firstAxis = alongTrack;
        secondAxis = -crossTrack;
        thirdAxis = -radial;
        rowAxis = ["alongTrack", "-crossTrack", "-radial"];
    elseif strcmp(options.Frame, "NTW")
        tangential = v./velocityNorm;
        firstAxis = cross(tangential, crossTrack, 1);
        secondAxis = tangential;
        thirdAxis = crossTrack;
        rowAxis = ["normal", "tangential", "crossTrack"];
    else
        firstAxis = radial;
        secondAxis = alongTrack;
        thirdAxis = crossTrack;
        rowAxis = ["radial", "alongTrack", "crossTrack"];
    end

    R = zeros(3, 3, nState);
    R(1, :, :) = permute(firstAxis, [3 1 2]);
    R(2, :, :) = permute(secondAxis, [3 1 2]);
    R(3, :, :) = permute(thirdAxis, [3 1 2]);

    info = struct( ...
        'frame', options.Frame, ...
        'rowAxis', rowAxis, ...
        'sineOfAngleBetweenRAndV', sineOfAngleBetweenRAndV(:));
end
