function threadCount = mexThreads(requested)
%MEXTHREADS Read or set the OpenMP thread count of the MEX gateway.
%
%   threadCount = mexThreads() returns the number of OpenMP threads the
%   compiled gateway's per-epoch loops use.
%
%   previous = mexThreads(n) sets that number to n and returns the number in
%   force before the call. n = 0 returns to the OpenMP default.
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units  Description
%   ----        ----   ----     -----  -----------
%   requested   1x1    double   -      Thread count, an integer from 0 to
%                                      4096; 0 restores the OpenMP default,
%                                      which is the number of cores unless
%                                      OMP_NUM_THREADS says otherwise.
%
% OUTPUT ARGUMENTS
%   Name          Size   Type     Units  Description
%   ----          ----   ----     -----  -----------
%   threadCount   1x1    double   -      With no input, the count in force.
%                                        With an input, the count in force
%                                        BEFORE the call, so that
%                                        old = mexThreads(1); ...;
%                                        mexThreads(old) restores it.
%
% METHOD
%   The count bounds the num_threads clause of every OpenMP loop in rsCore.c
%   and is held in the gateway for the life of the MATLAB process, or until
%   the gateway is unloaded (clear mex), which returns it to the default. It
%   is the setting MATLAB itself cannot reach: maxNumCompThreads governs
%   MATLAB's own libraries, not the OpenMP runtime a MEX file links, and
%   OMP_NUM_THREADS is read once, when that runtime starts.
%
%   THE THREAD COUNT DOES NOT CHANGE A RESULT. Every loop is
%   schedule(static) over independent epochs with no reduction and no state
%   carried between epochs, so each epoch is computed by the same
%   instructions whichever thread runs it. The precision test asserts this
%   bit for bit at one, two and the default number of threads, on an arc
%   of 1000 epochs through every gateway command whose loop is parallel and
%   which MATLAB reaches without a kernel; the C suite asserts it for the
%   time scales and the Earth rotation angle.
%   What the count changes is the time: a short arc, under the gateway's
%   parallel threshold of 64 epochs, runs on one thread whatever is set.
%
%   INSIDE A PARFOR WORKER THE GATEWAY RUNS ONE THREAD: N workers each
%   opening N threads would oversubscribe the machine N-fold. There only
%   mexThreads(1) is accepted; any other request is refused with
%   clampedWorker. A query is always answered.
%
% ACCURACY
%   Not applicable; the function sets a resource limit and computes no
%   numerical quantity. Without OpenMP the gateway runs one thread, reports
%   1, and accepts a request it cannot act on.
%
% ERRORS
%   referenceSystem:mexThreads:notBuilt        The gateway is not built.
%   referenceSystem:mexThreads:clampedWorker   More than one thread was asked
%                                              for inside a parfor worker.
%
% REFERENCES
%   OpenMP Architecture Review Board, OpenMP Application Programming
%   Interface, Version 4.5 (2015), Sec. 2.7.1 (the schedule clause) and
%   Sec. 2.5 (the num_threads clause).
%   Handover section C.9 (threads and the parfor clamp).
%
% EXAMPLE
%   previous = referenceSystem.mexThreads(1);    % one thread for a profile
%   restore = onCleanup(@() referenceSystem.mexThreads(previous));
%   fprintf('%d thread(s) in force\n', referenceSystem.mexThreads());
%
% KEYWORDS
%   MEX, gateway, OpenMP, threads, parallel, reproducibility
%
% See also MEXINFO, BUILDMEX.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 07:45 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        % The default is never used as 0: an omitted argument is a QUERY
        % (nargin == 0 below), an explicit 0 resets to the OpenMP default.
        requested (1,1) double {mustBeInteger, mustBeNonnegative, ...
            mustBeLessThanOrEqual(requested, 4096)} = 0
    end

    gatewayFile = fullfile(fileparts(mfilename('fullpath')), 'private', ...
        "mexGateway." + string(mexext()));
    if ~isfile(gatewayFile)
        error('referenceSystem:mexThreads:notBuilt', ...
            ['The MEX gateway is not built, so it has no thread count to ', ...
            'read or set. Run referenceSystem.buildMex first.']);
    end

    if nargin == 0
        threadCount = double(mexGateway('threads'));
        return
    end

    try
        threadCount = double(mexGateway('threads', requested));
    catch cause
        if cause.identifier == "referenceSystem:mex:clampedThreads"
            error('referenceSystem:mexThreads:clampedWorker', ...
                ['Inside a parfor worker the gateway runs one thread, ', ...
                'and %d were asked for. Only mexThreads(1) is ', ...
                'accepted there.'], requested);
        end
        rethrow(cause);
    end
end
