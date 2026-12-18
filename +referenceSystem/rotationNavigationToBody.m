function [R, info] = rotationNavigationToBody(rollPitchYaw, varargin)
%ROTATIONNAVIGATIONTOBODY Navigation-frame to body-frame rotation from roll, pitch and yaw.
%
%   R = rotationNavigationToBody(rollPitchYaw, 'Convention', convention)
%   returns the 3x3xN rotation from the local navigation frame to the body
%   frame. The convention is REQUIRED and has no default, because the
%   ENU-versus-NED choice changes what pitch and yaw MEAN, not merely their
%   sign.
%
%   [R, info] = rotationNavigationToBody(...) also returns which frames the
%   rotation runs between, the local-level frame the angles were read
%   against, and the convention used.
%
% INPUT ARGUMENTS
%   Name           Size   Type     Units    Description
%   ----           ----   ----     -----    -----------
%   rollPitchYaw   3xN    double   rad|deg  Row 1 roll (about the body x axis),
%                                           row 2 pitch (y), row 3 yaw (z), one
%                                           attitude per COLUMN. The order is
%                                           the reverse of the ZYX sequence
%                                           order, as in
%                                           rotationFromRollPitchYaw.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type            Default   Description
%   ----         ----   ----            -------   -----------
%   Convention   1x1    string|struct   required  Preset name or convention
%                                                 struct; no default, see the
%                                                 calling form. .localFrame,
%                                                 .sequence, .rotationType and
%                                                 .sense are read.
%   AngleUnit    1x1    string          "rad"     "rad" or "deg".
%
% OUTPUT ARGUMENTS
%   Name          Size     Type     Units  Description
%   ----          ----     ----     -----  -----------
%   R             3x3xN    double   -      Rotation matrices, one page each.
%   info          1x1      struct   -      Diagnostics.
%   .fromFrame    1x1      string   -      "navigation".
%   .toFrame      1x1      string   -      "body".
%   .localFrame   1x1      string   -      "ENU" or "NED", from the convention.
%   .angleOrder   1x3      string   -      What each input row is.
%   .convention   1x1      struct   -      The convention used, as returned by
%                                          rotationFromRollPitchYaw.
%
% METHOD
%   THE DELIVERABLE IS THE NAMING, NOT THE ARITHMETIC. Roll, pitch and yaw are
%   the intrinsic ZYX Euler angles by definition, so this function delegates
%   wholly to rotationFromRollPitchYaw and adds only the statement of which two
%   frames the result runs between. That statement is what a navigation user
%   needs and what a bare Euler-angle function cannot give. The caller
%   supplies the realization of both frames (a body frame is defined by its
%   platform, a navigation frame by its origin); this function states only
%   between which frames R runs and which local-level axes the angles refer
%   to.
%
%   WHY THE CONVENTION IS REQUIRED HERE AND OPTIONAL ELSEWHERE. Under ENU the
%   third axis is Up and yaw increases from East towards North; under NED it is
%   Down and yaw is the familiar heading clockwise from North. The two differ
%   by more than a sign: the same three numbers describe two different
%   attitudes, both orthogonal, both plausible, and nothing at runtime
%   distinguishes them. That is why this is the one place the default
%   convention is withdrawn. Pass
%   attitudeConvention("aerospace") for NED, attitudeConvention("geodetic")
%   for ENU, and say which you mean.
%
%   The navigation frame is the local-level frame of rotationItrsToEnu or
%   rotationItrsToNed at the caller's origin, so its earth-fixed parent is the
%   terrestrial frame the caller's coordinates are in - the ITRS for
%   coordinates in an ITRF. The GCRS is not involved, and this function makes
%   no frame commitment of its own.
%
% ACCURACY
%   Exact to machine precision; the accuracy is that of rotationFromRollPitchYaw,
%   whose ACCURACY block gives the orthogonality residual. Verified against
%   an independent Python implementation at roll 10, pitch 20, yaw 30 degrees,
%   intrinsic ZYX in the frame sense, agreeing to 2.2e-16 elementwise with
%   determinant 1 to one unit in the last place.
%
%   This function performs no arithmetic of its own, so it adds no error.
%
% ERRORS
%   referenceSystem:rotationNavigationToBody:conventionRequired
%   referenceSystem:rotationNavigationToBody:localFrameRequired
%   referenceSystem:rotationNavigationToBody:wrongAngleSize
%   referenceSystem:rotationFromRollPitchYaw:conventionMismatch
%       Raised on this function's behalf when the convention names a sequence
%       other than ZYX intrinsic.
%   referenceSystem:attitudeConvention:<reason>
%       Any of attitudeConvention's identifiers, for an invalid 'Convention'.
%
% REFERENCES
%   D. H. Titterton and J. L. Weston (2004), Strapdown Inertial Navigation
%   Technology, 2nd ed., Sect. 3.5 and 3.6.
%   P. D. Groves (2013), Principles of GNSS, Inertial and Multisensor
%   Integrated Navigation Systems, 2nd ed., Sect. 2.2.
%
% EXAMPLE
%   R = referenceSystem.rotationNavigationToBody([10; 20; 30], ...
%       'Convention', "aerospace", 'AngleUnit', "deg");
%
% KEYWORDS
%   strapdown, attitude, roll, pitch, yaw, heading, body frame, navigation
%   frame, NED, ENU, inertial navigation
%
% See also ROTATIONFROMROLLPITCHYAW, ROTATIONITRSTONED, ROTATIONITRSTOENU,
%   ROTATIONRATEFROMANGULARVELOCITY.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 22:30 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        rollPitchYaw double {mustBeReal, mustBeFinite}
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs] = referenceSystem.internal.optionsEntry( ...
        "rotationNavigationToBody", ["Convention"], varargin);
    data = dataArguments(dataPairs{:});
    if (isstring(data.Convention) || ischar(data.Convention)) && ...
            all(strlength(string(data.Convention)) == 0)
        error('referenceSystem:rotationNavigationToBody:conventionRequired', ...
            ['Convention must be supplied. The ENU and NED local frames give ', ...
            'the same three angles two different meanings - under ENU the ', ...
            'third axis is Up, under NED it is Down - and both produce a ', ...
            'valid rotation, so there is nothing at runtime to catch the ', ...
            'wrong choice. Use attitudeConvention("geodetic") for ENU or ', ...
            'attitudeConvention("aerospace") for NED.']);
    end

    convention = referenceSystem.attitudeConvention(data.Convention);

    if strcmp(convention.localFrame, "none")
        error('referenceSystem:rotationNavigationToBody:localFrameRequired', ...
            ['The convention names no local frame. A navigation frame is ', ...
            'either ENU or NED here; "none" says nothing about which axis ', ...
            'pitch and yaw turn about.']);
    end

    if size(rollPitchYaw, 1) ~= 3 || ~ismatrix(rollPitchYaw)
        error('referenceSystem:rotationNavigationToBody:wrongAngleSize', ...
            ['rollPitchYaw must be 3xN, one attitude per column; it is %s. ', ...
            'Row 1 is roll, row 2 pitch, row 3 yaw.'], ...
            mat2str(size(rollPitchYaw)));
    end

    [R, convention] = referenceSystem.rotationFromRollPitchYaw(rollPitchYaw, ...
        'AngleUnit', options.AngleUnit, 'Convention', convention);

    if nargout < 2
        return
    end
    info = struct( ...
        'fromFrame', "navigation", ...
        'toFrame', "body", ...
        'localFrame', convention.localFrame, ...
        'angleOrder', ["roll", "pitch", "yaw"], ...
        'convention', convention);
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Convention = ""
end
end
