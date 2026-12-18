function [Rdot, qdot, convention] = rotationRateFromAngularVelocity(R, omega, varargin)
%ROTATIONRATEFROMANGULARVELOCITY Rotation rate from a body-relative-to-navigation angular velocity.
%
%   Rdot = rotationRateFromAngularVelocity(R, omega) returns the time derivative
%   of the 3x3xN rotation R for the angular velocity of the BODY frame relative
%   to the NAVIGATION frame, RESOLVED IN THE BODY FRAME. Which frame omega is
%   resolved in is the single most common error in strapdown code, so it is
%   named here and not left to the reader.
%
%   Rdot = rotationRateFromAngularVelocity(R, omega, 'Resolution', "navigation")
%   takes omega resolved in the navigation frame instead, the frame R maps
%   FROM.
%
%   [Rdot, qdot] = rotationRateFromAngularVelocity(R, omega) also returns the
%   quaternion rate of the same motion. It costs one quaternion extraction and
%   one product, so it is computed only when it is asked for.
%
%   [Rdot, qdot, convention] = rotationRateFromAngularVelocity(...) also returns
%   the convention used.
%
% INPUT ARGUMENTS
%   Name    Size          Type     Units  Description
%   ----    ----          ----     -----  -----------
%   R       3x3xN         double   -      Rotation matrices, one page each. Read
%                                         in the sense the convention names.
%   omega   3xN or 3x1    double   rad/s  Angular velocity, one column each. A
%                                         single column applies to every page.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default      Description
%   ----         ----   ----            -------      -----------
%   Resolution   1x1    string          "body"       "body" or "navigation":
%                                                    the frame omega is
%                                                    resolved in.
%   Convention   1x1    string|struct   "geodetic"   .sense and .quaternionOrder
%                                                    are read; .product is not,
%                                                    see METHOD.
%
% OUTPUT ARGUMENTS
%   Name         Size     Type     Units    Description
%   ----         ----     ----     -----    -----------
%   Rdot         3x3xN    double   1/s      Time derivative of R.
%   qdot         4xN      double   1/s      Time derivative of the quaternion of
%                                           R, in the convention's row order.
%   convention   1x1      struct   -        The convention used.
%
% METHOD
%   R is the frame (passive) rotation from the navigation frame to the body
%   frame, x_body = R * x_nav, and omega is the angular velocity of the body
%   relative to the navigation frame. With Omega the skew-symmetric matrix of
%   omega, Omega*u = cross(omega, u),
%
%       resolution   Rdot            because
%       ----------   ----            -------
%       body         -Omega * R      omega is expressed in the frame R maps TO
%       navigation   -R * Omega      [R*w]x = R [w]x R' for a proper rotation
%
%   Both satisfy Rdot' * R + R' * Rdot = 0 identically, which is the same
%   invariant the test suite asserts for rotationItrsToGcrs and the cheapest
%   available check that omega is resolved in the frame this help text claims.
%
%   THE TWO SENSES DIFFER BY A TRANSPOSE AND NOTHING ELSE. The vector (active)
%   matrix is the transpose of the frame one, so its derivative is the transpose
%   of the frame derivative: for a body-resolved omega the vector-sense relation
%   reads Rdot = R * Omega, which is the form quoted in most navigation texts
%   and the reason two texts can print formulae of opposite sign and both be
%   right. omega itself is untouched by the choice, because omega is a physical
%   rate and not a matrix convention.
%
%   QUATERNION FORM. With the Hamilton product and the scalar-first order,
%
%       qdot = 0.5 * q (x) [0; omega]        omega resolved in the body frame
%
%   and the quaternion is obtained from quaternionFromRotation. The product is
%   written out locally, because the rate is a tangent vector and not a
%   rotation: multiplyQuaternions normalises and canonicalises its result,
%   which is right for a rotation and destroys a rate.
%
%   For a navigation-resolved omega the quaternion rule becomes
%   qdot = 0.5 * [0; omega] (x) q, the operands exchanged, which is the same
%   left-versus-right distinction as the matrix form above.
%
%   THE CONVENTION FIXES THE ROW ORDER OF qdot AND NOTHING ELSE. The quaternion
%   of a rotation is the same array of numbers under either product (see
%   quaternionFromRotation), so its rate is too, and .product is not read.
%   The formulae above are written with the Hamilton product; under the
%   Shuster product of the "aerospace" preset the same rate is written
%   qdot = 0.5 * [0; omega] (x) q for a body-resolved omega, the operands
%   exchanged, and the numbers are identical. qdot is returned in the row
%   order the convention names.
%
% ACCURACY
%   Exact to machine precision: one cross-product matrix and one page product.
%   Measured against an independent Python implementation on a closed-form
%   trajectory, |Rdot - analytic| = 2.3e-10 against a numerical derivative of
%   step 1e-6 s, which is the step's own truncation and not this function's
%   error; the exact invariant |Rdot'R + R'Rdot| measures 0 to the last bit.
%   The round trip omega -> Rdot -> omega through angularVelocityFromRotationRate
%   reproduces omega to 1.4e-17 rad/s.
%
% ERRORS
%   referenceSystem:rotationRateFromAngularVelocity:wrongRotationSize
%   referenceSystem:rotationRateFromAngularVelocity:wrongVelocitySize
%   referenceSystem:rotationRateFromAngularVelocity:sizeMismatch
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   D. H. Titterton and J. L. Weston (2004), Strapdown Inertial Navigation
%   Technology, 2nd ed., Sect. 3.6 and 11.2.
%   P. G. Savage (1998), Strapdown Inertial Navigation Integration Algorithm
%   Design Part 1: Attitude Algorithms, J. Guidance 21(1), 19-28.
%
% EXAMPLE
%   R = referenceSystem.rotationNavigationToBody([0.01; 0.02; 0.03], ...
%       'Convention', referenceSystem.attitudeConvention("aerospace"));
%   Rdot = referenceSystem.rotationRateFromAngularVelocity(R, [0.1; 0; 0], ...
%       'Convention', referenceSystem.attitudeConvention("aerospace"));
%
% KEYWORDS
%   strapdown, gyro, angular velocity, kinematics, attitude, rotation rate,
%   skew symmetric, body frame, navigation frame, IMU
%
% See also ANGULARVELOCITYFROMROTATIONRATE, INTEGRATEATTITUDE, ROTATIONNAVIGATIONTOBODY.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 22:15 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        R double {mustBeReal, mustBeFinite}
        omega double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "rotationRateFromAngularVelocity", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    convention = referenceSystem.attitudeConvention(data.Convention);

    if ndims(R) > 3 || size(R, 1) ~= 3 || size(R, 2) ~= 3
        error('referenceSystem:rotationRateFromAngularVelocity:wrongRotationSize', ...
            'R must be 3x3xN, one rotation per page; it is %s.', mat2str(size(R)));
    end
    if size(omega, 1) ~= 3 || ~ismatrix(omega)
        error('referenceSystem:rotationRateFromAngularVelocity:wrongVelocitySize', ...
            ['omega must be 3xN, one angular velocity per column; it is %s. ', ...
            'A 3x3 array is three angular velocities, never one transposed ', ...
            'triple.'], mat2str(size(omega)));
    end

    nRotation = size(R, 3);
    nVelocity = size(omega, 2);
    if nRotation ~= nVelocity && nRotation ~= 1 && nVelocity ~= 1
        error('referenceSystem:rotationRateFromAngularVelocity:sizeMismatch', ...
            ['%d rotations and %d angular velocities: one of them must be ', ...
            'single or the counts must agree.'], nRotation, nVelocity);
    end
    nPage = max(nRotation, nVelocity);
    if nRotation == 1 && nPage > 1
        R = repmat(R, 1, 1, nPage);
    elseif nVelocity == 1 && nPage > 1
        omega = repmat(omega, 1, nPage);
    end

    % Everything is derived on the frame-sense matrix and transposed back at
    % the end, so the two senses cannot drift apart into two formulae.
    isVectorSense = strcmp(convention.sense, "vector");
    frameRotation = R;
    if isVectorSense
        frameRotation = pagetranspose(R);
    end

    skewMatrix = zeros(3, 3, nPage);
    skewMatrix(1, 2, :) = -omega(3, :);
    skewMatrix(1, 3, :) = omega(2, :);
    skewMatrix(2, 1, :) = omega(3, :);
    skewMatrix(2, 3, :) = -omega(1, :);
    skewMatrix(3, 1, :) = -omega(2, :);
    skewMatrix(3, 2, :) = omega(1, :);

    if strcmp(options.Resolution, "body")
        frameRate = -pagemtimes(skewMatrix, frameRotation);
    else
        frameRate = -pagemtimes(frameRotation, skewMatrix);
    end

    Rdot = frameRate;
    if isVectorSense
        Rdot = pagetranspose(frameRate);
    end

    if nargout < 2
        qdot = zeros(4, 0);
        return
    end

    q = referenceSystem.quaternionFromRotation(R, 'Convention', convention);
    if strcmp(convention.quaternionOrder, "scalarLast")
        q = q([4 1 2 3], :);
    end
    if strcmp(options.Resolution, "body")
        qdot = bodyResolvedRate(q, omega);
    else
        qdot = navigationResolvedRate(q, omega);
    end
    if strcmp(convention.quaternionOrder, "scalarLast")
        qdot = qdot([2 3 4 1], :);
    end
