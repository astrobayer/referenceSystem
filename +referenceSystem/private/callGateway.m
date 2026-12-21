function varargout = callGateway(gatewayCall, functionName, need)
%CALLGATEWAY Call the MEX gateway and name the caller if the gateway is not built.
%
%   [out1, out2, ...] = callGateway(gatewayCall, functionName, need) evaluates
%   gatewayCall, a function handle that calls mexGateway, and returns its
%   outputs. If the gateway has not been built, it raises
%   referenceSystem:<functionName>:gatewayMissing with a message that says
%   what needs the gateway and how to build it. Any other error is rethrown
%   unchanged.
%
%   PACKAGE-PRIVATE, AND THE ONE COPY OF THE MISSING-GATEWAY TRANSLATION.
%   leapSecondTable, convertTimeScale, fundamentalArguments,
%   subdailyEopCorrection and zonalTideEopCorrection used to carry the same
%   try/catch block each. The literal mexGateway call stays in the calling
%   file, inside gatewayCall, so a static search for a gateway command still
%   finds the file that issues it.
%
% INPUT ARGUMENTS
%   Name           Size   Type              Units  Description
%   ----           ----   ----              -----  -----------
%   gatewayCall    1x1    function_handle   -      Zero-argument handle whose
%                                                  body is one mexGateway call,
%                                                  e.g. @() mexGateway('dat',
%                                                  day, zeros(size(day))).
%   functionName   1x1    char | string     -      Public function the
%                                                  identifier names, the one
%                                                  the caller called.
%   need           1x1    char | string     -      What needs the gateway, as
%                                                  the start of a sentence,
%                                                  e.g. 'TDB needs SOFA iauDtdb'.
%
% OUTPUT ARGUMENTS
%   Name        Size   Type   Units  Description
%   ----        ----   ----   -----  -----------
%   varargout   -      -      -      The outputs of gatewayCall, as many as
%                                    the caller requests.
%
% METHOD
%   gatewayCall is evaluated with the caller's number of outputs. Only the
%   identifier MATLAB:UndefinedFunction, which is what a call to a MEX file
%   that does not exist raises, is translated; every other error, including
%   the gateway's own referenceSystem:mex:* errors, passes through as it was
%   raised. The message reads "<need> through the MEX gateway, which is not
%   built. Run referenceSystem.buildMex once."
%
% ACCURACY
%   Not applicable; the outputs of gatewayCall are returned untouched.
%
% ERRORS
%   referenceSystem:<functionName>:gatewayMissing, built from the caller's
%   name so that the identifier names the public function.
%
% REFERENCES
%   None; see buildMex for how the gateway is built.
%
% EXAMPLE
%   % Callable only from inside +referenceSystem, as in convertTimeScale:
%   %   value = callGateway(@() mexGateway('dtdb', epoch.day, epoch.sec), ...
%   %       'convertTimeScale', 'TDB needs SOFA iauDtdb');
%
% KEYWORDS
%   MEX gateway, gatewayMissing, buildMex, error identifier, private
%
% See also BUILDMEX, MEXINFO.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 16:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    try
        [varargout{1:nargout}] = gatewayCall();
    catch cause
        if strcmp(cause.identifier, 'MATLAB:UndefinedFunction')
            error(sprintf('referenceSystem:%s:gatewayMissing', functionName), ...
                ['%s through the MEX gateway, which is not built. Run ', ...
                'referenceSystem.buildMex once.'], need);
        end
        rethrow(cause);
    end
end
