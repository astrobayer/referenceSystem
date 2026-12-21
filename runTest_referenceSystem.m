function results = runTest_referenceSystem(tier, options)
%RUNTEST_REFERENCESYSTEM The ONE test entry point: set up, run a tier, judge, or error.
%
%   runTest_referenceSystem()
%   runTest_referenceSystem("deep", DataPool = "E:\DATAPOOL")
%   results = runTest_referenceSystem(tier, Name = Value)
%
%   THIS IS THE ONE TEST ENTRY POINT OF THE TOOLBOX, runTest_<reponame>.m as
%   in every astrobayer repository (docs/DATA_POOL.md section 5;
%   referenceSystemCiGate.m through 8.x). A developer and the CI job call it
%   (`matlab -batch "runTest_referenceSystem"`). It is the gate that protects
%   main, and it is NEVER a bare runTestSuite call: runTestSuite RETURNS its
%   results and does not raise for failed or filtered tests - only for a
%   broken run (see its ERRORS) - so a caller that merely checks for an
%   exception treats a red run as a pass. The judgement is this file's job
%   and is made in one place.
%
%   It calls setup_referenceSystem(Save = false), so pathdef.m is never
%   written, and puts back the MATLAB path and DATAPOOL it found when it ends.
%
%   It prints its verdict: the root-level test entry point is one of the four
%   places the toolbox's printing rule (handover section B.1, principle 10)
%   allows, beside setup's installer summary, downloadData's plan and progress
%   under Verbose and runTestSuite's opt-in framework output.
%
% INPUT ARGUMENTS
%   Name    Size  Type     Units  Description
%   ----    ----  ----     -----  -----------
%   tier    1x1   string   -      The test tier. Default "fast".
%                                 "fast": every test WITHOUT the tags speed
%                                 and realdata - the development tier, what a
%                                 pull request runs; committed data only, no
%                                 data folder and no network.
%                                 "deep": the fast tier PLUS the tests that
%                                 read the full data (tag realdata) and the
%                                 speed tests (tag speed), with the BENCHMARKS
%                                 table. Started by hand. A realdata test
%                                 whose data are absent is skipped by design
%                                 (runTestSuite's allow-list), never failed.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name      Size  Type      Default  Description
%   ----      ----  ----      -------  -----------
%   DataPool  1x1   string    ""       ABSOLUTE path of the existing folder
%                                      that holds the data of the deep tier,
%                                      in the layout setup_referenceSystem
%                                      prints. It is set as DATAPOOL for the
%                                      run, which is how the tests receive
%                                      it, and DATAPOOL is restored after.
%                                      "" leaves DATAPOOL as it is; when that
%                                      is unset too, the realdata tests skip.
%   Exit      1x1   logical   false    End MATLAB with status 0 (green) or 1
%                                      (red) instead of returning or raising.
%                                      For -batch runs only: it closes an
%                                      interactive session.
%   FileID    1x1   double    -1       File identifier from fopen the
%                                      messages also go to; -1 none (R8,
%                                      logbook).
%   ShowOnScreen 1x1 logical  true     Print the messages on screen.
%
% OUTPUT ARGUMENTS
%   Name      Size  Type                        Units  Description
%   ----      ----  ----                        -----  -----------
%   results   1xT   matlab.unittest.TestResult  -      The result of every
%                                                      test run. Side
%                                                      effects: console
%                                                      summary, the report
%                                                      written by
%                                                      runTestSuite, and an
%                                                      error on red.
%
% METHOD
%   THE ALLOW-LIST IS NOT COPIED HERE. runTestSuite owns the catalogue of
%   tests whose assumption is expected not to hold and returns the
%   classification in its third output. Keeping a second copy in this file is
%   the defect tools/auditPackage.py's own header calls out - two instruments
%   disagreeing after one of them is edited - so the count is read from the
%   authority and never recomputed.
%
%   COVERAGE IS EVIDENCE, NOT AN ASSUMPTION. Every tests/Test*.m on disk must
%   appear in the results. runTestSuite already refuses a class that parsed
%   but contributed no tests; this check also catches a class that the folder
%   scan never reached, which is the failure mode that looks like a smaller
%   green run.
%
%   THE ARTEFACT IS PRODUCED BEFORE THE VERDICT IS RAISED, so a red run still
%   uploads the report a reader needs. That is runTestSuite's own ordering and
%   this function does not undo it.
%
% ACCURACY
%   Not applicable; the function judges a run and computes no numerical
%   quantity. The figures it prints are counts taken from the results.
%
% ERRORS
%   referenceSystem:runTest_referenceSystem:pathNotAbsolute
%       DataPool is a relative path.
%   referenceSystem:runTest_referenceSystem:noSuchFolder
%       DataPool is no existing folder.
%   referenceSystem:runTest_referenceSystem:red
%       The run is not green. Raised for any of: a failed test; a filtered
%       test that is NOT on the runTestSuite allow-list; a test class on disk
%       that contributed nothing to the run; a report file that was not
%       written. The message lists every reason, not the first one.
%
% REFERENCES
%   Handover section C.10 (installation and entry points). The workflow that
%   calls this function is .github/workflows/ci.yml.
%
% EXAMPLE
%   % exactly what the CI runs:
%   %   matlab -batch "runTest_referenceSystem"
%   runTest_referenceSystem();
%   % everything, on the full data in your folder (NOT RUN here):
%   %   runTest_referenceSystem("deep", DataPool = "E:\DATAPOOL");
%
% KEYWORDS
%   test entry point, tier, fast, deep, ci, gate, test suite, verdict
%
% See also SETUP_REFERENCESYSTEM, REFERENCESYSTEM.RUNTESTSUITE
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-08-21 15:20 (CEST, UTC+02:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        tier (1,1) string {mustBeMember(tier, ["fast", "deep"])} = "fast"
        options.DataPool (1,1) string = ""
        options.Exit (1,1) logical = false
        options.FileID (1,1) double {mustBeInteger} = -1
        options.ShowOnScreen (1,1) logical = true
    end
    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8

    toolboxRoot = string(fileparts(mfilename('fullpath')));

    % NO TRACE: the path found is put back when this function ends, however
    % it ends. Setup below runs with Save=false, so pathdef.m is not written.
    previousPath = path();
    restorePath = onCleanup(@() path(previousPath));

    % THE DATA FOLDER OF THE DEEP TIER REACHES THE TESTS AS DATAPOOL, the one
    % variable the tests read (docs/DATA_POOL.md sections 1 and 5). Judged
    % here, before anything runs; the functions under test look nothing up.
    if strlength(strtrim(options.DataPool)) > 0
        dataPool = checkedDataPool(strtrim(options.DataPool));
        previousPool = getenv('DATAPOOL');
        restorePool = onCleanup(@() setenv('DATAPOOL', previousPool));
        setenv('DATAPOOL', char(dataPool));
    end

    isCi = strcmp(getenv('REFERENCESYSTEM_CI'), '1');
    if isCi
        % Headless runner: MATLAB -batch has no display, so any test that
        % opens a figure must not try to show one. Deliberately session-wide
        % and not restored: the CI session ends with this function.
        set(groot, 'DefaultFigureVisible', 'off');
    end

    % --- install ---------------------------------------------------------
    % Save=false: the runner is ephemeral, and CI never saves the MATLAB path
    %   on the shared runner.
    % NOTHING IS DOWNLOADED (D135). Setup reads the pool and prints what is
    %   there; the fast tier reads committed files only, and the realdata
    %   tier reads whatever the runner's pool holds.
    % Build="always" ON CI ONLY: a fresh checkout carries no compiled gateway,
    %   and forcing the build makes the MEX compile itself part of the gate
    %   rather than a side effect of "auto" that a cache could skip.
    % Build="auto" EVERYWHERE ELSE. A local run of this gate is a second
    %   MATLAB next to one that already has the toolbox loaded: the
    %   toolboxInstaller GUI runs setup in its own MATLAB and this gate in a
    %   "-batch" one, and a desktop session runs `matlab -batch
    %   runTest_referenceSystem` the same way. Windows refuses to overwrite a
    %   DLL another process has mapped, so a forced relink fails there
    %   (MEASURED 2026-11-06: the installer's MATLAB held mexGateway.mexw64
    %   and the gate's relink failed with mexBuildFailed). "auto" still
    %   rebuilds when the binary is missing or any C source differs from the
    %   one it was built from (the digest in mexGateway.sources), so a local
    %   run can never test a stale binary; it only skips a relink that would
    %   produce the same gateway.
    if isCi
        buildMode = "always";
    else
        buildMode = "auto";
    end
    setup_referenceSystem('Save', false, 'Build', buildMode, 'Verbose', true);

    % --- run -------------------------------------------------------------
    % D135: the fast tier is every test but the two optional tiers; each
    % optional tier is its own tag.
    selected = "all";
    excluded = strings(1, 0);
    if tier == "fast"
        excluded = ["speed", "realdata"];
    end
    [results, reportFile, summary] = referenceSystem.runTestSuite( ...
        'Verbose', true, 'Tags', selected, 'ExcludeTags', excluded);

    % --- gather the evidence ---------------------------------------------
    reason = strings(0, 1);

    failedCount = sum([results.Failed]);
    if failedCount > 0
        failedName = string({results([results.Failed]).Name});
        reason(end + 1, 1) = sprintf('%d test(s) FAILED: %s', ...
            failedCount, join(failedName, ', '));
    end

    if summary.unexpectedFilter > 0
        reason(end + 1, 1) = sprintf( ...
            ['%d test(s) were filtered WITHOUT being on the intended-filter ', ...
            'allow-list: %s'], summary.unexpectedFilter, ...
            join(summary.unexpectedFilterName, ', '));
    end

    onDisk = erase(string({dir(fullfile(toolboxRoot, 'tests', 'Test*.m')).name}), ".m");
    ranClass = unique(testClassName(string({results.Name})));
    % A class with no test in the chosen tags is expected to be absent: in a
    % fast run that is a class of speed or realdata tests only, in an optional
    % tier every class without one of its tag. The parse check (a class contributing NO test at
    % all) is runTestSuite's and runs before the selection, so it holds.
    fullSuite = matlab.unittest.TestSuite.fromFolder(char(fullfile(toolboxRoot, 'tests')));
    inScope = arrayfun(@(t) (selected == "all" || ...
        any(ismember(string(t.Tags), selected))) && ...
        ~any(ismember(string(t.Tags), excluded)), fullSuite);
    expected = unique(testClassName(string({fullSuite(inScope).Name})));
    missingClass = setdiff(intersect(onDisk, expected), ranClass);
    if ~isempty(missingClass)
        reason(end + 1, 1) = sprintf( ...
            '%d test class(es) on disk contributed nothing to the run: %s', ...
            numel(missingClass), join(missingClass, ', '));
    end

    if ~isfile(reportFile)
        reason(end + 1, 1) = sprintf('No report was written at %s', reportFile);
    end

    % --- verdict ---------------------------------------------------------
    say('\nrunTest_referenceSystem: tier %s (tags %s; excluded: %s)\n', ...
        tier, join(selected, ", "), strjoin([excluded, ""], " "));
    say(['\nrunTest_referenceSystem: %d tests, %d passed, %d failed, %d skipped by ', ...
        'design, %d unexpected filters\n'], numel(results), ...
        sum([results.Passed]), failedCount, summary.intendedSkip, ...
        summary.unexpectedFilter);
    say('runTest_referenceSystem: report at %s\n', reportFile);
    echoBenchmarks(reportFile, options);

    if ~isempty(reason)
        if options.Exit
            say('runTest_referenceSystem RED:\n  %s\n', ...
                join(reason, sprintf('\n  ')));
            exit(1);
        end
        error('referenceSystem:runTest_referenceSystem:red', ...
            'runTest_referenceSystem RED:\n  %s', join(reason, sprintf('\n  ')));
    end

    say('runTest_referenceSystem: GREEN\n');
    if options.Exit
        exit(0);
    end
end

% =========================== local functions ===========================

function dataPool = checkedDataPool(dataPool)
%CHECKEDDATAPOOL Refuse a DataPool that is relative or no existing folder.
%   Judged with this file's own identifiers and without the package, which
%   is not on the path before setup ran.
%
%   dataPool   1x1   string   the DataPool option, trimmed and not empty

    if ispc
        isAbsolute = ~isempty(regexp(char(dataPool), ...
            '^([A-Za-z]:[\\/]|\\\\[^\\/]|//[^\\/])', 'once'));
    else
        isAbsolute = startsWith(dataPool, "/");
    end
    if ~isAbsolute
        error('referenceSystem:runTest_referenceSystem:pathNotAbsolute', ...
            ['DataPool "%s" is not an absolute path (docs/DATA_POOL.md ', ...
            'section 1).'], dataPool);
    end
    if ~isfolder(dataPool)
        error('referenceSystem:runTest_referenceSystem:noSuchFolder', ...
            'DataPool "%s" is not an existing folder.', dataPool);
    end
end

function className = testClassName(testName)
%TESTCLASSNAME The test class of each test name, parameters removed.
%   A test name is Class/method; a class-level parameterisation writes
%   Class[p=x]/method and a method-level one method(p=y). The class is the
%   part before the first "/", with every bracketed parameter removed.
%
%   testName    1xN   string   names as TestResult.Name or Test.Name give them
%   className   1xN   string   the class each test belongs to

    className = regexprep(extractBefore(testName + "/", "/"), ...
        '[\[\(][^\]\)]*[\]\)]', '');
end

function echoBenchmarks(reportFile, options)
%ECHOBENCHMARKS Copy the report's BENCHMARKS table to the console.
%
%   WHY THIS EXISTS: A BENCHMARK NOBODY CAN READ IS A BENCHMARK NOBODY
%   REREADS. The numbers are logged by the speed tests at Concise, which
%   puts them in the report and not on the console, and the report leaves
%   the runner only as an uploaded artefact. That is fine for a reader with
%   a browser and useless to a session that has only the job log - and a
%   CI-only session is the normal way this toolbox is developed, not the
%   exceptional one. Rev. 1.247 met this head on: the orbitSunGeometry
%   target had to be derived from the method's WALL TIME, an upper bound,
%   because its median sat in an artefact whose blob host the egress policy
%   refuses with a 403 on CONNECT. A bound that was read beat a median that
%   was assumed, but only because there was no third option. This is it.
%
%   THE LOG LEVEL OF THE TESTS IS DELIBERATELY NOT CHANGED. Raising eleven
%   call sites from Concise to Terse would put every benchmark on every
%   local console for the sake of one consumer, and the tests' choice about
%   their own verbosity is theirs. What changes is CI POLICY, which this
%   file owns and nothing else does - the report is read back after it is
%   written, and the one table a later session needs is echoed.
%
%   IT NEVER FAILS THE RUN. An unreadable or sectionless report is already
%   caught by the gate's own reportFile check; a second verdict raised from
%   a printing helper would be a new way for CI to go red that has nothing
%   to do with the toolbox.
%
%   reportFile   1x1   string   path written by runTestSuite

    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8
    if ~isfile(reportFile)
        return
    end

    try
        reportLine = string(splitlines(fileread(reportFile)));
    catch
        return
    end

    % The sections of the section D.3 report are separated by a rule of
    % dashes, so the table runs from its own heading to the next rule. The
    % heading is matched whole: "BENCHMARKS" must not also match a row that
    % happens to mention the word.
    first = find(strcmp(strtrim(reportLine), "BENCHMARKS"), 1);
    if isempty(first)
        return
    end
    isRule = startsWith(strtrim(reportLine), "-----");
    last = first + find(isRule(first + 1:end), 1) - 1;
    if isempty(last)
        last = numel(reportLine);
    end

    say('\nrunTest_referenceSystem: benchmarks as recorded in the report\n');
    say('%s\n', reportLine(first:last));
end
