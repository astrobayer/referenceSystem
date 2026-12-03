function measureReview(out)
%MEASUREREVIEW Speed measurements for the numerics review: profile, timeit at three sizes, threads.
    root = fileparts(which('setupReferenceSystem'));
    eopFile = fullfile(root, 'data', 'eopc04.1962-now');
    eop = referenceSystem.readEop(eopFile);
    rec = struct('call', {}, 'n', {}, 'median', {}, 'spread', {}, 'threads', {});
    sizes = [1e3 1e4 1e5];
    for n = sizes
        ep = referenceSystem.mjdToEpoch(60310 + (0:n-1)'/86400, "UTC");
        xyz = [6378137 + 500e3*rand(n,1), 1e6*randn(n,1), 1e6*randn(n,1)];
        rec = addRec(rec, "rotationItrsToGcrs R", n, @() referenceSystem.rotationItrsToGcrs(ep, 'Eop', eop));
        rec = addRec(rec, "rotationItrsToGcrs R,Rdot,Rddot", n, @() rotAll(ep, eop));
        rec = addRec(rec, "convertTimeScale UTC->TT", n, @() referenceSystem.convertTimeScale(ep, "TT"));
        rec = addRec(rec, "convertTimeScale UTC->TDB", n, @() referenceSystem.convertTimeScale(ep, "TDB"));
        rec = addRec(rec, "interpolateEop", n, @() referenceSystem.interpolateEop(eop, ep));
        rec = addRec(rec, "cartesianToGeodetic", n, @() referenceSystem.cartesianToGeodetic(xyz));
    end
    % threads: MATLAB maxNumCompThreads 1 vs default, results bit-identical?
    n = 1e4;
    ep = referenceSystem.mjdToEpoch(60310 + (0:n-1)'/86400, "UTC");
    [R0, Rd0, Rdd0] = referenceSystem.rotationItrsToGcrs(ep, 'Eop', eop);
    old = maxNumCompThreads(1);
    [R1, Rd1, Rdd1] = referenceSystem.rotationItrsToGcrs(ep, 'Eop', eop);
    maxNumCompThreads(old);
    fprintf('THREADS rotationItrsToGcrs maxNumCompThreads 1 vs %d: max|dR|=%.3g max|dRdot|=%.3g max|dRddot|=%.3g\n', ...
        old, max(abs(R0(:)-R1(:))), max(abs(Rd0(:)-Rd1(:))), max(abs(Rdd0(:)-Rdd1(:))));
    [R2, Rd2, Rdd2] = referenceSystem.rotationItrsToGcrs(ep, 'Eop', eop);
    fprintf('REPEAT rotationItrsToGcrs same session: identical R %d Rdot %d Rddot %d\n', ...
        isequal(R0,R2), isequal(Rd0,Rd2), isequal(Rdd0,Rdd2));
    % OpenMP thread count of the MEX core: OMP_NUM_THREADS=1 after unloading the MEX
    info0 = referenceSystem.mexInfo();
    oldEnv = getenv('OMP_NUM_THREADS');
    setenv('OMP_NUM_THREADS', '1'); clear mex; %#ok<CLMEX>
    [R3, Rd3, Rdd3] = referenceSystem.rotationItrsToGcrs(ep, 'Eop', eop);
    info1 = referenceSystem.mexInfo();
    setenv('OMP_NUM_THREADS', oldEnv); clear mex; %#ok<CLMEX>
    fprintf('OMPTHREADS %g vs %g: max|dR|=%.3g max|dRdot|=%.3g max|dRddot|=%.3g isequal %d %d %d\n', ...
        info0.threadCount, info1.threadCount, max(abs(R0(:)-R3(:))), max(abs(Rd0(:)-Rd3(:))), ...
        max(abs(Rdd0(:)-Rdd3(:))), isequal(R0,R3), isequal(Rd0,Rd3), isequal(Rdd0,Rdd3));
    % profile one typical call: one day at 1 s (GRACE-type arc)
    ep = referenceSystem.mjdToEpoch(60310 + (0:86399)'/86400, "GPS");
    profile clear; profile on;
    rotAll(ep, eop);
    profile off;
    p = profile('info');
    ft = p.FunctionTable;
    [~, ix] = sort([ft.TotalTime] - arrayfun(@(f) sum([f.Children.TotalTime]), ft), 'descend');
    tot = max([ft.TotalTime]);
    fprintf('PROFILE rotationItrsToGcrs(86400 GPS epochs, 3 outputs): total %.3f s\n', tot);
    [~, ix] = sort(arrayfun(@(f) f.TotalTime - sum([f.Children.TotalTime]), ft), 'descend');
    for k = ix(1:min(8, end)).'
        st = ft(k).TotalTime - sum([ft(k).Children.TotalTime]);
        fprintf('  self %8.4f s %5.1f %%  %s\n', st, 100*st/tot, ft(k).FunctionName);
    end
    % write baseline JSON
    for k = 1:numel(rec), rec(k).release = version; rec(k).machine = getenv('RUNNER_NAME'); rec(k).commit = getenv('GITHUB_SHA'); end
    fid = fopen(fullfile(out, 'speedBaseline.json'), 'w'); fprintf(fid, '%s', jsonencode(rec, 'PrettyPrint', true)); fclose(fid);
    for k = 1:numel(rec)
        fprintf('TIMING %-36s n=%7d median %.4g s spread %.3g s\n', rec(k).call, rec(k).n, rec(k).median, rec(k).spread);
    end
end

function rotAll(ep, eop)
    [~, ~, ~] = referenceSystem.rotationItrsToGcrs(ep, 'Eop', eop);
end

function rec = addRec(rec, name, n, f)
    f(); % warm-up
    t = zeros(1, 5);
    for k = 1:5, t0 = tic; f(); t(k) = toc(t0); end
    rec(end+1) = struct('call', name, 'n', n, 'median', median(t), 'spread', max(t) - min(t), 'threads', maxNumCompThreads);
end