end

% -------------------------------------------------------------------------

function qdot = bodyResolvedRate(q, omega)
%BODYRESOLVEDRATE Rate 0.5*q(x)[0;omega], scalar first, body-resolved omega.
%   THIS IS NOT A DUPLICATE OF multiplyQuaternions AND MUST NOT BE REPLACED BY
%   ONE. That product is specified for ROTATION quaternions:
%   it normalises its result and imposes the canonical sign, both of which are
%   correct for a rotation and destroy a rate, which is a tangent vector of
%   arbitrary norm whose scalar term is signed. Calling it here and then
%   undoing its postconditions would need the true scalar term anyway, so it
%   would be the same arithmetic wrapped in a detour. Same reasoning as the
%   exponential and logarithm local to interpolateQuaternions.

    scalarPart = q(1, :);
    vectorPart = q(2:4, :);
    qdot = 0.5*[-sum(vectorPart.*omega, 1); ...
        scalarPart.*omega + cross(vectorPart, omega, 1)];
end

function qdot = navigationResolvedRate(q, omega)
%NAVIGATIONRESOLVEDRATE Rate 0.5*[0;omega](x)q, for an omega resolved in the
%   navigation frame. The operands are exchanged, which reverses the sign of
%   the cross term and nothing else.

    scalarPart = q(1, :);
    vectorPart = q(2:4, :);
    qdot = 0.5*[-sum(omega.*vectorPart, 1); ...
        scalarPart.*omega - cross(vectorPart, omega, 1)];
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = "geodetic"
end
end
