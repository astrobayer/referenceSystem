function runReview()
%RUNREVIEW Driver for the numerics review (review branch only).
%   Stages are selected by the file stages.txt beside this file.
    here = fileparts(mfilename('fullpath'));
    root = fileparts(fileparts(here));
    out = fullfile(here, 'out');
    if ~isfolder(out), mkdir(out); end
    stages = strtrim(string(splitlines(fileread(fullfile(here, 'stages.txt')))));
    stages = stages(stages ~= "" & ~startsWith(stages, "#"));
    fprintf('MATLAB %s | %s | computer %s | maxNumCompThreads %d | cores %d\n', ...
        version, getenv('RUNNER_NAME'), computer, maxNumCompThreads, feature('numcores'));
    try
        cpu = getenv('PROCESSOR_IDENTIFIER'); fprintf('CPU: %s\n', cpu);
    catch
    end
    fprintf('commit: %s\n', getenv('GITHUB_SHA'));
    setupReferenceSystem('Save', false, 'Build', "always", 'Verbose', false);
    for s = stages.'
        fprintf('\n===== STAGE %s =====\n', s);
        t0 = tic;
        try
            feval("stage_" + s, root, out);
        catch err
            fprintf(2, 'STAGE %s ERROR: %s\n%s\n', s, err.identifier, getReport(err, 'extended'));
        end
        fprintf('===== END STAGE %s (%.1f s) =====\n', s, toc(t0));
    end
end

function stage_baseline(root, out)
    import matlab.unittest.TestSuite
    import matlab.unittest.TestRunner
    import matlab.unittest.selectors.HasTag
    import matlab.unittest.plugins.CodeCoveragePlugin
    import matlab.unittest.plugins.codecoverage.CoberturaFormat
    addpath(fullfile(root, 'test'));
    suite = TestSuite.fromFolder(fullfile(root, 'test'));
    suite = suite.selectIf(~HasTag("speed") & ~HasTag("realdata"));
    runner = TestRunner.withTextOutput('OutputDetail', 1);
    runner.addPlugin(CodeCoveragePlugin.forFolder(fullfile(root, '+referenceSystem'), ...
        'IncludingSubfolders', true, 'Producing', CoberturaFormat(fullfile(out, 'coverage.xml'))));
    t0 = tic;
    r = runner.run(suite);
    fprintf('BASELINE: %d tests, %d passed, %d failed, %d incomplete, %.1f s\n', ...
        numel(r), sum([r.Passed]), sum([r.Failed]), sum([r.Incomplete]), toc(t0));
    bad = r([r.Failed] | [r.Incomplete]);
    for k = 1:numel(bad)
        fprintf('  NOT PASSED: %s (failed=%d)\n', bad(k).Name, bad(k).Failed);
    end
    T = table(string({r.Name}).', [r.Passed].', [r.Failed].', [r.Incomplete].', [r.Duration].', ...
        'VariableNames', ["Name" "Passed" "Failed" "Incomplete" "Duration"]);
    writetable(T, fullfile(out, 'baseline.csv'));
    % Coverage summary to the log (artifacts are not reachable from the review session).
    x = fileread(fullfile(out, 'coverage.xml'));
    tok = regexp(x, '<class[^>]*filename="([^"]*)"[^>]*line-rate="([^"]*)"', 'tokens');
    if isempty(tok)
        tok = regexp(x, '<class[^>]*line-rate="([^"]*)"[^>]*filename="([^"]*)"', 'tokens');
        tok = cellfun(@(c) c([2 1]), tok, 'UniformOutput', false);
    end
    fprintf('COVERAGE overall line-rate %s\n', char(regexp(x, '<coverage[^>]*line-rate="([^"]*)"', 'tokens', 'once')));
    for k = 1:numel(tok)
        fprintf('COVERAGE %s %s\n', tok{k}{2}, tok{k}{1});
    end
end

function stage_checkcode(root, out)
    files = [dir(fullfile(root, '+referenceSystem', '*.m')); dir(fullfile(root, '+referenceSystem', 'private', '*.m'))];
    fid = fopen(fullfile(out, 'checkcode.txt'), 'w'); c = onCleanup(@() fclose(fid));
    for k = 1:numel(files)
        f = fullfile(files(k).folder, files(k).name);
        info = checkcode(f, '-cyc', '-id', '-struct');
        for j = 1:numel(info)
            fprintf(fid, '%s\t%d\t%s\t%s\n', files(k).name, info(j).line, info(j).id, info(j).message);
            fprintf('CHECKCODE %s\t%d\t%s\t%s\n', files(k).name, info(j).line, info(j).id, info(j).message);
        end
    end
end

function stage_probes(root, out)
    addpath(fullfile(root, 'test'));
    here = fileparts(mfilename('fullpath'));
    classes = strtrim(string(splitlines(fileread(fullfile(here, 'probeClasses.txt')))));
    classes = classes(classes ~= "").';
    for c = classes
        f = fullfile(here, c + ".m");
        if ~isfile(f), continue, end
        fprintf('\n--- PROBE CLASS %s ---\n', c);
        try
            r = runtests(f, 'OutputDetail', 3);
            for k = 1:numel(r)
                fprintf('PROBERESULT %s passed=%d failed=%d incomplete=%d\n', r(k).Name, r(k).Passed, r(k).Failed, r(k).Incomplete);
            end
        catch e
            fprintf('PROBE CLASS %s ERROR %s: %s\n', c, e.identifier, e.message);
        end
    end
end

function stage_measure(root, out) %#ok<INUSD>
    here = fileparts(mfilename('fullpath'));
    addpath(here);
    measureReview(out);
end

function stage_faults(root, out) %#ok<INUSD>
    faultInjection(root);
end
