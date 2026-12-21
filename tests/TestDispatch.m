classdef TestDispatch < matlab.unittest.TestCase
%TESTDISPATCH Layer L6 test suite — namespace integrity, layering, provenance.
%
%   This class holds the toolbox-wide static checks: the namespace contract
%   tests, the path-misconfiguration guard, the layering scan and the
%   provenance scan. It also tests the dispatcher convertCoordinates.
%
%   These tests are the reason the class lives outside +referenceSystem and never
%   imports it: they must see the package exactly as a user does. An import would
%   make a function that was accidentally left out of the namespace resolve
%   anyway, which is precisely the defect being tested for.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 12:20 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    properties (Access = private)
        % THE SUITE, READ ONCE. matlab.unittest builds a fresh TestCase for
        % every test method, so an instrument that reads the suite has nowhere
        % to put the result - and four of them do. Before this change the ten
        % test classes, 9136 lines, were read five times and fully parsed
        % twice, at 0.552 s and 0.595 s for the two coverage instruments alone.
        % A TestClassSetup property is the framework's own answer: assigned
        % once for the class and visible to every test in it.
        SuiteSource
        CategoryCoverageMap
    end

    methods (TestClassSetup)

        function readTheSuiteOnce(testCase)
            %READTHESUITEONCE Parse the test classes for every instrument that needs them.
            %   THIS RUNS BEFORE EVERY TEST IN THE CLASS, INCLUDING THE ONES
            %   THAT DO NOT NEED IT, and a failure here fails all of
            %   TestDispatch rather than the four provenance tests. That is the
            %   price of the property and it is worth paying: it is the same
            %   code that ran twice before, so the failure surface is unchanged
            %   in kind, and if the parse is broken then every provenance
            %   verdict is meaningless anyway.
            file = testCase.testFiles();
            testCase.assertNotEmpty(file, 'No test classes found beside this one.');

            source = struct('className', {}, 'fileName', {}, 'line', {});
            for k = 1:numel(file)
                source(k).fileName = string(file(k).name);
                source(k).className = erase(string(file(k).name), ".m");
                source(k).line = split(string(fileread(fullfile( ...
                    file(k).folder, file(k).name))), newline);
            end
            testCase.SuiteSource = source;
            testCase.CategoryCoverageMap = testCase.categoryCoverage();
        end

    end

    methods (Test, TestTags = {'contract'})
        function optionSet_contract_refusesAnUnknownTargetAndName(testCase)
            % rev. 1.285: the front of the options standard. It lists the targets,
            % refuses an unknown one and a misspelt option by the engine's
            % identifiers, and completes the defaults of a target.
            targets = referenceSystem.optionSet();
            testCase.verifyTrue(any(targets == "rotationX"));
            testCase.verifyError(@() referenceSystem.optionSet("noSuchTarget"), ...
                'referenceSystem:options:unknownTarget');
            testCase.verifyError(@() referenceSystem.optionSet("rotationX", ...
                "Angleunit", "deg"), 'referenceSystem:options:unknownName');
            o = referenceSystem.optionSet("rotationX");
            testCase.verifyEqual(o.AngleUnit, "rad");
        end


        function setup_referenceSystem_contract_staleCheckSeesTheTopOfMex(testCase)
            % The staleness check once read only 'mex/**/*.c', and the
            % files that ever change - mexGateway.c, rsCore.c, rsCheb.c - live
            % at the TOP of mex/. sofa/ and iers/ are vendored and frozen, so
            % if ** skips the top level the maximum timestamp is pinned to
            % files that never move and the check can never fire. Three
            % consecutive sessions changed a top-level source and got no
            % rebuild; each time the symptom was read as an installation
            % problem.
            %
            % The test reads the SOURCE TEXT rather than calling setup,
            % because calling setup would compile the gateway - minutes, and a
            % compiler this machine may not have. What has to hold is that the
            % top level is globbed explicitly and does not depend on how **
            % is interpreted.
            setupText = string(fileread(fullfile(testCase.toolboxRoot(), ...
                'setup_referenceSystem.m')));
            testCase.verifyTrue( ...
                contains(setupText, "referenceSystem.mexSourceDigest(toolboxRoot)"), ...
                ['The rebuild check must glob the top of mex/ explicitly. ', ...
                'Relying on ** to span zero folder levels is what hid three ', ...
                'changes to mexGateway.c and rsCore.c.']);
            testCase.verifyTrue(contains(setupText, "mexGateway.sources"), ...
                'The manifest written by buildMex is what the digest is compared against.');
        end

        function buildMex_contract_compilesEveryCoreSource(testCase)
            % mex/rsCheb.c was added at one point, was covered by the
            % gcc harness, and was NOT in buildMex's source list - which named
            % mexGateway.c and rsCore.c one at a time. It would have compiled
            % under gcc forever and been absent from the .mexw64 the toolbox
            % actually calls, and the first symptom would have been an
            % undefined symbol at integration, a long way from the cause.
            %
            % The test reads the FOLDER and the SOURCE TEXT, not the build
            % report, so it holds on a machine with no compiler and it fails
            % if someone reverts the glob to a list of names.
            mexFolder = fullfile(testCase.toolboxRoot(), 'mex');
            coreEntry = dir(fullfile(mexFolder, '*.c'));
            testCase.assertNotEmpty(coreEntry, 'mex/ contains no .c files.');

            buildText = string(fileread(fullfile(testCase.packageFolder(), ...
                'buildMex.m')));
            testCase.verifyTrue(contains(buildText, "dir(fullfile(mexFolder, '*.c'))"), ...
                ['buildMex must glob the top of mex/ rather than name its ', ...
                'sources, or a new core file will be built by gcc and left ', ...
                'out of the MEX binary.']);

            % And every file that glob will pick up has to be a real core
            % source, not a stray: a test .c or a scratch .c dropped in mex/
            % would be compiled into the gateway without anyone deciding to.
            expected = ["mexGateway.c"; "rsCore.c"; "rsCheb.c"; "rsApi.c"];
            found = sort(string({coreEntry.name}))';
            testCase.verifyEqual(found, sort(expected), ...
                ['The top of mex/ holds a file the build will compile that ', ...
                'this test does not know about. Add it here deliberately or ', ...
                'move it out of mex/.']);
        end

        function mexSourceDigest_contract_changesWithContentNotWithTime(testCase)
            % THE PROPERTY THE TIMESTAMP CHECK DID NOT HAVE.
            % Three revisions shipped a changed C source and none rebuilt,
            % because a ZIP stores naive local time and the archive was built
            % on a UTC machine and unpacked on a UTC+2 one. Touching a file
            % must NOT change the digest; editing one byte MUST.
            root = testCase.toolboxRoot();
            first = referenceSystem.mexSourceDigest(root);
            testCase.verifyGreaterThanOrEqual(first, 0);
            testCase.verifyEqual(referenceSystem.mexSourceDigest(root), first, ...
                'The digest must be a function of content alone.');
            % 7.0.0: the root is optional and defaults to this toolbox.
            testCase.verifyEqual(referenceSystem.mexSourceDigest(), first, ...
                'The default root must be the installed toolbox.');

            scratch = fullfile(tempname(), 'mex');
            cleanup = onCleanup(@() rmdir(fileparts(scratch), 's'));
            mkdir(scratch);
            source = fullfile(scratch, 'aFile.c');
            fileId = fopen(source, 'w');
            fprintf(fileId, 'int a = 1;\n');
            fclose(fileId);
            base = referenceSystem.mexSourceDigest(fileparts(scratch));

            % Touch: same bytes, new modification time. The old check would
            % have fired on this and it must not.
            pause(0.01);
            fileId = fopen(source, 'w');
            fprintf(fileId, 'int a = 1;\n');
            fclose(fileId);
            testCase.verifyEqual(referenceSystem.mexSourceDigest( ...
                fileparts(scratch)), base, ...
                'Rewriting identical bytes must not change the digest.');

            % One byte different.
            fileId = fopen(source, 'w');
            fprintf(fileId, 'int a = 2;\n');
            fclose(fileId);
            testCase.verifyNotEqual(referenceSystem.mexSourceDigest( ...
                fileparts(scratch)), base, ...
                'A one-byte edit must change the digest.');

            % A new file, which is how rsApi.c was once added.
            fileId = fopen(fullfile(scratch, 'bFile.h'), 'w');
            fprintf(fileId, '#define B 1\n');
            fclose(fileId);
            testCase.verifyNotEqual(referenceSystem.mexSourceDigest( ...
                fileparts(scratch)), base, ...
                'Adding a source must change the digest.');
        end

        function mexSourceDigest_contract_refusesASourceItCannotRead(testCase)
            % A SKIPPED SOURCE IS A STALE GATEWAY READ AS CURRENT. The digest
            % used to `continue` past any file fopen could not open, so its
            % bytes never reached the sum and an edit to it could not change
            % the digest. A folder named like a source is the one portable way
            % to present a path fopen cannot read as a file.
            scratch = fullfile(tempname(), 'mex');
            cleanup = onCleanup(@() rmdir(fileparts(scratch), 's'));
            mkdir(scratch);
            fileId = fopen(fullfile(scratch, 'aFile.c'), 'w');
            fprintf(fileId, 'int a = 1;\n');
            fclose(fileId);
            mkdir(fullfile(scratch, 'notAFile.c'));

            testCase.verifyError(@() referenceSystem.mexSourceDigest( ...
                fileparts(scratch)), ...
                'referenceSystem:mexSourceDigest:unreadableSource', ...
                'An unreadable source must be refused, not left out of the digest.');
        end

        function buildMex_contract_aManifestItCannotWriteIsReported(testCase)
            % A MISSING MANIFEST SENDS SETUP BACK TO TIMESTAMPS, the check the
            % digest exists to replace, so a manifest that could not be written
            % must be said. A static check for the reason given in
            % aLockedOutputIsNotBlamedOnOpenMp: reaching the line needs a full
            % build. What is asserted is that the branch where fopen fails
            % raises the documented warning instead of passing silently.
            source = string(fileread(which('referenceSystem.buildMex')));
            manifestBlock = extractBetween(source, ...
                "fileId = fopen(manifestFile, 'w');", "fprintf(fileId,");
            testCase.assertNotEmpty(manifestBlock, ...
                'The manifest write was not found; this test is stale.');
            testCase.verifyTrue(contains(manifestBlock(1), ...
                "referenceSystem:buildMex:manifestNotWritten"), ...
                'A manifest that could not be written must raise manifestNotWritten.');
            testCase.verifyNotEmpty(regexp(source, ['% WARNINGS\s+%\s+', ...
                'referenceSystem:buildMex:manifestNotWritten'], 'once'), ...
                'The warning must be documented under WARNINGS.');
        end

        function buildMex_contract_theCompilerLogIsCapturedNotPrinted(testCase)
            % LIBRARY CODE DOES NOT PRINT, and mex prints its own progress and
            % the compiler's. Every mex call in buildMex must go
            % through a handle evaluated by evalc, and the log of the gateway
            % build is returned in the report. Static, because a real build
            % takes a minute and a compiler.
            source = string(fileread(which('referenceSystem.buildMex')));
            % Each comment to the end of ITS line. '(?m)%.*$' cut from the
            % first percent sign to the end of the file, because MATLAB's dot
            % matches a newline, and left both checks below nothing to find
            % (fixed in 7.2.0).
            code = regexprep(source, '%[^\n]*', '');
            direct = regexp(code, '(?<!@\(\) )\<mex\(', 'match');
            testCase.verifyEmpty(direct, ...
                'buildMex calls mex directly, so the compiler log reaches the console.');
            testCase.verifyTrue(contains(code, "evalc('compileGateway()')"), ...
                'The gateway build must be captured with evalc.');
            testCase.verifyTrue(contains(code, "'compilerLog', compilerLog"), ...
                'The captured log must be returned in the build report.');
        end

        function downloadData_contract_smallBodiesLeavesTheLegacyKernelToAll(testCase)
            % "all" is the ONLY Set that reaches the legacy de421.bsp.
            % downloadData treated "smallBodies" as a synonym of "all" and
            % fetched de421.bsp with it, against dataCatalogue's own statement
            % and the comment above the switch. Read from the manifest in a
            % scratch pool, with a Downloader that refuses every transfer.
            pool = string(tempname());
            cleanupPool = onCleanup(@() TestDispatch.removeIfPresent(pool));
            mkdir(pool);
            previousState = warning('off', 'referenceSystem:downloadData:incompleteFetch');
            restoreWarning = onCleanup(@() warning(previousState));
            consumeWarning = onCleanup(@() lastwarn('', ''));

            smallBodies = referenceSystem.downloadData("SPICE", Set = "smallBodies", ...
                Span = "short", DataPool = pool, Verbose = false, ...
                Downloader = @TestDispatch.refuseDownload);
            everything = referenceSystem.downloadData("SPICE", Set = "all", ...
                Span = "short", DataPool = pool, Verbose = false, ...
                Downloader = @TestDispatch.refuseDownload);

            testCase.verifyTrue(any(smallBodies.File == "sb441-n16.bsp"), ...
                '"smallBodies" must include the small-body kernel.');
            testCase.verifyFalse(any(smallBodies.File == "de421.bsp"), ...
                '"smallBodies" must not reach the legacy de421.bsp (D134).');
            testCase.verifyEqual(setdiff(everything.File, smallBodies.File), ...
                "de421.bsp", '"all" must be "smallBodies" plus de421.bsp exactly.');
        end

        function setup_referenceSystem_contract_aFailedSetupTakesBackItsPathEntry(testCase)
            % SETUP ADDED ITS FOLDER AND THEN RAISED, AND THE ENTRY STAYED: a
            % refused call left a half-configured path, which its own help
            % said it never does. The folder is taken off the path, the call
            % is made from inside it so setup_referenceSystem resolves, and a
            % DataPool that is a file makes it raise after the addpath.
            previousFolder = pwd;
            previousPath = path();
            restore = onCleanup(@() TestDispatch.restoreEnvironment( ...
                previousFolder, previousPath));
            root = string(testCase.toolboxRoot());

            occupied = string(tempname()) + ".txt";
            fileId = fopen(occupied, 'w');
            testCase.assertNotEqual(fileId, -1, "Could not create " + occupied);
            fclose(fileId);
            cleanupFile = onCleanup(@() delete(occupied));

            isRoot = @() TestDispatch.normalizePath(split(string(path()), pathsep)) == ...
                TestDispatch.normalizePath(root);
            if any(isRoot())
                rmpath(char(root));
            end
            cd(root);

            testCase.verifyError(@() setup_referenceSystem( ...
                TestDispatch.setupOptionsForTesting{:}, 'Build', "never", ...
                'DataPool', occupied), ...
                'referenceSystem:dataPool:pathIsAFile');
            testCase.verifyFalse(any(isRoot()), ...
                'A setup that raised left its folder on the path.');
        end

        function namespace_contract_packageResolvesUniquely(testCase)
            % Namespace rule: nothing else on the path may answer to the name
            % referenceSystem. The package must also actually be reachable, which
            % is asserted through the function every later test needs first.
            toolboxRoot = testCase.toolboxRoot();
            matches = TestDispatch.whichAll('referenceSystem');
            foreign = matches(~contains(matches, toolboxRoot));

            testCase.verifyEmpty(foreign, ...
                "The name referenceSystem also resolves outside this toolbox: " + ...
                TestDispatch.describeList(string(foreign)));
            % which, not exist: a package function is invisible to exist because
            % the package folder is not on the path.
            testCase.verifyNotEmpty(which('referenceSystem.toolboxVersion'), ...
                'The +referenceSystem package is not reachable from the MATLAB path.');
        end

        function namespace_contract_noBaseMatlabCollision(testCase)
            % Namespace rule: an exported name that also names a base MATLAB
            % function is a hazard for the documented import referenceSystem.*
            % workflow, and on a case-insensitive filesystem two names differing
            % only in case are one name. Every exported name is checked against
            % which(name, '-all').
            %
            % Only *path-reachable* matches count. which also reports methods and
            % functions that live inside +namespace or @class folders; those are
            % not on the path, cannot be called unqualified and therefore cannot
            % collide with anything (measured: runTestSuite is reported
            % against a private method of matlab.unittest.TestRunner).
            toolboxRoot = testCase.toolboxRoot();
            exportedName = [testCase.exportedNames(); testCase.globalNames()];

            testCase.assertNotEmpty(exportedName, 'The package exports no functions.');

            isColliding = false(numel(exportedName), 1);
            collidingWith = strings(numel(exportedName), 1);
            for k = 1:numel(exportedName)
                matches = string(TestDispatch.whichAll(char(exportedName(k))));
                foreign = matches(~contains(matches, toolboxRoot));
                foreign = foreign(TestDispatch.isPathReachable(foreign));
                isColliding(k) = ~isempty(foreign);
                if isColliding(k)
                    collidingWith(k) = foreign(1);
                end
            end

            testCase.verifyFalse(any(isColliding), ...
                "Exported names collide with base MATLAB: " + ...
                TestDispatch.describeList( ...
                    exportedName(isColliding)+" <- "+collidingWith(isColliding)));
        end

        function namespace_contract_packageFolderNotOnPath(testCase)
            % Namespace rule: only the distribution folder goes on the path.
            % Adding +referenceSystem itself makes every function visible both
            % qualified and unqualified and reintroduces every shadowing problem
            % the namespace was adopted to remove.
            packageFolder = fullfile(testCase.toolboxRoot(), '+referenceSystem');
            pathEntry = split(string(path()), pathsep);

            testCase.verifyFalse(any(pathEntry == string(packageFolder)), ...
                ['The +referenceSystem folder is on the MATLAB path. ', ...
                'Remove it and add the parent folder instead.']);
        end

        function runTestSuite_contract_theIntentionalSkipListIsNotStale(testCase)
            % AN ALLOW-LIST IS A CLAIM ABOUT NAMES, AND NAMES GET RENAMED.
            % Every entry in intendedFilterCatalogue suppresses one test's INC
            % label for the life of the toolbox. Rename that test and the entry
            % stops matching - silently, because a name that matches nothing
            % looks exactly like a name that matches something not filtered
            % today. The report would then show an unexplained filtered test
            % again, which is precisely the defect that split exists to remove,
            % reintroduced by an edit nobody would connect to it.
            %
            % Checked statically and deliberately so: building the whole suite
            % here would re-run every constructor, and what is asserted is a
            % spelling rather than a behaviour.
            runnerText = string(fileread(which('referenceSystem.runTestSuite')));
            catalogueText = extractBetween(runnerText, ...
                "function catalogue = intendedFilterCatalogue()", "reason = [");
            testCase.assertNotEmpty(catalogueText, ...
                ['The intentional-skip catalogue was not found in ', ...
                'runTestSuite; this test is stale, not the list.']);

            listed = TestDispatch.capturedNames(catalogueText(1), '"(Test\w+/\w+)"');
            testCase.verifyNotEmpty(listed, ...
                ['The catalogue names no test at all. An empty allow-list is ', ...
                'not wrong, but it is never what an edit intended.']);

            for k = 1:numel(listed)
                part = split(listed(k), "/");
                classFile = fullfile(testCase.toolboxRoot(), 'tests', part(1) + ".m");
                testCase.assertTrue(isfile(classFile), ...
                    "The allow-list names class " + part(1) + ...
                    ", which is not in the test folder.");
                testCase.verifyTrue(contains(string(fileread(classFile)), ...
                    "function " + part(2) + "("), ...
                    "The allow-list names " + listed(k) + ", which no longer " + ...
                    "exists. Update intendedFilterCatalogue in runTestSuite.");
            end
        end

        function runTestSuite_contract_aNamedCapabilityIsOneTheTestProbes(testCase)
            % CONDITIONAL SKIP ROWS PUT A SECOND STATEMENT OF THE SAME FACT IN TWO FILES, AND
            % THIS IS THE CHECK THAT KEEPS THEM EQUAL. A conditional row in
            % intendedFilterCatalogue excuses a skip only while the symbol it
            % names is absent, and the symbol is the one the test's own
            % assumeTrue probes. Change the entry point a test probes - swap
            % cspice_spkezr for cspice_spkgeo, say - and the catalogue would
            % go on answering about a symbol nobody asks for: absent on every
            % machine, so the row would excuse the skip FOREVER, including on
            % the one machine where the test could have run. That is the exact
            % failure those rows were written to prevent, arriving through the back
            % door of an unrelated edit.
            %
            % Static for the same reason as the staleness check beside it:
            % what is asserted is a spelling, and building the suite here
            % would re-run every constructor to learn it.
            runnerText = string(fileread(which('referenceSystem.runTestSuite')));
            catalogueText = extractBetween(runnerText, ...
                "function catalogue = intendedFilterCatalogue()", "reason = [");
            testCase.assertNotEmpty(catalogueText, ...
                ['The intentional-skip catalogue was not found in ', ...
                'runTestSuite; this test is stale, not the list.']);

            listed = TestDispatch.capturedNames(catalogueText(1), '"(Test\w+/\w+)"');
            symbol = TestDispatch.capturedNames(catalogueText(1), '"(cspice_\w+)"');
            if isempty(symbol)
                return    % no conditional row; nothing to hold to anything.
            end

            % Every symbol the catalogue names must be probed by at least one
            % of the classes it lists. The pairing is deliberately NOT checked
            % row by row: the catalogue's own comment records which helper
            % serves which test, and asserting the mapping here would be a
            % third copy of it.
            probed = strings(0, 1);
            for k = 1:numel(listed)
                part = split(listed(k), "/");
                classFile = fullfile(testCase.toolboxRoot(), 'tests', part(1) + ".m");
                if isfile(classFile)
                    found = regexp(string(fileread(classFile)), ...
                        'cspice_\w+', 'match');
                    probed = [probed; unique(string(found(:)))]; %#ok<AGROW>
                end
            end
            probed = unique(probed);

            for k = 1:numel(symbol)
                testCase.verifyTrue(any(probed == symbol(k)), ...
                    "The allow-list makes a skip conditional on " + ...
                    symbol(k) + ", which no listed test class probes. A " + ...
                    "symbol nobody asks for is absent everywhere, so the " + ...
                    "row would excuse its test on every machine.");
            end
        end

        function setup_referenceSystem_contract_configuresAndReportsThePath(testCase)
            % Setup is the documented way in, so it is tested like
            % any other entry point. The path is restored afterwards, because a
            % test that leaves the session changed is a defect of its own.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));

            status = setup_referenceSystem(TestDispatch.setupOptionsForTesting{:});

            testCase.verifyClass(status, 'struct');
            testCase.verifySize(status, [1 1]);
            testCase.verifyEqual(sort(string(fieldnames(status))), ...
                sort(["toolboxRoot"; "version"; "matlabRelease"; "pathAdded"; ...
                "pathSaved"; "removedFromPath"; "unlistedFiles"; ...
                "dataPool"; "eopSources"; "kernels"; "toolkit"; "data"; ...
                "mex"; ...
                "leapSecondsSummary"; "documentation"; "build"; "ready"]));
            testCase.verifyEmpty(status.unlistedFiles, ...
                "Files left in the package by an older version: " + ...
                TestDispatch.describeList(status.unlistedFiles));
            testCase.verifyTrue(status.ready);
            testCase.verifyFalse(status.pathSaved, ...
                ['Setup saved the path although Save=false was passed. Since ', ...
                'rev. 1.204 saving is the DEFAULT, so this assertion now ', ...
                'guards the opt-out rather than the default.']);
            testCase.verifyEqual(status.toolboxRoot, string(testCase.toolboxRoot()));
            testCase.verifyEqual(status.version, ...
                referenceSystem.toolboxVersion().version);
        end

        function dataPool_contract_refusesWithoutAPoolAndWritesNothing(testCase)
            % WITHOUT A NAMED POOL THERE IS NO ANSWER, AND THE TOOLBOX FOLDER
            % IS NOT ONE. The refusal must name DATAPOOL and the DataPool
            % argument, and must leave the toolbox's data/ exactly as it was.
            % 9.0: the positional forms dataPool(folder) and dataPool("reset"),
            % which stored and discarded the shared preference, are gone and
            % fail as MATLAB's own "too many inputs".
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            committed = fullfile(testCase.toolboxRoot(), 'data');
            before = TestDispatch.folderListing(committed);

            testCase.verifyError(@() referenceSystem.dataPool(), ...
                'referenceSystem:dataPool:noDataPool', ...
                'A query without any pool named must refuse.');
            try
                referenceSystem.dataPool();
            catch failure
                testCase.verifySubstring(string(failure.message), "DATAPOOL", ...
                    'The refusal must name the variable that names the pool.');
                testCase.verifySubstring(string(failure.message), "DataPool", ...
                    'The refusal must name the argument that names the pool.');
            end

            % 10.0: the options come through the common options engine, which
            % refuses a lone argument as no name-value pair (rev. 1.285).
            testCase.verifyError(@() referenceSystem.dataPool("reset"), ...
                'referenceSystem:options:badCall', 'dataPool("reset") is gone in 9.0.');
            testCase.verifyError(@() referenceSystem.dataPool(string(tempdir)), ...
                'referenceSystem:options:badCall', 'dataPool(folder) is gone in 9.0.');
            testCase.verifyEqual(TestDispatch.folderListing(committed), before, ...
                'The refusal wrote into the toolbox data/ folder.');
        end

        function dataPool_contract_resolvesInTheContractOrder(testCase)
            % DataPool > DATAPOOL, the order of docs/DATA_POOL.md section 1
            % (revised 2026-12-11), and NOTHING ELSE: the shared preference
            % astrobayer/dataPool, the third rule through 8.x, is not read.
            % Built up from the bottom so every step shows a rule overriding
            % the one below it, and a blank variable is shown to count as
            % unset. The product folders are read from location and must sit
            % directly under the root with the case-exact names; they are NOT
            % created by a query.
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            base = string(tempname());
            cleanupFolder = onCleanup(@() TestDispatch.removeIfPresent(base));
            folder = base + filesep + ["argument", "datapool", "shared"];
            for k = 1:numel(folder)
                mkdir(folder(k));
            end

            setenv('DATAPOOL', '   ');
            setpref('astrobayer', 'dataPool', char(folder(3)));
            testCase.verifyError(@() referenceSystem.dataPool(), ...
                'referenceSystem:dataPool:noDataPool', ...
                ['A blank DATAPOOL counts as unset, and the stored preference ', ...
                'is not a rule any more (9.0).']);

            setenv('DATAPOOL', char(folder(2)));
            [root, location] = testCase.verifyWarningFree( ...
                @() referenceSystem.dataPool());
            testCase.verifyEqual(location.source, "DATAPOOL");
            testCase.verifyEqual(root, location.root);
            testCase.verifyTrue(endsWith(location.root, "datapool"), location.root);

            [~, location] = referenceSystem.dataPool(DataPool = folder(1));
            testCase.verifyEqual(location.source, "argument");
            testCase.verifyTrue(endsWith(location.root, "argument"), location.root);
            testCase.verifyEqual(string(getpref('astrobayer', 'dataPool')), ...
                folder(3), 'dataPool must neither write nor remove a preference.');

            testCase.verifyEqual(location.SPICE, ...
                string(fullfile(location.root, 'SPICE')));
            testCase.verifyEqual(location.EOP, string(fullfile(location.root, 'EOP')));
            testCase.verifyFalse(isfolder(location.SPICE) || isfolder(location.EOP), ...
                'A query must not create the product folders; the writer does.');
        end

        function dataPool_contract_storesAndCreatesNothing(testCase)
            % 9.0, docs/DATA_POOL.md section 1. A root that does not exist is
            % REFUSED, not created - through 8.x it was made on query - and a
            % RELATIVE root is refused, not resolved against the current
            % folder, as argument and as DATAPOOL. Nothing is stored. "." and
            % ".." of an absolute root are folded away.
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            base = string(tempname());
            cleanupFolder = onCleanup(@() TestDispatch.removeIfPresent(base));
            mkdir(fullfile(base, "pool"));
            absent = base + filesep + "absent";

            testCase.verifyError(@() referenceSystem.dataPool(DataPool = absent), ...
                'referenceSystem:dataPool:noSuchFolder');
            setenv('DATAPOOL', char(absent));
            testCase.verifyError(@() referenceSystem.dataPool(), ...
                'referenceSystem:dataPool:noSuchFolder');
            testCase.verifyFalse(isfolder(absent), ...
                'A query created the folder it was pointed at.');

            previousFolder = pwd;
            restoreFolder = onCleanup(@() cd(previousFolder));
            cd(base);
            testCase.verifyError(@() referenceSystem.dataPool(DataPool = "pool"), ...
                'referenceSystem:dataPool:pathNotAbsolute', ...
                'A relative root that exists below the current folder was accepted.');
            setenv('DATAPOOL', 'pool');
            testCase.verifyError(@() referenceSystem.dataPool(), ...
                'referenceSystem:dataPool:pathNotAbsolute');

            wanted = referenceSystem.dataPool(DataPool = fullfile(base, "pool"));
            folded = referenceSystem.dataPool(DataPool = ...
                fullfile(base, ".", "pool", "..", "pool"));
            testCase.verifyEqual(folded, wanted, '"." and ".." must be folded away.');
            testCase.verifyFalse(ispref('astrobayer', 'dataPool'), ...
                'dataPool stored a preference.');
        end

        function dataPool_contract_retiredSourcesAreIgnored(testCase)
            % Neither the shared preference astrobayer/dataPool (a rule
            % through 8.x), nor the retired referenceSystem/dataFolder, nor
            % READING_DATA_POOL names a pool: with all three set the query
            % refuses with noDataPool, touches none of them and creates no
            % folder.
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            base = string(tempname());
            cleanupFolder = onCleanup(@() TestDispatch.removeIfPresent(base));
            setpref('astrobayer', 'dataPool', char(base + filesep + "shared"));
            setpref('referenceSystem', 'dataFolder', char(base + filesep + "retired"));
            setenv('READING_DATA_POOL', char(base + filesep + "reading"));

            testCase.verifyError(@() referenceSystem.dataPool(), ...
                'referenceSystem:dataPool:noDataPool');
            testCase.verifyTrue(ispref('astrobayer', 'dataPool') && ...
                ispref('referenceSystem', 'dataFolder'), ...
                'dataPool must not touch a leftover preference.');
            testCase.verifyFalse(isfolder(base), ...
                'A retired source must not be created as a pool.');
        end

        function dataPool_contract_isTheOneAuthorityDownloadDataResolves(testCase)
            % ONE AUTHORITY FOR THE DATA LAYOUT. The two downloaders each
            % once composed data/ from their own mfilename, so the toolbox held
            % two answers to one question. Their successor must write where
            % dataPool says: each file lands in location.<Product>, proved
            % here BEHAVIOURALLY through an injected Downloader into a scratch
            % pool, which the injected Downloader makes possible without the network. The static
            % half refuses a folder name composed in the source.
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            pool = string(tempname());
            cleanupPool = onCleanup(@() TestDispatch.removeIfPresent(pool));
            mkdir(pool);

            manifest = referenceSystem.downloadData("EOP", DataPool = pool, ...
                Verbose = false, Downloader = @TestDispatch.writeFake);
            [~, location] = referenceSystem.dataPool(DataPool = pool);
            testCase.verifyEqual(manifest.Path, ...
                string(fullfile(location.EOP, manifest.File)), ...
                'downloadData wrote somewhere dataPool did not name.');
            testCase.verifyTrue(all(isfile(manifest.Path)));

            source = string(fileread(which("referenceSystem.downloadData")));
            testCase.verifyTrue(contains(source, "referenceSystem.dataPool("), ...
                'downloadData no longer resolves the pool through dataPool.');
            testCase.verifyEmpty(regexp(source, ...
                'fullfile\([^)\n]*["''](SPICE|EOP|data)["'']', 'match'), ...
                'downloadData composes a product folder of its own (D133).');
            testCase.verifyFalse(contains(source, "mfilename"), ...
                'downloadData composes a path from its own location (D119).');
        end

        function dataPool_contract_refusesAPathThatIsAnExistingFile(testCase)
            % A PATH THAT IS ALREADY A FILE IS REFUSED RATHER THAN WORKED
            % AROUND, with its own identifier and not as "no such folder".
            restorePreference = TestDispatch.isolatedFromThePool();  %#ok<NASGU>

            occupied = [tempname() '.txt'];
            fileId = fopen(occupied, 'w');
            testCase.assertNotEqual(fileId, -1, 'Could not create the probe file.');
            fclose(fileId);
            cleanupFile = onCleanup(@() delete(occupied));

            testCase.verifyError(@() referenceSystem.dataPool(DataPool = occupied), ...
                'referenceSystem:dataPool:pathIsAFile', ...
                'A file was accepted as a data folder.');
        end

        function dataPool_contract_isTheOnlyReaderOfTheEnvironment(testCase)
            % 9.0, docs/DATA_POOL.md section 1: NO FUNCTION LOOKS A DATA FOLDER
            % UP. Read on the source text of every package file: getenv,
            % getpref, ispref, setpref and setenv appear in code lines of
            % dataPool alone (getenv("DATAPOOL")), and dataPool reads no
            % preference.
            folder = fullfile(testCase.toolboxRoot(), '+referenceSystem');
            file = dir(fullfile(folder, '**', '*.m'));
            testCase.assertNotEmpty(file);
            for k = 1:numel(file)
                line = splitlines(string(fileread(fullfile(file(k).folder, file(k).name))));
                code = line(~startsWith(strtrim(line), "%"));
                hit = code(~cellfun(@isempty, regexp(cellstr(code), ...
                    '\<(getenv|getpref|ispref|setpref|setenv)\>', 'once')));
                if file(k).name == "dataPool.m"
                    testCase.verifyTrue(any(contains(hit, 'getenv("DATAPOOL")')), ...
                        'dataPool must read DATAPOOL.');
                    testCase.verifyFalse(any(contains(hit, "pref")), ...
                        'dataPool must read no preference (9.0).');
                    continue
                end
                testCase.verifyEmpty(hit, string(file(k).name) + ...
                    " reads the environment or a preference: " + strjoin(strtrim(hit), " | "));
            end
        end

        function downloadData_contract_requiresTheFolderAndLooksNothingUp(testCase)
            % 9.0: THE FOLDER TO FILL IS THE CALLER'S. Without DataPool the
            % call refuses with dataPoolRequired although DATAPOOL and the
            % preference both name an existing folder; a relative or absent
            % folder is refused by dataPool. The injected Downloader raises if
            % it is reached, and nothing is written anywhere.
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            committed = fullfile(testCase.toolboxRoot(), 'data');
            before = TestDispatch.folderListing(committed);
            pool = string(tempname());
            cleanupPool = onCleanup(@() TestDispatch.removeIfPresent(pool));
            mkdir(pool);
            setenv('DATAPOOL', char(pool));
            setpref('astrobayer', 'dataPool', char(pool));

            testCase.verifyError(@() referenceSystem.downloadData("EOP", ...
                Verbose = false, Downloader = @TestDispatch.refuseDownload), ...
                'referenceSystem:downloadData:dataPoolRequired');
            testCase.verifyError(@() referenceSystem.downloadData("EOP", ...
                DataPool = "relativePool", Verbose = false, ...
                Downloader = @TestDispatch.refuseDownload), ...
                'referenceSystem:dataPool:pathNotAbsolute');
            testCase.verifyError(@() referenceSystem.downloadData("EOP", ...
                DataPool = pool + filesep + "absent", Verbose = false, ...
                Downloader = @TestDispatch.refuseDownload), ...
                'referenceSystem:dataPool:noSuchFolder');
            testCase.verifyEqual(TestDispatch.folderListing(committed), before, ...
                'downloadData wrote into the toolbox data/ folder.');
            testCase.verifyEqual(TestDispatch.folderListing(pool), [".", ".."], ...
                'downloadData wrote into the folder DATAPOOL names.');
        end

        function dataCatalogue_contract_needsNoPoolAndNamesEveryPoolFolder(testCase)
            % THE CATALOGUE IS READ WITHOUT A POOL: setup prints it on a
            % machine that has none. Every product is a field of dataPool's
            % location, so no folder name is spelled in the catalogue.
            isolation = TestDispatch.isolatedFromThePool();  %#ok<NASGU>
            catalogue = referenceSystem.dataCatalogue();
            testCase.verifyClass(catalogue, 'table');
            testCase.verifyEqual(string(catalogue.Properties.VariableNames), ...
                ["Product", "Series", "File", "Url", "Set", "Span", "Default", ...
                "Bytes", "Sha256", "Licence", "Purpose", "Note"]);
            [~, location] = referenceSystem.dataPool(DataPool = string(tempdir));
            testCase.verifyTrue(all(isfield(location, cellstr(unique(catalogue.Product)))), ...
                'A catalogue product is not a folder dataPool spells.');
            testCase.verifyEqual(numel(unique(catalogue.File)), height(catalogue), ...
                'Two catalogue rows name the same file.');
            isKernel = catalogue.Product == "SPICE";
            testCase.verifyTrue(all(strlength(catalogue.Sha256(isKernel)) == 64), ...
                'Every kernel row carries a SHA-256.');
            testCase.verifyTrue(all(catalogue.Bytes(isKernel) > 0), ...
                'Every kernel row carries a measured size.');
        end

        function dataCatalogue_contract_everyFileKeepsItsUpstreamName(testCase)
            % docs/DATA_POOL.md section 2: FILES STAY AS DOWNLOADED.
            % A catalogue File that differs from the last path element of its
            % Url is a rename the user would have to make by hand after a
            % manual download - which is how EOP 20 C04 came to be read as
            % eopc04_20.1962-now while the IERS serves eopc04.1962-now. The
            % committed copy in data/ carries the same name, so the CI gate
            % reads the file a user downloads.
            catalogue = referenceSystem.dataCatalogue();
            upstream = regexprep(catalogue.Url, '^.*/', '');
            testCase.verifyEqual(catalogue.File, upstream, ...
                'A catalogue row renames its file after the download.');
            c04 = catalogue.File(catalogue.Series == "EOP 20 C04");
            testCase.verifyEqual(c04, "eopc04.1962-now", ...
                'EOP 20 C04 must be stored under its IERS name.');
            committed = fullfile(testCase.toolboxRoot(), 'data');
            testCase.verifyTrue(isfile(fullfile(committed, c04)), ...
                'The committed EOP 20 C04 copy is not under its IERS name.');
            testCase.verifyFalse(isfile(fullfile(committed, 'eopc04_20.1962-now')), ...
                'The committed EOP 20 C04 copy still carries the retired name.');
        end

        function setup_referenceSystem_contract_dataPoolIsInspectedNotCreatedOrStored(testCase)
            % 9.0, docs/DATA_POOL.md section 5: A NAMED DataPool IS INSPECTED
            % ONLY. A folder that does not exist is refused and not created
            % (through 8.x it was made), a relative one is refused, and an
            % existing one is reported absolute with its product folders
            % while nothing is written into it and no preference is stored.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            isolation = TestDispatch.isolatedFromThePool(); %#ok<NASGU>

            base = string(tempname());
            cleanupFolder = onCleanup(@() TestDispatch.removeIfPresent(base));
            wanted = fullfile(base, "rsData");

            testCase.verifyError(@() setup_referenceSystem( ...
                TestDispatch.setupOptionsForTesting{:}, 'Build', "never", ...
                'DataPool', wanted), 'referenceSystem:dataPool:noSuchFolder');
            testCase.verifyFalse(isfolder(wanted), ...
                "Setup created the DataPool it was given: " + wanted);
            testCase.verifyError(@() setup_referenceSystem( ...
                TestDispatch.setupOptionsForTesting{:}, 'Build', "never", ...
                'DataPool', "rsData"), 'referenceSystem:dataPool:pathNotAbsolute');

            mkdir(wanted);
            status = setup_referenceSystem(TestDispatch.setupOptionsForTesting{:}, ...
                'Build', "never", 'DataPool', wanted);

            % ABSOLUTE, AND COMPARED AFTER what() HAS SEEN BOTH SIDES. A
            % verbatim string comparison would fail on macOS, where tempname
            % returns /var/... and the resolved path is /private/var/...; the
            % assertion is about the folder, not about its spelling.
            resolved = what(char(wanted));
            testCase.assertNotEmpty(resolved, "The folder did not resolve: " + wanted);
            testCase.verifyEqual(status.dataPool.root, string(resolved(1).path));
            testCase.verifyEqual(status.dataPool.source, "argument");
            testCase.verifyEqual(status.dataPool.SPICE, ...
                string(fullfile(status.dataPool.root, 'SPICE')));
            testCase.verifyEqual(status.dataPool.EOP, ...
                string(fullfile(status.dataPool.root, 'EOP')));
            testCase.verifyTrue(all(startsWith(status.data.Path, status.dataPool.root)), ...
                'The data check must read the folder setup was given.');
            testCase.verifyFalse(ispref('astrobayer', 'dataPool'), ...
                'Setup stored a data location (the shared preference).');
            testCase.verifyEqual(TestDispatch.folderListing(wanted), [".", ".."], ...
                'Setup wrote into the DataPool it only inspects.');
        end

        function setup_referenceSystem_contract_omittedPoolLooksNothingUp(testCase)
            % 9.0: AN OMITTED DataPool IS NO DATA FOLDER, whatever the
            % machine has configured. With DATAPOOL and the shared preference
            % both naming existing folders, setup reports none: root "" ,
            % every file "missing" below "<data folder>", no kernel listed.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            isolation = TestDispatch.isolatedFromThePool(); %#ok<NASGU>

            base = string(tempname());
            cleanupFolder = onCleanup(@() TestDispatch.removeIfPresent(base));
            mkdir(fullfile(base, "fromEnvironment", "SPICE"));
            mkdir(fullfile(base, "fromPreference"));
            TestDispatch.writeBytes(fullfile(base, "fromEnvironment", "SPICE", ...
                "pck00011.tpc"), 7);
            setenv('DATAPOOL', char(fullfile(base, "fromEnvironment")));
            setpref('astrobayer', 'dataPool', char(fullfile(base, "fromPreference")));

            status = setup_referenceSystem(TestDispatch.setupOptionsForTesting{:}, ...
                'Build', "never");
            testCase.verifyEqual(status.dataPool.root, "", ...
                'Setup looked a data folder up; it must report none.');
            testCase.verifyEqual(status.dataPool.source, "");
            testCase.verifyEmpty(status.kernels, ...
                'Without DataPool no kernel can be reported as installed.');
            testCase.verifyTrue(all(status.data.State == "missing"));
            testCase.verifyTrue(all(startsWith(status.data.Folder, "<data folder>")), ...
                'Without DataPool every target folder is named below <data folder>.');
        end

        function setup_referenceSystem_contract_withoutADataPoolPrintsTheInstructions(testCase)
            % docs/DATA_POOL.md section 5, step 4: WITHOUT DataPool SETUP
            % PRINTS, FOR EVERY FILE, where it is published, its format and
            % the folder it goes in below <data folder>, and the downloadData
            % call with DataPool; it marks nothing [ok] or [missing], and
            % neither fails nor warns - nothing was assumed.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            isolation = TestDispatch.isolatedFromThePool(); %#ok<NASGU>

            printed = string(testCase.verifyWarningFree(@() evalc( ...
                'setup_referenceSystem(''Save'', false, ''Build'', "never")')));
            status = setup_referenceSystem(TestDispatch.setupOptionsForTesting{:}, ...
                'Build', "never");
            testCase.verifyTrue(status.ready);
            testCase.verifyTrue(contains(printed, ...
                "<data folder> is any folder of your choice"), printed);
            catalogue = referenceSystem.dataCatalogue();
            testCase.verifyEqual(count(printed, "[file]"), sum(catalogue.Default), ...
                'Every default catalogue file must be listed.');
            testCase.verifyFalse(contains(printed, ["[ok]", "[missing]"]), ...
                'Without DataPool nothing can be marked present or missing.');
            testCase.verifyEqual(count(printed, "            format  "), ...
                sum(catalogue.Default), 'Every file must name its format.');
            testCase.verifyTrue(contains(printed, "from    https://"), printed);
            testCase.verifyTrue(contains(printed, ...
                "<data folder>" + filesep + "SPICE"), printed);
            testCase.verifyTrue(contains(printed, ...
                "referenceSystem.downloadData(") && ...
                contains(printed, "DataPool = ""<data folder>"")"), ...
                'The summary must name the one command that fetches the data, with DataPool.');
        end

        function setup_referenceSystem_contract_printsTheStateOfEachFileAndWritesNothing(testCase)
            % THE REPORT ON A NAMED DataPool: one line per catalogue file, [ok]
            % or [missing] (or [size differs]), the source, format and folder
            % of a missing one, and the downloadData call last. The pool is a scratch folder
            % holding one EOP series and one kernel of the catalogue's size and
            % one of another size; setup must report the three states and leave
            % the pool exactly as it found it.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            isolation = TestDispatch.isolatedFromThePool(); %#ok<NASGU>
            pool = string(tempname());
            cleanupPool = onCleanup(@() TestDispatch.removeIfPresent(pool));
            mkdir(fullfile(pool, "EOP"));
            mkdir(fullfile(pool, "SPICE"));
            catalogue = referenceSystem.dataCatalogue();
            gm = catalogue(catalogue.File == "gm_de440.tpc", :);
            TestDispatch.writeBytes(fullfile(pool, "EOP", "finals2000A.all"), 10);
            TestDispatch.writeBytes(fullfile(pool, "SPICE", gm.File), gm.Bytes);
            TestDispatch.writeBytes(fullfile(pool, "SPICE", "pck00011.tpc"), 7);
            before = [TestDispatch.folderListing(fullfile(pool, "EOP")), ...
                TestDispatch.folderListing(fullfile(pool, "SPICE"))];

            printed = string(evalc(sprintf(['setup_referenceSystem(''Save'', ', ...
                'false, ''Build'', "never", ''DataPool'', "%s")'], pool)));
            status = setup_referenceSystem(TestDispatch.setupOptionsForTesting{:}, ...
                'Build', "never", 'DataPool', pool);

            state = @(file) status.data.State(status.data.File == file);
            testCase.verifyEqual(state("finals2000A.all"), "present");
            testCase.verifyEqual(state("gm_de440.tpc"), "present");
            testCase.verifyEqual(state("pck00011.tpc"), "size differs");
            testCase.verifyEqual(state("de440s.bsp"), "missing");
            testCase.verifyTrue(contains(printed, ...
                "Report for the data folder " + status.dataPool.root), printed);
            testCase.verifyTrue(contains(printed, "[ok]      SPICE  gm_de440.tpc"), printed);
            testCase.verifyTrue(contains(printed, "[size differs] SPICE  pck00011.tpc"), printed);
            testCase.verifyTrue(contains(printed, "[missing] SPICE  de440s.bsp"), printed);
            testCase.verifyTrue(contains(printed, ...
                "to      " + status.dataPool.SPICE + filesep), printed);
            missing = status.data.State ~= "present";
            testCase.verifyTrue(contains(printed, sprintf( ...
                'fetch the %d file(s)', sum(missing))), printed);
            testCase.verifyTrue(contains(printed, ...
                "DataPool = """ + status.dataPool.root + """)"), ...
                'The downloadData call must carry the folder it fills.');
            after = [TestDispatch.folderListing(fullfile(pool, "EOP")), ...
                TestDispatch.folderListing(fullfile(pool, "SPICE"))];
            testCase.verifyEqual(after, before, 'Setup changed the data pool.');
        end

        function setup_referenceSystem_contract_removedDownloadOptionsNameTheirReplacement(testCase)
            % EACH DOWNLOAD OPTION OF 3.x IS REFUSED WITH ITS FIX, and
            % so is MovePool, gone in 5.0 with the old folder. A
            % script written for 3.x must fail at once and say where the
            % option went, not with MATLAB's generic "invalid name" and not by
            % being silently ignored. Refused before the path is touched.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            removed = {'Fetch', "none"; 'KernelSet', "all"; 'KernelSpan', "both"; ...
                'TestData', false; 'Downloader', @TestDispatch.refuseDownload; ...
                'TestDataSources', "x.json"; 'MovePool', true};
            for k = 1:size(removed, 1)
                try
                    setup_referenceSystem(TestDispatch.setupOptionsForTesting{:}, ...
                        removed{k, 1}, removed{k, 2});
                    testCase.verifyFail(removed{k, 1} + " was accepted.");
                catch failure
                    testCase.verifyEqual(string(failure.identifier), ...
                        "referenceSystem:setup_referenceSystem:optionRemoved", removed{k, 1});
                    testCase.verifyTrue(contains(failure.message, removed{k, 1}) && ...
                        contains(failure.message, ["downloadData", "dataCatalogue", ...
                        "<pool>/SPICE"]), failure.message);
                end
            end
        end

        function setup_referenceSystem_contract_dataFolderOptionIsRemoved(testCase)
            % 7.0.0. DataFolder, the older name of DataPool, is gone; one
            % option has one name. Passing it is refused with optionRemoved,
            % naming DataPool (which since 9.0 stores nothing), before the
            % path is touched.
            % Fails on 6.x, which accepted DataFolder as a synonym.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            isolation = TestDispatch.isolatedFromThePool(); %#ok<NASGU>
            failure = MException.empty;
            try
                setup_referenceSystem(TestDispatch.setupOptionsForTesting{:}, ...
                    'Build', "never", 'DataFolder', string(tempname()));
            catch caught
                failure = caught;
            end
            testCase.assertNotEmpty(failure, 'DataFolder was accepted.');
            testCase.verifyEqual(string(failure.identifier), ...
                "referenceSystem:setup_referenceSystem:optionRemoved");
            testCase.verifyTrue(contains(failure.message, "DataPool") && ...
                contains(failure.message, "stores nothing"), failure.message);
        end

        function setup_referenceSystem_contract_dataPoolRefusesAnExistingFile(testCase)
            % A PATH THAT IS ALREADY A FILE FAILS EARLY OR IT FAILS LATE. Late
            % means inside a transfer, reported as whichever download happened
            % to go first, and the caller reads about a kernel when the defect
            % is in their argument. Asserted on the identifier, not the text.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));

            wanted = string(tempname()) + ".txt";
            fileId = fopen(wanted, 'w');
            testCase.assertNotEqual(fileId, -1, "Could not create " + wanted);
            fclose(fileId);
            cleanupFile = onCleanup(@() delete(wanted));

            testCase.verifyError(@() setup_referenceSystem( ...
                TestDispatch.setupOptionsForTesting{:}, 'DataPool', wanted), ...
                'referenceSystem:dataPool:pathIsAFile');
        end

        function setup_referenceSystem_contract_removesThePackageFolderFromPath(testCase)
            % THIS TEST ASSERTS A WARNING, SO IT CONSUMES IT. The report lists
            % warnings nobody claimed, and an asserted warning is claimed.
            % Registered as a cleanup so it fires on pass, on failure and on a
            % filtered assumption alike. See WarningRecordingPlugin.
            consumeWarning = onCleanup(@() lastwarn('', ''));
            % The package folder on the path is the misconfiguration setup exists to undo,
            % so the repair is asserted rather than assumed.
            originalPath = path();
            restorePath = onCleanup(@() path(originalPath));
            previousWarning = warning('off', 'all');
            restoreWarning = onCleanup(@() warning(previousWarning));
            packageFolder = fullfile(testCase.toolboxRoot(), '+referenceSystem');
            addpath(packageFolder);

            % Releases from R2024b on refuse a namespace folder on the path and
            % the supported floor is R2026a, so this can no longer run
            % on any supported release. Kept: see intendedFilterCatalogue.
            % only warn, so the misconfiguration cannot be created and the repair
            % cannot be exercised. That is a filtered test, not a passing one.
            isOnPath = any(TestDispatch.normalizePath(split(string(path()), pathsep)) == ...
                TestDispatch.normalizePath(packageFolder));
            testCase.assumeTrue(isOnPath, ...
                ['This MATLAB release refuses namespace folders on the path, so ', ...
                'the section C.5 rule 1 misconfiguration cannot be created here.']);

            status = testCase.verifyWarning(@() setup_referenceSystem( ...
                TestDispatch.setupOptionsForTesting{:}), ...
                'referenceSystem:setup_referenceSystem:packageFolderRemoved');

            testCase.verifyTrue(any(TestDispatch.normalizePath( ...
                status.removedFromPath) == TestDispatch.normalizePath(packageFolder)));
            testCase.verifyFalse(any(TestDispatch.normalizePath( ...
                split(string(path()), pathsep)) == TestDispatch.normalizePath(packageFolder)));
        end

        function buildMex_contract_aLockedOutputIsNotBlamedOnOpenMp(testCase)
            % One rebuild failed with ld's "cannot open output file ...
            % Permission denied" because the previous gateway was still mapped.
            % buildMex then RETRIED WITHOUT THE OPENMP FLAGS and, had that
            % retry succeeded, would have shipped a serial binary with a file
            % lock recorded in buildReport.openMpFallback - a wrong answer
            % blamed on a compiler flag, which is an earlier defect in a
            % new costume.
            %
            % A static check, and deliberately so: the classifier is a local
            % function of buildMex and there is no honest way to reach it from
            % here, while creating a genuinely locked file to drive the real
            % path would need a mapped DLL and would be flaky. What can be
            % checked exactly is the ORDER, which is the whole property: the
            % catch must classify before it attributes.
            source = string(fileread(which('referenceSystem.buildMex')));

            testCase.verifyTrue(contains(source, ...
                "referenceSystem:buildMex:outputFileLocked"), ...
                'The locked-output identifier must exist.');

            catchBlock = extractBetween(source, "catch cause", ...
                "fallbackReason = ""the probe accepted");
            testCase.verifyNotEmpty(catchBlock, ...
                'The OpenMP catch block was not found; this test is stale.');
            testCase.verifyTrue(contains(catchBlock(1), "localIsLockedOutput"), ...
                ['The OpenMP catch must classify a locked output BEFORE it ', ...
                'records an OpenMP fallback reason.']);
        end

        function buildMex_contract_gccBuildsForbidFloatingPointContraction(testCase)
            % 9.1.2. The first run of the suite on Linux (GitHub
            % ubuntu-latest, R2026a, referenceSystem CI run 49210346037,
            % 2026-12-14) failed fundamentalArguments_reference_
            % agreesWithPortedFundarg: l in 217 and F in 62 of 799 epochs, by
            % up to 5.8e-13 rad against 1e-15. Reproduced without MATLAB with
            % gcc 13.3 on mex/sofa and the committed fixture: -O2 gives 0
            % epochs over the tolerance, -O2 -mfma exactly 217 and 62, and
            % -O2 -mfma -ffp-contract=off 0 again. GCC fuses a multiply and
            % an add into one FMA instruction wherever the target has one, so
            % the build forbids it.
            %
            % THE BEHAVIOUR IS HELD BY THAT TEST, on every platform the suite
            % runs on: it compares SOFA's arguments bit for bit with a fixture
            % written on another platform. This one is the static half, for
            % the reason given in the test above - the flags are assembled in
            % local functions of buildMex. What can be checked exactly is that
            % NO compile call is left without the flag: the OpenMP build and
            % the serial fallback both pass through localWithCFlag.
            source = string(fileread(which('referenceSystem.buildMex')));

            testCase.verifyTrue(contains(source, ...
                "flag = ""-ffp-contract=off"";"), ...
                'localContractionFlag must return -ffp-contract=off for GCC.');
            testCase.verifyEqual(count(source, ...
                "localWithCFlag(variant.flag, contractionFlag)"), 1, ...
                'The OpenMP build must carry the contraction flag.');
            testCase.verifyEqual(count(source, ...
                "localWithCFlag({}, contractionFlag)"), 1, ...
                'The serial fallback build must carry the contraction flag.');
            testCase.verifyFalse(contains(source, ...
                "localCompile(baseArgument)"), ...
                'A compile call without the contraction flag is back.');
            testCase.verifyFalse(contains(source, ...
                "localCompile([variant.flag, baseArgument])"), ...
                'The OpenMP compile call lost the contraction flag.');
            testCase.verifyEqual(count(source, "localCompile(["), 2, ...
                ['buildMex compiles the gateway in exactly two places; a ', ...
                'third one must be given the contraction flag and this ', ...
                'test updated.']);
        end

        function buildMex_contract_theSourcesNeedNoOpenMpNewerThanVersionTwo(testCase)
            % 9.1.2. In the first run on GitHub's windows-latest image the
            % gateway built by Microsoft Visual C++ 2026 reported "OpenMP:
            % no", and mexThreads_precision_theThreadCountDoesNotChangeABit
            % was filtered. MEASURED CAUSE (referenceSystem CI run
            % 49214286901): mex/rsCore.c carried reduction(min:...) and
            % reduction(max:...), which are OpenMP 3.1. The classic /openmp of
            % Visual C++ is OpenMP 2.0, and /openmp:llvm stopped on that very
            % pragma with an internal compiler error (C1001), so buildMex
            % fell back to the serial build. rsDeltaAt now finds its two
            % worst status codes by a serial pass after the parallel loop.
            %
            % A static check over every C source the gateway is built from
            % except the unmodified SOFA release: a clause Visual C++ cannot
            % build must not come back unnoticed on a machine that builds
            % with GCC, where it compiles and the loss shows only elsewhere.
            % The list is the OpenMP 3.0 to 5.x vocabulary a numerical loop
            % is likely to reach for; it is not the whole standard.
            toolboxRoot = testCase.toolboxRoot();
            entry = [dir(fullfile(toolboxRoot, 'mex', '*.c')); ...
                dir(fullfile(toolboxRoot, 'mex', '*.h')); ...
                dir(fullfile(toolboxRoot, 'mex', 'iers', '*.c'))];
            testCase.assertNotEmpty(entry, ...
                'No C source found under mex/; this test is stale.');

            tooNew = ["reduction(min", "reduction(max", "collapse(", ...
                "omp simd", "omp task", "omp declare", "omp atomic read", ...
                "omp atomic write", "omp atomic update", "omp cancel", ...
                "schedule(auto"];
            pragmaCount = 0;
            for k = 1:numel(entry)
                source = string(fileread(fullfile(entry(k).folder, ...
                    entry(k).name)));
                % A pragma may continue over several lines (a backslash,
                % char(92), before the line break); join them first.
                source = replace(source, char([92 13 10]), " ");
                source = replace(source, char([92 10]), " ");
                line = splitlines(source);
                pragma = line(contains(line, "#pragma omp"));
                pragmaCount = pragmaCount + numel(pragma);
                for j = 1:numel(pragma)
                    compact = replace(pragma(j), " ", "");
                    for t = 1:numel(tooNew)
                        testCase.verifyFalse(contains(compact, ...
                            replace(tooNew(t), " ", "")), sprintf( ...
                            ['%s uses "%s", which is newer than OpenMP 2.0 ', ...
                            'and does not build with Microsoft Visual C++: %s'], ...
                            entry(k).name, tooNew(t), strtrim(pragma(j))));
                    end
                end
            end
            testCase.verifyGreaterThan(pragmaCount, 0, ...
                ['No OpenMP pragma was found in mex/; the sources moved or ', ...
                'this test no longer reads them.']);
        end

        function setup_referenceSystem_contract_rebuildDecisionDoesNotLoadTheGateway(testCase)
            % Setup decided whether to rebuild by reading mexInfo().built, and
            % mexInfo answers by calling the gateway. MEASURED on R2026a with
            % MinGW64: one mexGateway('info') call maps the DLL, "clear mex"
            % then empties inmem but the file stays unwritable, and the build
            % setup requested next failed with outputFileLocked - in a fresh
            % MATLAB as well, since setup did the loading itself.
            %
            % A static check, for the reason given in the buildMex test above:
            % the behaviour needs a relink, which this session cannot do while
            % the suite itself holds the gateway. What can be checked exactly
            % is that the decision function never names anything that loads it.
            source = string(fileread(which('setup_referenceSystem')));
            decision = extractBetween(source, ...
                "function [needed, reason] = mexRebuildNeeded", ...
                "function state = documentationState");
            testCase.verifyNotEmpty(decision, ...
                'mexRebuildNeeded was not found; this test is stale.');
            code = regexprep(decision(1), '(?m)^\s*%.*$', '');
            testCase.verifyFalse(contains(code, "mexInfo") || ...
                contains(code, "mexGateway("), ...
                ['mexRebuildNeeded must not call mexInfo or the gateway: ', ...
                'loading the binary locks the file the build must overwrite.']);
        end

        function runTest_referenceSystem_contract_refusesBeforeItRunsAndLeavesNoTrace(testCase)
            % THE ONE TEST ENTRY POINT (9.0) cannot run the suite from inside
            % the suite, so it is stopped before the run by arguments it
            % refuses: an unknown tier (the tiers are "fast" and "deep";
            % "realdata" and "speed" of the 8.x gate are gone) and a DataPool
            % that is relative or absent. After each refusal the path and
            % DATAPOOL are as they were.
            isolation = TestDispatch.isolatedFromThePool(); %#ok<NASGU>
            setenv('DATAPOOL', 'kept as it is');
            before = path();
            absent = fullfile(tempname(), "absent");

            testCase.verifyError(@() runTest_referenceSystem("realdata"), ...
                'MATLAB:validators:mustBeMember');
            testCase.verifyError(@() runTest_referenceSystem("deep", ...
                DataPool = "relativePool"), ...
                'referenceSystem:runTest_referenceSystem:pathNotAbsolute');
            testCase.verifyError(@() runTest_referenceSystem("deep", ...
                DataPool = absent), ...
                'referenceSystem:runTest_referenceSystem:noSuchFolder');

            testCase.verifyEqual(path(), before, 'A refusal changed the path.');
            testCase.verifyEqual(string(getenv('DATAPOOL')), "kept as it is", ...
                'A refusal changed DATAPOOL.');
            testCase.verifyFalse(isfolder(absent), 'A refusal created the folder.');
        end

        function teardownReferenceSystem_contract_reportsWhatStillHoldsTheFolder(testCase)
            % The point of the function is step 5, not steps 1 to 4: it must
            % MEASURE whether the folder is still held rather than infer it
            % from having run without error. This test asserts
            % that the measurement is reported, not what it says, because what
            % it says is a property of the machine and not of the code.
            previousFolder = pwd;
            previousPath = path();
            restore = onCleanup(@() TestDispatch.restoreEnvironment( ...
                previousFolder, previousPath));

            status = referenceSystem.teardownReferenceSystem();

            % The report file of this very run lives under the toolbox root, so
            % this call reliably exercises the case that broke an early run: a file
            % open inside the tree must be REPORTED and must still be open.
            testCase.verifyClass(status.filesOpenInTree, 'string');
            testCase.verifySize(status.filesOpenInTree, ...
                [numel(status.filesOpenInTree), 1], 'filesOpenInTree is Nx1.');
            for name = reshape(status.filesOpenInTree, 1, [])
                stillOpen = TestDispatch.openFileIds();
                testCase.verifyNotEmpty(stillOpen, ...
                    'A reported file must not have been closed.');
                testCase.verifyTrue(any(arrayfun(@(id) ...
                    strcmp(fopen(id), name), stillOpen)), ...
                    "teardownReferenceSystem closed a file it did not open: " ...
                    + name);
            end

            testCase.verifyClass(status.mexStillLoaded, 'logical');
            testCase.verifyClass(status.folderIsHeld, 'logical');
            testCase.verifyClass(status.heldBy, 'string');
            testCase.verifyTrue(status.folderIsHeld == ...
                (strlength(status.heldBy) > 0 && status.folderIsHeld), ...
                'A held folder must always be explained.');
            if status.folderIsHeld
                testCase.verifyGreaterThan(strlength(status.heldBy), 0, ...
                    'folderIsHeld true with no explanation is useless.');
            end
        end

        function teardownReferenceSystem_contract_removesTheRootFromThePath(testCase)
            root = string(fileparts(fileparts(which( ...
                'referenceSystem.teardownReferenceSystem'))));
            previousFolder = pwd;
            previousPath = path();
            restore = onCleanup(@() TestDispatch.restoreEnvironment( ...
                previousFolder, previousPath));

            status = referenceSystem.teardownReferenceSystem();

            onPath = any(strcmp(split(string(path()), pathsep), root));
            testCase.verifyFalse(onPath, ...
                'The toolbox root must not remain on the path.');
            testCase.verifySize(status.removedFromPath, ...
                [numel(status.removedFromPath), 1], 'removedFromPath is Nx1.');
            testCase.verifyFalse(status.pathSaved, ...
                'savepath must not be called unless Save was asked for.');
            % 7.0.0: the folder it was called from is reported, so a caller
            % whose folder was left can return to it.
            testCase.verifyEqual(status.previousFolder, string(previousFolder));
        end

        function namespace_contract_siblingCallsAreQualified(testCase)
            % Measured MATLAB behaviour: a namespace folder is
            % never on the MATLAB path, so an unqualified name inside a package
            % function resolves against the path and against its own file only.
            % A sibling must therefore be called as referenceSystem.<name>, from
            % the main function and from local functions alike. The symptom is a
            % runtime "Unrecognized function" on whichever path first reaches the
            % call, which a green suite need not reach — hence a static scan.
            exportedName = testCase.exportedNames();
            offence = strings(0, 1);

            for k = 1:numel(exportedName)
                offence = [offence; testCase.unqualifiedSiblingNames( ...
                    exportedName(k), exportedName)]; %#ok<AGROW>
            end

            testCase.verifyEmpty(offence, ...
                "Unqualified sibling references inside the package: " + ...
                TestDispatch.describeList(offence));
        end

        function leapSecondTable_contract_isTheOnlyTableInTheToolbox(testCase)
            % v1 carried three independent hardcoded leap-second
            % tables, all frozen at 2017-01-01 and free to diverge. Now
            % there is one, in mex/sofa/dat.c, and leapSecondTable is the only file
            % that reads it. The scan covers the package and the distribution
            % root - that is, every file a user's call can reach - and not the
            % test folder, because a test that installs a fictitious override
            % has to contain a table-shaped literal to do its job.
            leapPattern = '4[0-9]{4}\s*,?\s*(1[0-9]|2[0-9]|3[0-9])\s*;';
            candidateFile = [dir(fullfile(testCase.packageFolder(), '*.m')); ...
                dir(fullfile(testCase.toolboxRoot(), '*.m'))];
            offence = strings(0, 1);

            for k = 1:numel(candidateFile)
                fileName = string(candidateFile(k).name);
                if fileName == "leapSecondTable.m"
                    continue
                end
                code = TestDispatch.codeOnly(fileread(fullfile( ...
                    candidateFile(k).folder, fileName)));
                if ~isempty(regexp(code, leapPattern, 'once'))
                    offence(end+1, 1) = fileName; %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(offence, ...
                "Files outside leapSecondTable.m hold a leap-second table: " + ...
                TestDispatch.describeList(offence));
        end

        function leapSecondTable_contract_ownsTheGatewayDatCommand(testCase)
            % leapSecondTable is the single authority only
            % if it is the single caller: any other file reaching the gateway's
            % 'dat' command would bypass a session override and observe a
            % different table, which is the old three-tables defect in a new place.
            packageFile = dir(fullfile(testCase.packageFolder(), '*.m'));
            offence = strings(0, 1);

            for k = 1:numel(packageFile)
                fileName = string(packageFile(k).name);
                if fileName == "leapSecondTable.m"
                    continue
                end
                code = TestDispatch.codeOnly(fileread(fullfile( ...
                    packageFile(k).folder, fileName)));
                if contains(code, "mexGateway('dat'") || ...
                        contains(code, 'mexGateway("dat"')
                    offence(end+1, 1) = fileName; %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(offence, ...
                "Files other than leapSecondTable.m call the gateway 'dat' command: " + ...
                TestDispatch.describeList(offence));
        end

        function normalizeEpoch_contract_hasNoLeapSecondStubLeft(testCase)
            % The epoch type was first allowed to stub the leap-second query
            % behind a TODO while leapSecondTable did not exist yet; the stub
            % then had to go. A stub that survived would be a leap-second-blind
            % normaliser, an old v1 defect reintroduced, and it would not show
            % up as a failure anywhere else - hence a grep.
            %
            % THE GUARD MOVED WITH THE CODE IT GUARDS, AND IT CAUGHT THE MOVE.
            % The carry was moved into the package-private
            % carryEpoch so that normalizeEpoch and convertTimeScale reach ONE
            % implementation, and the leap-second consultation went with it -
            % so this grep, which read normalizeEpoch.m alone, stopped seeing
            % the authority and failed. The property it protects was never
            % broken: the behavioural evidence is independent and was green in
            % the same run.
            %
            % IT IS WIDENED RATHER THAN RELOCATED. Reading carryEpoch.m instead
            % of normalizeEpoch.m would restore the letter of the check and
            % lose half of it: normalizeEpoch could then stop delegating
            % altogether and nothing would notice. Both files are read, and the
            % DELEGATION ITSELF is asserted, so the guard now fails on three
            % distinct regressions instead of one - a stub in either file, and
            % a normaliser that no longer reaches the carry at all.
            normalizeCode = TestDispatch.codeOnly(fileread(fullfile( ...
                testCase.packageFolder(), 'normalizeEpoch.m')));
            carryFile = fullfile(testCase.packageFolder(), 'private', ...
                'carryEpoch.m');

            testCase.verifyFalse(contains(upper(normalizeCode), "TODO"), ...
                'normalizeEpoch still carries a TODO stub after P3.');

            testCase.assertTrue(isfile(carryFile), ...
                'The package-private carryEpoch is missing; D88 expects it.');
            carryCode = TestDispatch.codeOnly(fileread(carryFile));

            testCase.verifyFalse(contains(upper(carryCode), "TODO"), ...
                'carryEpoch carries a TODO stub in the leap-second carry.');
            testCase.verifyTrue(contains(carryCode, "referenceSystem.leapSecondTable"), ...
                'carryEpoch does not consult the leap-second authority.');
            testCase.verifyTrue(contains(normalizeCode, "carryEpoch(") || ...
                contains(normalizeCode, "referenceSystem.leapSecondTable"), ...
                ['normalizeEpoch neither consults the leap-second authority ', ...
                'nor delegates to carryEpoch, so it is leap-second blind.']);
        end

        function mexInfo_contract_reportsNotBuiltWithoutError(testCase)
            % mexInfo must answer before the gateway is built. Every field
            % keeps its class and size in both states.
            mexState = referenceSystem.mexInfo();

            testCase.verifyClass(mexState, 'struct');
            testCase.verifySize(mexState, [1 1]);
            testCase.verifyClass(mexState.built, 'logical');
            testCase.verifyClass(mexState.summary, 'string');
            testCase.verifyClass(mexState.leapSecondsSummary, 'string');
            % The field exists in BOTH states and is a string in
            % both, empty when no compiler can be interrogated - the same
            % contract every other field here keeps, and the reason this test
            % exists before the gateway is built rather than after.
            testCase.verifyClass(mexState.compiler, 'string');
            testCase.verifySize(mexState.compiler, [1 1]);
            testCase.verifyGreaterThan(strlength(mexState.summary), 0);
            testCase.verifyGreaterThan(strlength(mexState.leapSecondsSummary), 0);
            testCase.verifyTrue(endsWith(mexState.file, string(mexext())));
        end

        function mexThreads_contract_setsReportsAndRestoresTheCount(testCase)
            % 7.3.0. A set returns the count in force before it, so the
            % caller can restore it; mexInfo reads the same number; 0 returns
            % to the OpenMP default. The arguments block refuses what the
            % gateway would refuse, before the gateway is asked.
            state = referenceSystem.mexInfo();
            testCase.assumeTrue(state.built, 'Needs the MEX gateway.');
            restore = onCleanup(@() referenceSystem.mexThreads(0));

            referenceSystem.mexThreads(0);
            defaultCount = referenceSystem.mexThreads();
            testCase.verifyEqual(defaultCount, referenceSystem.mexInfo().threadCount);

            testCase.verifyEqual(referenceSystem.mexThreads(1), defaultCount);
            testCase.verifyEqual(referenceSystem.mexThreads(), 1);
            testCase.verifyEqual(referenceSystem.mexInfo().threadCount, 1);
            testCase.verifyEqual(referenceSystem.mexThreads(0), 1);
            testCase.verifyEqual(referenceSystem.mexThreads(), defaultCount);

            testCase.verifyError(@() referenceSystem.mexThreads(-1), ...
                'MATLAB:validators:mustBeNonnegative');
            testCase.verifyError(@() referenceSystem.mexThreads(1.5), ...
                'MATLAB:validators:mustBeInteger');
            testCase.verifyError(@() referenceSystem.mexThreads(NaN), ...
                'MATLAB:validators:mustBeInteger');
            testCase.verifyError(@() referenceSystem.mexThreads(4097), ...
                'MATLAB:validators:mustBeLessThanOrEqual');
            testCase.verifyEqual(referenceSystem.mexThreads(), defaultCount, ...
                'A refused request must leave the count as it was.');
        end

    end

    methods (Test, TestTags = {'contract', 'realdata'})

        function runTestSuite_contract_reportIsWrittenAndWellFormed(testCase)
            % Representative:
            % TestDispatch/runTestSuite_contract_theIntentionalSkipListIsNotStale
            % Deep tier since 10.1.0 (rev. 1.289; the owner, 2026-12-21: the fast job had
            % passed its 8-min stop): 12 s on A8, a nested run of the layering tests.
            % The harness must produce a valid suite report even before the
            % toolbox is populated. Running the 'layering'
            % tag alone keeps this test cheap and free of recursion into itself.
            reportFile = fullfile(tempdir, "referenceSystem_seamCheck.txt");
            removeFile = onCleanup(@() TestDispatch.deleteIfPresent(reportFile));

            % Instruments = false, and here is why: the platform
            % instruments were added to runTestSuite so one report answers
            % everything, and this NESTED run would then profile the hot path
            % a second time inside a suite that is already profiling it -
            % seconds spent measuring the measurement. The section they write
            % is asserted below from the OUTER run's own report, not this one.
            [results, writtenTo] = referenceSystem.runTestSuite(Tags="layering", ...
                Output=reportFile, Instruments=false);

            testCase.verifyEqual(string(writtenTo), reportFile);
            testCase.verifyTrue(isfile(reportFile));
            testCase.verifyClass(results, 'matlab.unittest.TestResult');

            reportLine = split(string(fileread(reportFile)), newline);
            % NOTES WAS ADDED LATE, AND ITS ABSENCE IS WHY IT IS HERE.
            % Two revisions logged records into a section that did not exist
            % and recorded the gap as closed; this list is the one instrument
            % that could have said otherwise, and it did not name the section
            % because the section had never been written down anywhere.
            for section = ["SUMMARY", "BENCHMARKS", "CONVERGENCE", "NOTES", ...
                    "FAILURES", "INTENTIONALLY SKIPPED", ...
                    "FILTERED - AN ASSUMPTION DID NOT HOLD", ...
                    "WARNINGS", "FULL RESULTS", "PLATFORM INSTRUMENTS"]
                testCase.verifyTrue(any(startsWith(reportLine, section)), ...
                    "The report has no " + section + " section.");
            end
            % A filtered test must never sit under the FAILURES
            % banner - the report made its own author read a green run as two
            % failures. The filtered section is also split, into the
            % skips the allow-list foresaw and the ones this machine caused,
            % because "assumption was not met" still reads as a defect when it
            % is printed on every run for the life of the toolbox.
            %
            % This nested run has none of the three, so ALL THREE sections must
            % exist and all three must read "(none)": the headings are
            % structure, present whatever the run contained.
            for section = ["FAILURES", "INTENTIONALLY SKIPPED", ...
                    "FILTERED - AN ASSUMPTION DID NOT HOLD"]
                headingAt = find(startsWith(reportLine, section), 1);
                testCase.verifyEqual(strtrim(reportLine(headingAt + 1)), "(none)", ...
                    "An empty " + section + " section must say so.");
            end
            % The summary must account for the two kinds separately, or the
            % counts cannot distinguish a designed skip from a new one.
            summaryAt = find(startsWith(reportLine, "SUMMARY"), 1);
            testCase.verifyTrue(contains(reportLine(summaryAt + 1), "Skipped"), ...
                'The summary must count the intentional skips separately.');
            testCase.verifyTrue(any(startsWith(reportLine, "Version")), ...
                'The header must state the version and the D132 revision.');
            testCase.verifyTrue(any(startsWith(reportLine, "Generated")));
            testCase.verifyTrue(any(startsWith(reportLine, "MEX")));
            % The toolchain is a build variable, and a timing
            % comparison that does not record it compares two unknowns.
            testCase.verifyTrue(any(startsWith(reportLine, "Compiler")), ...
                'The header must name the compiler the gateway was built with.');
            testCase.verifyTrue(any(startsWith(reportLine, "Leap sec")));
        end

    end

    methods (Test, TestTags = {'layering', 'realdata'})

        function toolbox_layering_noFunctionCallsUpward(testCase)
            % Representative:
            % TestDispatch/convertCoordinates_layering_holdsNoTransformationMathematics
            % Deep tier since 10.1.0 (rev. 1.289): 6 s on A8; the same layer map is read
            % and checked statically on every pull request by tools/auditPackage.py.
            % Layering rule: a function may call downward only. The layer of each
            % function is read from Contents.m, which is the documented grouping
            % and therefore the single authority; a function missing from it
            % fails here rather than drifting silently.
            layerOfFunction = testCase.layerMap();
            exportedName = testCase.exportedNames();

            if isempty(exportedName)
                testCase.verifyTrue(true, 'No package functions to scan.');
                return
            end

            unlisted = setdiff(exportedName, string(layerOfFunction.keys()));
            testCase.verifyEmpty(unlisted, ...
                "Not grouped by layer in Contents.m: " + ...
                TestDispatch.describeList(unlisted));

            for k = 1:numel(exportedName)
                caller = exportedName(k);
                if ~isKey(layerOfFunction, char(caller))
                    continue
                end
                callerLayer = layerOfFunction(char(caller));
                called = testCase.calledFunctions(caller, exportedName);
                for m = 1:numel(called)
                    if ~isKey(layerOfFunction, char(called(m)))
                        continue
                    end
                    calleeLayer = layerOfFunction(char(called(m)));
                    testCase.verifyLessThanOrEqual(calleeLayer, callerLayer, ...
                        sprintf('%s (L%g) calls %s (L%g), which is upward.', ...
                        caller, callerLayer, called(m), calleeLayer));
                end
            end
        end

    end

    methods (Test, TestTags = {'provenance'})

        function toolbox_provenance_helpTemplateIsFollowed(testCase)
            % Every function carries the version tag and the
            % mandatory help-template blocks. The generated function reference
            % parses exactly these headings, so this test is also the
            % guarantee that the generator has a valid input.
            versionInfo = referenceSystem.toolboxVersion();
            helpTag = versionInfo.helpTag;
            versionTag = versionInfo.versionTag;
            mandatorySection = ["INPUT ARGUMENTS", "OUTPUT ARGUMENTS", "METHOD", ...
                "ACCURACY", "ERRORS", "REFERENCES", "EXAMPLE", "KEYWORDS"];
            packageFile = testCase.documentedFiles();

            testCase.assertNotEmpty(packageFile, 'The package contains no .m files.');

            % ONE QUALIFICATION, NOT ONE PER CHECK. Eighty-two files times ten
            % checks is 820 qualifications, each building its own diagnostic
            % string, and an early run measured this test at 24.6 s - the second
            % slowest in the suite, for a scan that reads 82 files. The
            % offences are accumulated and reported together, which also reads
            % better: a template that has drifted has usually drifted in
            % several files at once, and 820 separate failures bury that.
            offence = strings(0, 1);

            for k = 1:numel(packageFile)
                fileName = string(packageFile(k).name);
                fileText = string(fileread(fullfile(packageFile(k).folder, fileName)));

                % TWO LINES, AND THEY ARE ASSERTED SEPARATELY.
                % Naming the author in full beside the toolbox, the version and
                % the model is 103 columns and the coding standard allows 100, so the
                % footer was split rather than the standard amended. Checking
                % them as one concatenated string would reintroduce the
                % coupling: a file that carried the authorship and had its
                % version line edited would then report as having neither.
                if ~contains(fileText, versionTag)
                    offence(end+1, 1) = fileName + ...
                        " does not carry the toolboxVersion version tag"; %#ok<AGROW>
                end
                if ~contains(fileText, helpTag)
                    offence(end+1, 1) = fileName + ...
                        " does not carry the toolboxVersion authorship tag"; %#ok<AGROW>
                end
                if fileName == "Contents.m"
                    continue
                end

                functionName = erase(fileName, ".m");
                if ~contains(fileText, "%" + upper(functionName) + " ")
                    offence(end+1, 1) = fileName + " has no H1 line of the form %" + ...
                        upper(functionName); %#ok<AGROW>
                end
                % contains(text, patternArray) is an ANY match, not elementwise,
                % so the presence of each section is asked for one at a time.
                present = arrayfun(@(section) contains(fileText, "% " + section), ...
                    mandatorySection);
                absent = mandatorySection(~present);
                if ~isempty(absent)
                    offence(end+1, 1) = fileName + " has no " + ...
                        join(absent, ", ") + " block"; %#ok<AGROW>
                end
            end

            % THE DIAGNOSTIC NAMES THE USUAL CAUSE. Twice now a
            % scratch .m file has been left in the distribution root - it is a
            % natural place to put one - and the failure then reads as though a
            % toolbox function had lost its help block. Any file in the root is
            % a global name a user can call, so the rule is right; it is the
            % message that was unhelpful: a diagnostic that is true but sends
            % the reader to the wrong file does not reach the reader.
            testCase.verifyEmpty(offence, "Help template offences: " + ...
                TestDispatch.describeList(offence) + ...
                " | If a file named here is a scratch or measurement script " + ...
                "rather than part of the toolbox, it does not belong in the " + ...
                "package or the distribution root: every .m file in either is " + ...
                "a name the user can call and must follow the section C.3 " + ...
                "template. Move it out of the toolbox tree.");
        end

        function toolbox_provenance_ecefAndEciNameTheRigorousFrame(testCase)
            % Discoverability rule: a function whose name
            % carries the engineering shorthand must state the rigorous frame in
            % its METHOD block, so nobody has to guess which realization is meant.
            packageFile = dir(fullfile(testCase.packageFolder(), '*.m'));

            for k = 1:numel(packageFile)
                fileName = string(packageFile(k).name);
                if ~contains(fileName, "Ecef") && ~contains(fileName, "Eci")
                    continue
                end
                fileText = string(fileread(fullfile(packageFile(k).folder, fileName)));
                testCase.verifyTrue(contains(fileText, "ITRS") && ...
                    contains(fileText, "GCRS"), ...
                    fileName + " names Ecef or Eci but not the rigorous frames.");
            end
        end

    end

    methods (Test, TestTags = {'contract'})

        function buildMex_contract_rejectsAnInvalidOptionWithoutCompiling(testCase)
            % ONE OF THE TWO EXEMPTIONS THAT WAS WRONG WHEN
            % IT WAS WRITTEN. buildMex was exempted from contract coverage on
            % the grounds that "calling it recompiles 255 sources and takes a
            % minute, so no test may". That is true of a VALID call. An
            % arguments block runs BEFORE the body, so an invalid call costs
            % nothing at all and is exactly a contract test - the exemption
            % confused an expensive success with an expensive rejection.
            %
            % noCategoryExemptionIsStale catches an exemption that HAS BECOME
            % false; nothing caught one that was false the day it was written,
            % which is what this test is about. The mechanism added
            % alongside this test is noContractExemptionSurvivesAnArgumentsBlock.
            %
            % THE IDENTIFIER IS NOT NAMED AND THE REASON IS DELIBERATE.
            % MATLAB's own validation identifiers are release detail, and this
            % test would then fail on a release change for a reason that has
            % nothing to do with the toolbox. What is asserted is the property
            % the exemption denied: the rejection came from the ARGUMENTS
            % BLOCK, and nothing was compiled.
            caught = false;
            identifier = "";
            started = tic;
            try
                referenceSystem.buildMex('OpenMp', "yes");
            catch exception
                caught = true;
                identifier = string(exception.identifier);
            end
            elapsed = toc(started);

            testCase.verifyTrue(caught, ...
                'buildMex accepted a non-logical OpenMp option.');
            % 10.0 (rev. 1.285): the options are checked by the common options
            % engine on entry, before the body, as the arguments block did.
            testCase.verifyTrue(startsWith(identifier, "referenceSystem:options:"), ...
                "The rejection came from " + identifier + ...
                ", not from the options check; the body was entered.");
            % A COMPILE OF 255 SOURCES TAKES ABOUT A MINUTE ON EVERY HOST THIS
            % HAS RUN ON. One second is three orders inside that, so this
            % cannot fail on a slow machine and cannot pass on one that built.
            testCase.verifyLessThan(elapsed, 1, sprintf( ...
                'The rejected call took %.3f s; something was compiled.', ...
                elapsed));
        end


        function convertCoordinates_contract_graphDeclaresEveryEdgeTimeKind(testCase)
            % Every edge declares timeKind, and the published
            % graph is what documentation and tests read. An edge with any
            % other value would be routed but never validated.
            adjacency = referenceSystem.convertCoordinates('graph');

            testCase.assertTrue(isstruct(adjacency), 'graph returns a struct.');
            testCase.verifyTrue(all(isfield(adjacency, ...
                {'node', 'edge', 'aliasName', 'aliasTarget', 'realization'})), ...
                'The adjacency is missing a documented field.');

            declared = string({adjacency.edge.timeKind});
            testCase.verifyTrue(all(ismember(declared, ["none", "decimalYear"])), ...
                "An edge declares a timeKind outside {none, decimalYear}: " + ...
                TestDispatch.describeList(unique(declared)));

            called = string({adjacency.edge.functionName});
            isRealization = strcmp(called, "convertItrf");
            testCase.verifyTrue(all(strcmp(declared(isRealization), "decimalYear")), ...
                'A realization edge does not declare decimalYear.');
            testCase.verifyTrue(all(strcmp(declared(~isRealization), "none")), ...
                'A geometry edge declares a time kind it cannot use.');
        end

        function convertCoordinates_contract_everyPublishedEdgeExecutes(testCase)
            % THE SEAM BETWEEN THE TWO AUTHORITIES. buildGraph says which edges
            % exist; applyEdge says how each is called. Nothing but this test
            % keeps them in agreement, and an edge with no execution branch
            % would sit in the published graph raising :unroutableEdge on the
            % first user who routed through it. Every edge is therefore
            % executed once, from the graph rather than from a second list.
            adjacency = referenceSystem.convertCoordinates('graph');
            edgeCount = numel(adjacency.edge);
            testCase.assertGreaterThan(edgeCount, 12, 'The graph lost its edges.');

            for k = 1:edgeCount
                edge = adjacency.edge(k);
                sample = TestDispatch.sampleFor(edge.from);
                argument = TestDispatch.optionsFor(edge);
                try
                    referenceSystem.convertCoordinates(sample, edge.from, ...
                        edge.to, argument{:});
                catch failure
                    testCase.verifyFail(sprintf( ...
                        'Edge %s -> %s (%s) raised %s: %s', edge.from, ...
                        edge.to, edge.functionName, failure.identifier, ...
                        failure.message));
                end
            end
        end

        function convertCoordinates_contract_unknownFrameIsRefused(testCase)
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                [1 2 3], "ITRS", "MERCATOR"), ...
                'referenceSystem:convertCoordinates:unknownFrame');
        end

        function convertCoordinates_contract_enuWithoutAnOriginIsRefused(testCase)
            % The option is required by the EDGE, so it is checked before any
            % leg runs rather than by the leg that would have needed it.
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "ENU"), ...
                'referenceSystem:convertCoordinates:missingOption');
        end

        function convertCoordinates_contract_utmWithoutAZoneIsRefused(testCase)
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                [400000 5000000], "UTM", "GEODETIC"), ...
                'referenceSystem:convertCoordinates:missingOption');
        end

        function convertCoordinates_contract_theTwoComponentsAreNotJoined(testCase)
            % The deliberate disconnection. If this test ever starts passing a
            % path, the ITRF2014 -> GEODETIC -> ITRF2020 reinterpretation is
            % reachable again and the ban on that reinterpretation is defeated
            % from inside the graph.
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRF2014", "GEODETIC", ...
                'DecimalYear', 2020.0), ...
                'referenceSystem:convertCoordinates:noPath');
        end

        function convertCoordinates_contract_unusedOptionIsRefused(testCase)
            % 7.0.0. An option no leg on the path reads used to be accepted
            % and ignored, so a caller who meant something by it got a
            % plausible answer to a different question. Fails on 6.x, which
            % returned a result for every one of these calls.
            origin = [0.9075712110370513 0.22689280275926285 100];
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "GEODETIC", 'Origin', origin), ...
                'referenceSystem:convertCoordinates:unusedOption');
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                [0.9 0.2 100], "GEODETIC", "UTM", 'Zone', 32), ...
                'referenceSystem:convertCoordinates:unusedOption');
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                [1 2 3], "ENU", "NED", 'Ellipsoid', "WGS84"), ...
                'referenceSystem:convertCoordinates:unusedOption');
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRF2014", "ITRF2020", ...
                'DecimalYear', 2020.0, 'Hemisphere', 1), ...
                'referenceSystem:convertCoordinates:unusedOption');
        end

        function convertCoordinates_contract_invalidEllipsoidNamesTheRouter(testCase)
            % 7.0.0. The ellipsoid is resolved once, under the router's own
            % name; 6.x let the first leg refuse it under ITS name, an
            % identifier from a function the caller never called.
            incomplete = struct('e2', 0.00669438002290, 'n', 0.00167922039);
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "GEODETIC", ...
                'Ellipsoid', incomplete), ...
                'referenceSystem:convertCoordinates:invalidEllipsoid');
            % 10.0.0: a value of the wrong class is the options engine's, raised in
            % the router's name (ci-admin's options standard, R6)
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "GEODETIC", 'Ellipsoid', 42), ...
                'referenceSystem:options:badType');
        end

        function convertCoordinates_contract_reportsThePathItTook(testCase)
            [~, info] = referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "AZIMUTHELEVATION", ...
                'Origin', [0.9075712110370513 0.22689280275926285 100]);

            testCase.verifyEqual(info.path, ...
                ["ITRS", "ENU", "AZIMUTHELEVATION"], 'Chosen path.');
            testCase.verifyEqual(info.edgeFunction, ...
                ["cartesianToEnu", "enuToAzimuthElevation"], 'Legs called.');
            testCase.verifyEqual(info.timeKind, ["none", "none"], ...
                'Both legs are pure geometry.');
        end

    end

    methods (Test, TestTags = {'diagnostics'})

        function setup_referenceSystem_diagnostics_warnsWhenTheMexBuildFails(testCase)
            % Setup is quiet by default, does not stop on a build
            % failure, and returns ready = 1 because ready means the path is
            % right. So a failed compile produced a struct that looked healthy
            % and the only trace was build.mexReason - a field nobody had a
            % reason to open. Four consecutive test reports were read as
            % evidence about C that was not in the binary.
            %
            % The documentation build already warned; the MEX build, which
            % matters far more, did not. The test reads the source text because
            % provoking a real link failure needs a locked DLL, which cannot be
            % arranged portably - what has to hold is that the branch warns.
            setupText = string(fileread(fullfile(testCase.toolboxRoot(), ...
                'setup_referenceSystem.m')));
            failureBlock = extractAfter(setupText, 'build.mexAction = "failed";');
            failureBlock = extractBefore(failureBlock, 'documentationAction');

            testCase.verifyTrue(contains(failureBlock, ...
                "referenceSystem:setup_referenceSystem:mexBuildFailed"), ...
                ['A failed MEX build must warn. Silence here means the ', ...
                'gateway does not match the sources and nothing says so.']);
            testCase.verifyTrue(contains(failureBlock, "build.mexReason"), ...
                'The warning must carry the reason, not just announce failure.');
        end

        function convertCoordinates_diagnostics_realizationPathNeedsAnEpoch(testCase)
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRF2014", "ITRF2020"), ...
                'referenceSystem:convertCoordinates:timeKindMismatch');
        end

        function convertCoordinates_diagnostics_geometryPathRefusesADecimalYear(testCase)
            % Never silently ignore a supplied epoch. A caller
            % who passes one on a geometry path has misunderstood something,
            % and accepting it would leave them believing otherwise. Since
            % 7.0.0 it is refused as an unused option, like every other.
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "GEODETIC", 'DecimalYear', 2020.0), ...
                'referenceSystem:convertCoordinates:unusedOption');
        end

        function convertCoordinates_diagnostics_celestialEndpointNamesTheCure(testCase)
            % SEAM ITEM 3 ASKS FOR THE TEXT TO BE TESTED, NOT ONLY THE
            % IDENTIFIER. That message is the entire user-facing cost of
            % excluding ITRS<->GCRS from the graph: a user who is told only
            % "unknown frame" has been given the decision without the remedy.
            % verifyError's captured-exception output is `missing` in this
            % release, so the MException is taken from a try/catch instead:
            % the message text is the point of this test and
            % must be read directly rather than through a qualification.
            failure = MException.empty;
            try
                referenceSystem.convertCoordinates(TestDispatch.Station, ...
                    "ITRS", "GCRS");
            catch caught
                failure = caught;
            end
            testCase.assertNotEmpty(failure, 'No error was raised at all.');
            testCase.verifyEqual(failure.identifier, ...
                'referenceSystem:convertCoordinates:useRotationFunction');

            testCase.verifyTrue(contains(failure.message, "rotationItrsToGcrs"), ...
                "The message must name rotationItrsToGcrs: " + failure.message);
            testCase.verifyTrue(contains(failure.message, "applyRotation"), ...
                "The message must name applyRotation: " + failure.message);
        end

        function convertCoordinates_diagnostics_orbitFrameNamesTheCure(testCase)
            % RSW is refused with the same identifier and its own cure, rather
            % than sitting in the graph as a node nothing can reach.
            % verifyError's captured-exception output is `missing` in this
            % release, so the MException is taken from a try/catch instead:
            % the message text is the point of this test and
            % must be read directly rather than through a qualification.
            failure = MException.empty;
            try
                referenceSystem.convertCoordinates(TestDispatch.Station, ...
                    "ITRS", "RSW");
            catch caught
                failure = caught;
            end
            testCase.assertNotEmpty(failure, 'No error was raised at all.');
            testCase.verifyEqual(failure.identifier, ...
                'referenceSystem:convertCoordinates:useRotationFunction');

            testCase.verifyTrue(contains(failure.message, ...
                "rotationGcrsToOrbitFrame"), ...
                "The message must name rotationGcrsToOrbitFrame: " + ...
                failure.message);
        end

        function convertCoordinates_diagnostics_rtnRecipeNamesAnAcceptedFrame(testCase)
            % RTN is refused by name, and the recipe in the message used to
            % pass "RTN" on as rotationGcrsToOrbitFrame's Frame, which accepts only
            % RSW, LVLH and NTW: the cure itself failed when copied.
            failure = MException.empty;
            try
                referenceSystem.convertCoordinates(TestDispatch.Station, ...
                    "ITRS", "RTN");
            catch caught
                failure = caught;
            end
            testCase.assertNotEmpty(failure, 'No error was raised at all.');
            testCase.verifyTrue(contains(failure.message, "'Frame', ""RSW"""), ...
                "The recipe must name a Frame rotationGcrsToOrbitFrame accepts: " + ...
                failure.message);
        end

        function convertCoordinates_diagnostics_velocityOnAGeometryPathIsRefused(testCase)
            % Only convertItrf carries a velocity. On a geometry path the
            % supplied Velocity used to come back unchanged in info.velocity,
            % reading as converted when nothing had touched it.
            testCase.verifyError(@() referenceSystem.convertCoordinates( ...
                TestDispatch.Station, "ITRS", "GEODETIC", ...
                'Velocity', [0.01 0.02 0.03]), ...
                'referenceSystem:convertCoordinates:velocityNotCarried');
        end

    end

    methods (Test, TestTags = {'reference'})

        function convertCoordinates_reference_geodeticToCartesianLiteral(testCase)
            % Independent literal: the closed-form ellipsoidal formula
            % evaluated in Python on GRS80 for 52 N, 13 E, 100 m.
            %   N = a/sqrt(1 - e2 sin^2 phi)
            %   X = (N+h) cos phi cos lambda, Y = (N+h) cos phi sin lambda,
            %   Z = (N(1-e2)+h) sin phi
            expected = [3834167.6730921804, 885187.35515890107, 5002882.1464441];

            actual = referenceSystem.convertCoordinates([52 13 100], ...
                "GEODETIC", "ITRS", 'AngleUnit', "deg");

            % A metre at the surface is 1.6e-7 relative, so this bound is far
            % inside the quantity under test and bounds the formula, not the
            % ellipsoid choice.
            testCase.verifyEqual(actual, expected, 'RelTol', 1e-12);
        end

        function convertCoordinates_reference_sphericalLiteral(testCase)
            % Same point, geocentric spherical, computed from the same Python
            % Cartesian triple: latitude asin(Z/r), longitude atan2(Y,X).
            expected = [51.813143651627236, 13.0, 6365000.2490437841];

            actual = referenceSystem.convertCoordinates([52 13 100], ...
                "GEODETIC", "SPHERICAL", 'AngleUnit', "deg");

            testCase.verifyEqual(actual, expected, 'RelTol', 1e-12);
        end

    end

    methods (Test, TestTags = {'precision'})

        function convertCoordinates_precision_geometryRoundTrip(testCase)
            % The origin is NOT axis aligned and the target is offset in all
            % three components, so no expected value is exactly zero (a
            % relative tolerance is undefined there) and every axis is exercised.
            origin = [0.9075712110370513 0.22689280275926285 100];
            expected = TestDispatch.Station + [1234.5 -2345.6 3456.7];

            enu = referenceSystem.convertCoordinates(expected, "ITRS", "ENU", ...
                'Origin', origin);
            ned = referenceSystem.convertCoordinates(enu, "ENU", "NED");
            actual = referenceSystem.convertCoordinates(ned, "NED", "ITRS", ...
                'Origin', origin);

            % Bound: the residual of two orthogonal rotations and one
            % translation of a 6.4e6 m vector, a few ulp of that magnitude.
            testCase.verifyLessThan(norm(actual - expected), 1e-8);
        end

        function convertCoordinates_precision_realizationRoundTrip(testCase)
            % The inverse is solved, never obtained by negating the
            % parameters, so the round trip closes far below the 1e-3 m the
            % negated form would leave.
            expected = TestDispatch.Station;

            there = referenceSystem.convertCoordinates(expected, "ITRF2020", ...
                "ITRF93", 'DecimalYear', 2015.5);
            actual = referenceSystem.convertCoordinates(there, "ITRF93", ...
                "ITRF2020", 'DecimalYear', 2015.5);

            testCase.verifyLessThan(norm(actual - expected), 1e-8);
            testCase.verifyGreaterThan(norm(there - expected), 1e-3, ...
                'ITRF93 carries rotations; a null result means no transform ran.');
        end

        function mexThreads_precision_theThreadCountDoesNotChangeABit(testCase)
            % 7.3.0. Every
            % OpenMP loop in rsCore.c is schedule(static) over independent
            % epochs with no reduction, so the thread count must not change one
            % bit. ORACLE: the same 1000-epoch arc (above the gateway's
            % parallel threshold of 64) at one thread. Compared as raw bits
            % (typecast to uint64), which isequal is not: it equates -0 and +0.
            % The arc reaches every gateway command whose C loop is parallel and
            % which MATLAB calls without a kernel: cip, dtdb, era00, sp00, fa,
            % subdaily, zonaltide, gst, pnm06a, pom00 and c2ixys, with
            % rotationItrsToGcrs and its partials on top. Not reached: bodystate
            % (needs a kernel), dcm (C API only) and dat, which leapSecondTable
            % calls on whole days, under the threshold.
            state = referenceSystem.mexInfo();
            testCase.assumeTrue(state.built && state.openMp, ...
                'Needs the MEX gateway built with OpenMP.');
            restore = onCleanup(@() referenceSystem.mexThreads(0));
            referenceSystem.mexThreads(0);
            defaultCount = referenceSystem.mexThreads();

            eop = referenceSystem.readEop(fullfile(testCase.toolboxRoot(), ...
                'tests', 'data', 'eop20c04.txt'));
            n = 1000;
            second = (0:n-1)'*61.3;
            day = 57700*ones(n, 1);
            utc = referenceSystem.daySecondToEpoch([day, second], "UTC");
            tt = referenceSystem.convertTimeScale(utc, "TT");
            ut1 = referenceSystem.daySecondToEpoch([day, second], "UT1");

            counts = unique([1, 2, defaultCount]);
            bits = cell(size(counts));
            for k = 1:numel(counts)
                referenceSystem.mexThreads(counts(k));
                [R, Rdot, Rddot] = referenceSystem.rotationItrsToGcrs(utc, 'Eop', eop);
                [X, Y, s] = referenceSystem.cipCoordinates(tt);
                [dRdXp, dRdYp, dRdDut1] = referenceSystem.rotationItrsToGcrsPartials( ...
                    utc, 'Eop', eop);
                arc = {R, Rdot, Rddot, X, Y, s, dRdXp, dRdYp, dRdDut1, ...
                    referenceSystem.rotationGcrsToCirs(X, Y, s), ...
                    referenceSystem.rotationTirsToItrs(1e-6*sin(second/1e4), ...
                    1e-6*cos(second/1e4), -1e-11*second/86400), ...
                    referenceSystem.leapSecondTable("deltaAt", utc), ...
                    referenceSystem.convertTimeScale(tt, "TDB"), ...
                    referenceSystem.earthRotationAngle(ut1), ...
                    referenceSystem.fundamentalArguments(tt), ...
                    referenceSystem.subdailyEopCorrection(utc), ...
                    referenceSystem.zonalTideEopCorrection(tt), ...
                    referenceSystem.greenwichSiderealTime(ut1, tt, 'Type', "apparent"), ...
                    referenceSystem.rotationGcrsToTrueOfDate(tt)};
                bits{k} = typecast(TestDispatch.numbersOf(arc), 'uint64');
            end

            testCase.verifyGreaterThan(numel(bits{1}), 50*n, ...
                'The arc must carry every output, not an empty vector.');
            for k = 2:numel(counts)
                testCase.verifyEqual(bits{k}, bits{1}, sprintf( ...
                    '%d threads differ from one thread in %d of %d numbers.', ...
                    counts(k), sum(bits{k} ~= bits{1}), numel(bits{1})));
            end
        end

    end

    methods (Test, TestTags = {'layering'})

        function convertCoordinates_layering_holdsNoTransformationMathematics(testCase)
            % SEAM ITEM 1, ENFORCED RATHER THAN REVIEWED. A router indexes,
            % compares and searches; it never evaluates a trigonometric
            % function, a root or a power. Those are the operations every
            % transformation in L3 and L4 is built from, so their absence is a
            % narrow but genuine check that the mathematics lives downstairs.
            %
            % What this CANNOT catch is stated so the check is not mistaken
            % for more than it is: a transformation written with + - * / only
            % would pass. The edge-execution test above is what covers that,
            % by proving every leg is a named library call.
            forbidden = ["sin", "cos", "tan", "asin", "acos", "atan", ...
                "atan2", "sqrt", "hypot", "norm", "cross", "dot", "expm", ...
                "deg2rad", "rad2deg"];
            code = TestDispatch.codeOnly(fileread(fullfile( ...
                testCase.packageFolder(), 'convertCoordinates.m')));

            for name = forbidden
                pattern = "(?<![\w.])" + name + "\s*\(";
                testCase.verifyEmpty(regexp(code, pattern, 'once'), ...
                    "convertCoordinates calls " + name + ...
                    ", which is transformation mathematics in a dispatcher.");
            end
            testCase.verifyEmpty(regexp(code, '\.\^|(?<![\w.\)\]])\^', 'once'), ...
                'convertCoordinates raises a power; a router has nothing to raise.');
        end

        function layerFive_layering_quaternionAlgebraIsNotReimplemented(testCase)
            % SEAM ITEM 5: L5 consumes L4b, it does not duplicate it. The
            % signature of an inline Hamilton product is a cross product and a
            % summed inner product in ONE statement - the two halves of
            %   [a0 b0 - av.bv ; a0 bv + b0 av +- av x bv]
            % and they occur together in no other operation in this toolbox.
            % Continuations are joined first, because the product is normally
            % written across two lines.
            %
            % The layer map is read from Contents.m, which is the same single
            % authority the upward-call scan uses.
            layerOfFunction = testCase.layerMap();
            offender = strings(1, 0);

            for name = testCase.exportedNames()'
                if ~isKey(layerOfFunction, char(name)) || ...
                        layerOfFunction(char(name)) ~= 5
                    continue
                end
                code = TestDispatch.codeOnly(fileread(fullfile( ...
                    testCase.packageFolder(), name+".m")));
                statement = split(replace(code, "..." + newline, " "), newline);
                for k = 1:numel(statement)
                    line = statement(k);
                    if ~isempty(regexp(line, '(?<![\w.])cross\s*\(', 'once')) && ...
                            (~isempty(regexp(line, '(?<![\w.])(sum|dot)\s*\(', 'once')) || ...
                            ~isempty(regexp(line, '\.?''\s*\*', 'once')))
                        offender(end+1) = name; %#ok<AGROW>
                        break
                    end
                end
            end

            % A local product is permitted ONLY where a test measures it
            % against the L4b authority, which is what makes it a documented
            % optimisation rather than a second implementation drifting free.
            % integrateAttitude carries exactly that justification in its help
            % and the test it named did not exist until this scan asked for it.
            suiteText = string(fileread(fullfile(fileparts(mfilename('fullpath')), ...
                'TestNavigation.m')));
            uncovered = strings(1, 0);
            for k = 1:numel(offender)
                covered = contains(suiteText, "referenceSystem.multiplyQuaternions") && ...
                    contains(suiteText, offender(k));
                if ~covered
                    uncovered(end+1) = offender(k); %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(uncovered, ...
                "L5 source reimplements the quaternion product with no test " + ...
                "measuring it against referenceSystem.multiplyQuaternions: " + ...
                TestDispatch.describeList(uncovered));
        end

    end

    properties (Constant, Access = private)
        % 52 N, 13 E, 100 m on GRS80, from the closed-form ellipsoidal formula
        % evaluated in Python. One authority: the reference test asserts this
        % same triple, so a change to the ellipsoid moves both together.
        Station = [3834167.6730921804, 885187.35515890107, 5002882.1464441]
        StationGeodetic = [0.9075712110370513, 0.22689280275926285, 100]
    end

    methods (Static, Access = private)

        function value = numbersOf(item)
            %NUMBERSOF Every double in a nest of cells and structs, one column.
            %   Field and cell order is fixed by construction, so two calls on
            %   outputs of the same shape align element by element. Text and
            %   logical fields carry no arithmetic and are left out.
            if iscell(item)
                parts = cellfun(@TestDispatch.numbersOf, item(:), ...
                    'UniformOutput', false);
                value = vertcat(zeros(0, 1), parts{:});
            elseif isstruct(item)
                parts = cell(0, 1);
                for name = string(fieldnames(item))'
                    for e = 1:numel(item)
                        parts{end+1, 1} = TestDispatch.numbersOf(item(e).(name)); %#ok<AGROW>
                    end
                end
                value = vertcat(zeros(0, 1), parts{:});
            elseif isa(item, 'double')
                value = item(:);
            else
                value = zeros(0, 1);
            end
        end

        function sample = sampleFor(node)
            %SAMPLEFOR One valid row of data in the representation of a node.
            %   Used only to drive every published edge once, so the values
            %   need to be plausible rather than meaningful.
            if startsWith(node, "ITRF") || node == "ITRS"
                sample = TestDispatch.Station;
            elseif node == "GEODETIC"
                sample = TestDispatch.StationGeodetic;
            elseif node == "SPHERICAL"
                sample = [0.90418 0.22689 6365000.249];
            elseif node == "ENU"
                sample = [1234.5 -2345.6 3456.7];
            elseif node == "NED"
                sample = [-2345.6 1234.5 -3456.7];
            elseif node == "AZIMUTHELEVATION"
                sample = [1.1 0.4 5000];
            elseif node == "UTM"
                sample = [400000 5762610];
            else
                sample = TestDispatch.Station;
            end
        end

        function argument = optionsFor(edge)
            %OPTIONSFOR The name-value arguments one edge declares it needs.
            %   Read from the edge record rather than from a second table, so
            %   a new requirement is supplied here the moment it is declared.
            argument = {};
            if any(strcmp(edge.requires, "Origin"))
                argument = [argument, {'Origin', TestDispatch.StationGeodetic}];
            end
            if any(strcmp(edge.requires, "Zone"))
                argument = [argument, {'Zone', 33, 'Hemisphere', 1}];
            end
            if strcmp(edge.timeKind, "decimalYear")
                argument = [argument, {'DecimalYear', 2015.5}];
            end
        end

    end

    methods (Access = private)

        function root = toolboxRoot(~)
            %TOOLBOXROOT Absolute path of the distribution folder.
            root = fileparts(fileparts(mfilename('fullpath')));
        end

        function folder = packageFolder(testCase)
            %PACKAGEFOLDER Absolute path of the +referenceSystem folder.
            folder = fullfile(testCase.toolboxRoot(), '+referenceSystem');
        end

        function name = exportedNames(testCase)
            %EXPORTEDNAMES Public function names of the package, without Contents.
            packageFile = dir(fullfile(testCase.packageFolder(), '*.m'));
            fileName = string({packageFile.name});
            name = erase(fileName(fileName ~= "Contents.m"), ".m");
            name = name(:);
        end

        function name = globalNames(testCase)
            %GLOBALNAMES Unqualified names the toolbox installs on the path.
            %   Everything else lives in the package; these are the only names a
            %   user sees without the referenceSystem prefix, so they carry the
            %   whole collision risk.
            rootFile = dir(fullfile(testCase.toolboxRoot(), '*.m'));
            name = erase(string({rootFile.name}), ".m");
            name = name(:);
        end

        function fileEntry = documentedFiles(testCase)
            %DOCUMENTEDFILES Every .m file that must follow the help template.
            fileEntry = [dir(fullfile(testCase.packageFolder(), '*.m')); ...
                dir(fullfile(testCase.toolboxRoot(), '*.m'))];
        end

        function layerOfFunction = layerMap(testCase)
            %LAYERMAP Function name to layer index, parsed from Contents.m.
            %   L4b maps to 3.5: rotation algebra sits below L4, so L4 may call
            %   it while it may call nothing above L0.
            contentsLine = split(string(fileread(fullfile(testCase.packageFolder(), ...
                'Contents.m'))), newline);
            layerOfFunction = containers.Map('KeyType', 'char', 'ValueType', 'double');
            currentLayer = NaN;

            for k = 1:numel(contentsLine)
                layerToken = regexp(contentsLine(k), '^%\s*L(\d+)(b?)\s', 'tokens', 'once');
                if ~isempty(layerToken)
                    currentLayer = str2double(layerToken(1));
                    if layerToken(2) == "b"
                        currentLayer = currentLayer-0.5;
                    end
                    continue
                end
                nameToken = regexp(contentsLine(k), '^%\s{3,}(\w+)\s+-\s', 'tokens', 'once');
                if ~isempty(nameToken) && ~isnan(currentLayer)
                    layerOfFunction(char(nameToken(1))) = currentLayer;
                end
            end
        end

        function offence = unqualifiedSiblingNames(testCase, fileName, candidateName)
            %UNQUALIFIEDSIBLINGNAMES Sibling names used without the namespace prefix.
            %   The file's own name is exempt: within one file every function is
            %   visible to every other, so recursion and local dispatch are fine.
            code = TestDispatch.codeOnly(fileread(fullfile(testCase.packageFolder(), ...
                fileName+".m")));
            isOffending = false(numel(candidateName), 1);

            for k = 1:numel(candidateName)
                if candidateName(k) == fileName
                    continue
                end
                pattern = "(?<![\w.])" + candidateName(k) + "(?![\w])";
                isOffending(k) = ~isempty(regexp(code, pattern, 'once'));
            end

            offence = fileName + ".m uses " + candidateName(isOffending) + ...
                " unqualified";
            offence = offence(:);
        end

        function called = calledFunctions(testCase, callerName, candidateName)
            %CALLEDFUNCTIONS Package functions called from the code of one file.
            %   Sibling calls are qualified, so that is the
            %   form searched for.
            code = TestDispatch.codeOnly(fileread(fullfile(testCase.packageFolder(), ...
                callerName+".m")));

            isCalled = false(numel(candidateName), 1);
            for k = 1:numel(candidateName)
                if candidateName(k) == callerName
                    continue
                end
                pattern = "(?<![\w.])referenceSystem\." + candidateName(k) + "(?![\w])";
                isCalled(k) = ~isempty(regexp(code, pattern, 'once'));
            end
            called = candidateName(isCalled);
        end

    end

    methods (Static, Access = private)

        function option = setupOptionsForTesting()
            %SETUPOPTIONSFORTESTING The arguments every test must pass to setup.
            %   REVISION 1.204 TURNED THE INSTALLING DEFAULTS ON: setup now
            %   saves the path, fetches both EOP series and the full kernel set
            %   - some 700 MB - and prints a summary. That is right for the
            %   person who runs the one documented command on a fresh clone and
            %   wrong for every test in this suite, which would then modify the
            %   user's pathdef.m and pull hundreds of megabytes over the network
            %   as a side effect of checking a struct field.
            %
            %   A HARNESS MUST NOT CHANGE THE MACHINE IT MEASURES. The three
            %   arguments live here, in one place, so a later change to the
            %   defaults cannot leave one call site behind - which is exactly
            %   how this trap would be sprung a second time.
            %
            %   THE DOWNLOADS ARE GONE FROM SETUP (Fetch and TestData are
            %   now refused), so the list is down to the two that still change
            %   the machine or the console: Save and Verbose.
            option = {'Save', false, 'Verbose', false};
        end

        function writeFake(url, target, ~)
            %WRITEFAKE The injected Downloader: writes the URL as the file.
            %   NO TEST MAY DOWNLOAD (owner's standing rule). Every fetch a
            %   test drives goes through this, so the bytes are known and the
            %   network is never touched.
            fileId = fopen(target, 'w');
            fwrite(fileId, char("fake download of " + string(url)));
            fclose(fileId);
        end

        function refuseDownload(url, ~, ~)
            %REFUSEDOWNLOAD The injected Downloader of a call that must fetch nothing.
            error('referenceSystem:testDispatch:unexpectedDownload', ...
                'A download of %s was attempted where none was expected.', url);
        end

        function writeBytes(file, count)
            %WRITEBYTES A file of COUNT zero bytes: a stand-in of a known size.
            fileId = fopen(file, 'w');
            fwrite(fileId, zeros(1, count, 'uint8'));
            fclose(fileId);
        end

        function restorer = preferenceRestorer()
            %PREFERENCERESTORER Put the user's pool preferences back.
            %   A TEST THAT SETS A PREFERENCE AND DIES LEAVES THE MACHINE
            %   RECONFIGURED, and unlike a path change that survives a restart.
            %   Every dataPool test goes through this, so the suite cannot
            %   move where a person's data lives as a side effect of checking
            %   that it can be moved. BOTH preferences, the shared
            %   astrobayer/dataPool - which every other toolbox reads - and
            %   the retired referenceSystem/dataFolder, which dataPool no longer
            %   reads but a test still sets to prove it.
            [group, name] = TestDispatch.poolPreferences();
            saved = cell(size(group));
            had = false(size(group));
            for k = 1:numel(group)
                had(k) = ispref(group(k), name(k));
                if had(k)
                    saved{k} = getpref(group(k), name(k));
                end
            end
            restorer = onCleanup(@() TestDispatch.restorePreferences( ...
                group, name, had, saved));
        end

        function [group, name] = poolPreferences()
            %POOLPREFERENCES The shared preference dataPool reads, and the
            %   retired one a test sets to prove it is ignored.
            group = ["astrobayer", "referenceSystem"];
            name = ["dataPool", "dataFolder"];
        end

        function restorePreferences(group, name, had, saved)
            %RESTOREPREFERENCES The teardown of preferenceRestorer.
            for k = 1:numel(group)
                if had(k)
                    setpref(char(group(k)), char(name(k)), saved{k});
                else
                    TestDispatch.removePreferenceIfPresent(char(group(k)), ...
                        char(name(k)));
                end
            end
        end

        function restorer = isolatedFromThePool()
            %ISOLATEDFROMTHEPOOL Remove every pool rule for one test, then put
            %   them all back.
            %   The pool comes from DATAPOOL and astrobayer/dataPool; the
            %   retired READING_DATA_POOL and referenceSystem/dataFolder are
            %   controlled too, so a test can set them to prove dataPool ignores
            %   them. Restoring only a preference would leave a test's
            %   DATAPOOL in the session for every test after it. An absent
            %   variable is restored as absent (unsetenv), not as an empty one.
            preferences = TestDispatch.preferenceRestorer();
            [group, name] = TestDispatch.poolPreferences();
            for k = 1:numel(group)
                TestDispatch.removePreferenceIfPresent(char(group(k)), char(name(k)));
            end
            variable = ["DATAPOOL", "READING_DATA_POOL"];
            hadVariable = isenv(variable);
            previousValue = strings(size(variable));
            for k = 1:numel(variable)
                previousValue(k) = string(getenv(variable(k)));
            end
            unsetenv(variable);
            restorer = {preferences, onCleanup(@() TestDispatch.restoreVariables( ...
                variable, hadVariable, previousValue))};
        end

        function listing = folderListing(folder)
            %FOLDERLISTING Sorted names in a folder, to show nothing was written.
            entry = dir(folder);
            listing = sort(string({entry.name}));
        end

        function restoreVariables(variable, hadVariable, previousValue)
            %RESTOREVARIABLES The environment half of isolatedFromThePool.
            for k = 1:numel(variable)
                if hadVariable(k)
                    setenv(variable(k), previousValue(k));
                else
                    unsetenv(variable(k));
                end
            end
        end

        function removePreferenceIfPresent(group, name)
            %REMOVEPREFERENCEIFPRESENT Discard a preference without failing.
            %   A teardown that throws turns a passing test red for a reason
            %   that has nothing to do with what it asserted.
            if ispref(group, name)
                rmpref(group, name);
            end
        end

        function removeIfPresent(folder)
            %REMOVEIFPRESENT Delete a scratch folder without failing the test.
            %   A teardown that throws turns a passing test red for a reason
            %   that has nothing to do with what it asserted.
            if isfolder(folder)
                [~, ~] = rmdir(folder, 's');
            end
        end

        function openId = openFileIds()
            %OPENFILEIDS Identifiers of all open files, across releases.
            %   Mirrors the shim in teardownReferenceSystem: fopen('all') was
            %   removed in R2025a and raises on R2026a; openedFiles replaced it
            %   in R2024a. Duplicated here rather than exported, because a
            %   release shim is not part of the toolbox's interface and a test
            %   helper is the right place for the second copy.
            if isempty(which('openedFiles'))
                openId = reshape(fopen('all'), 1, []);
            else
                openId = reshape(openedFiles(), 1, []);
            end
        end

        function restoreEnvironment(previousFolder, previousPath)
            %RESTOREENVIRONMENT Undo everything teardownReferenceSystem changes.
            %   It changes the current folder, the search path and the loaded
            %   MEX. The first two must come back or every later test in the
            %   suite runs somewhere else; the third reloads itself on demand.
            path(previousPath);
            cd(previousFolder);
        end


        function matches = whichAll(name)
            %WHICHALL which(name, '-all') normalised to a cell array of char.
            matches = which(name, '-all');
            if ischar(matches)
                matches = {matches};
            end
            matches = matches(:);
        end

        function repeatConversion(point, callCount)
            %REPEATCONVERSION One point through the dispatcher, many times over.
            %   A loop rather than one vectorised call: the quantity being
            %   measured is the PER-CALL overhead, which vectorising is exactly
            %   what hides.
            for k = 1:callCount
                referenceSystem.convertCoordinates(point, "ITRS", "GEODETIC");
            end
        end

        function deleteIfPresent(fileName)
            %DELETEIFPRESENT Delete a file only if it exists, to keep cleanup quiet.
            if isfile(fileName)
                delete(fileName);
            end
        end

        function isReachable = isPathReachable(entries)
            %ISPATHREACHABLE True for which-entries that are callable unqualified.
            %   A file inside a +namespace or @class folder is not on the MATLAB
            %   path, so it neither shadows nor is shadowed by an exported name.
            if isempty(entries)
                isReachable = false(size(entries));
                return
            end
            isReachable = ~contains(entries, string(filesep)+"+") & ...
                ~contains(entries, string(filesep)+"@");
        end

        function description = describeList(items)
            %DESCRIBELIST Join a string list into one scalar, empty list included.
            if isempty(items)
                description = "none";
            else
                description = join(items(:), "; ");
            end
        end

        function code = codeOnly(sourceText)
            %CODEONLY Executable text of a file: comments removed, literals blanked.
            %   Character and string literals keep their quotes but lose their
            %   contents, so a function name mentioned in an error message is not
            %   mistaken for a call. Block comments are not used anywhere in this
            %   toolbox and are not handled.
            sourceLine = split(string(sourceText), newline);
            sourceLine(startsWith(strip(sourceLine), "%")) = "";
            for k = 1:numel(sourceLine)
                sourceLine(k) = TestDispatch.codeOnlyLine(sourceLine(k));
            end
            code = join(sourceLine, newline);
        end

        function codeLine = codeOnlyLine(oneLine)
            %CODEONLYLINE Cut one line at its comment and blank out its literals.
            character = char(oneLine);
            inCharLiteral = false;
            inStringLiteral = false;
            cutAt = 0;

            % A doubled quote inside a literal is an escaped quote, not its
            % end. Until 7.2.0 it closed the literal, the second quote then read
            % as a transpose, and the rest of an error message was scanned as
            % code: convertCoordinates' "''Inverse'' option of applyRotation"
            % was reported as an unqualified call.
            escaped = false;
            for k = 1:numel(character)
                if escaped
                    character(k) = ' ';
                    escaped = false;
                elseif inCharLiteral
                    if character(k) == '''' && k < numel(character) && ...
                            character(k + 1) == ''''
                        character(k) = ' ';
                        escaped = true;
                    else
                        inCharLiteral = character(k) ~= '''';
                        if inCharLiteral
                            character(k) = ' ';
                        end
                    end
                elseif inStringLiteral
                    if character(k) == '"' && k < numel(character) && ...
                            character(k + 1) == '"'
                        character(k) = ' ';
                        escaped = true;
                    else
                        inStringLiteral = character(k) ~= '"';
                        if inStringLiteral
                            character(k) = ' ';
                        end
                    end
                elseif character(k) == '"'
                    inStringLiteral = true;
                elseif character(k) == ''''
                    inCharLiteral = ~TestDispatch.isTransposeContext(character, k);
                elseif character(k) == '%'
                    cutAt = k;
                    break
                end
            end

            if cutAt > 0
                codeLine = string(character(1:cutAt-1));
            else
                codeLine = string(character);
            end
        end

        function normalized = normalizePath(rawPath)
            %NORMALIZEPATH Comparable form of a folder name, as setup uses.
            normalized = regexprep(string(rawPath), '[\\/]+$', '');
            if ispc()
                normalized = lower(normalized);
            end
        end

        function isTranspose = isTransposeContext(character, k)
            %ISTRANSPOSECONTEXT True if a quote directly follows a value.
            if k == 1
                isTranspose = false;
                return
            end
            previous = character(k-1);
            isTranspose = isstrprop(previous, 'alphanum') || ...
                any(previous == '_)]}.''');
        end

    end


    methods (Test, TestTags = {'provenance'})

        function toolbox_provenance_everyFunctionHasTheMandatoryCategories(testCase)
            % THE TEST GUIDELINES ASK FOR FOUR CATEGORIES PER FUNCTION, AND
            % UNTIL THIS TEST EXISTED NOTHING COUNTED THEM. Each layer suite is
            % green on its own, and a function with no reference literal is
            % invisible in a per-layer count: the shortfall appears only when
            % the package and the whole suite are read together. The audit that
            % produced this test found 46 of 81 functions short of at least one
            % category and two with no coverage at all, after nine green runs.
            %
            % A function counts as exercised by a category when a test method
            % carrying that tag CALLS it, directly or through one static helper.
            % Counting calls rather than method names is deliberate:
            % sphericalToCartesian is exercised by a round trip named for
            % cartesianToSpherical, and that is real coverage.
            %
            % THE INSTRUMENT MEASURES EXERCISE, NOT INTENT, and therefore
            % reports a FLOOR on the gap rather than a ceiling. A reference test
            % that builds its epoch with mjdToEpoch credits mjdToEpoch with
            % reference coverage it did not earn. Tightening that would need the
            % test to declare its subject, which is a second authority beside
            % the method name; the weaker measure is kept because it cannot
            % produce a false alarm, only a missed one.
            required = ["contract", "reference", "precision"];
            coverage = testCase.CategoryCoverageMap;
            exemption = TestDispatch.categoryExemptions();
            exported = testCase.exportedNames();

            offence = strings(0, 1);
            for k = 1:numel(exported)
                name = exported(k);
                seen = TestDispatch.lookupCoverage(coverage, name);
                excused = TestDispatch.exemptCategories(exemption, name);
                missing = setdiff(setdiff(required, seen), excused);
                if ~isempty(missing)
                    offence(end+1, 1) = name + " lacks " + ...
                        join(missing, ", "); %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(offence, "Functions short of a mandatory " + ...
                "section D.1 category: " + TestDispatch.describeList(offence));
        end

        function toolbox_provenance_noCategoryExemptionIsStale(testCase)
            % AN EXEMPTION LIST ROTS INTO A DUMPING GROUND UNLESS SOMETHING
            % OBJECTS WHEN AN ENTRY STOPS BEING NEEDED. Every entry claims that
            % the category cannot be written for that function; the moment a
            % test proves otherwise the claim is false and the entry must go,
            % or the list starts licensing the gaps it was meant to bound.
            %
            % It also refuses an exemption for a function that does not exist,
            % which is what a rename leaves behind.
            coverage = testCase.CategoryCoverageMap;
            exemption = TestDispatch.categoryExemptions();
            exported = testCase.exportedNames();
            offence = strings(0, 1);

            for k = 1:numel(exemption)
                name = string(exemption(k).name);
                if ~any(exported == name)
                    offence(end+1, 1) = name + " is exempted and does not exist"; %#ok<AGROW>
                    continue
                end
                seen = TestDispatch.lookupCoverage(coverage, name);
                overtaken = intersect(string(exemption(k).exempt), seen);
                if ~isempty(overtaken)
                    offence(end+1, 1) = name + " is exempted from " + ...
                        join(overtaken, ", ") + " and now has it"; %#ok<AGROW>
                end
                testCase.verifyNotEmpty(char(exemption(k).why), ...
                    name + " is exempted without a stated reason.");
            end

            testCase.verifyEmpty(offence, "Stale category exemptions: " + ...
                TestDispatch.describeList(offence));
        end

        function toolbox_provenance_disabledWarningsAndLastwarn(testCase)
            % THE MEASUREMENT AN EARLIER RUN ASKED FOR, TAKEN DELIBERATELY INSTEAD OF
            % THEORISED ABOUT. WarningRecordingPlugin clears lastwarn before
            % each method and reads it after, and its help states that a test
            % which deliberately exercises a warning path suppresses it with
            % warning('off', id) and "correctly never appears" in the report.
            % One run contradicted that: a test with the identifier switched
            % off appeared in WARNINGS anyway.
            %
            % THE ANSWER WAS ALREADY WRITTEN DOWN, SIXTY LINES AWAY, IN
            % CAPITALS. WarningRecordingPlugin's help has long said:
            % "SUPPRESSING A WARNING DOES NOT HIDE IT FROM lastwarn, and
            % the first run of this plugin is what established that", together
            % with the rule that replaces it - a test which raises a warning
            % deliberately CONSUMES it by registering
            % onCleanup(@() lastwarn('', '')). I read that run's WARNINGS
            % section, formed a hypothesis, called it an open question across
            % two revisions and never opened the file, with the source in the
            % same folder.
            %
            % THE PROBE STAYS, BECAUSE THE MEASUREMENT IS WORTH HAVING EVEN
            % THOUGH THE QUESTION WAS NOT OPEN. What it now asserts is the
            % measured behaviour rather than the plugin's retracted claim: a
            % disabled warning DOES update lastwarn on this release, and if a
            % future release changes that, the rule above stops being
            % necessary and this test is what will say so. A later run measured
            % "updates when off: true, when on: true".
            probeId = 'referenceSystem:testDispatch:lastwarnProbe';
            previousState = warning('off', probeId);
            restoreState = onCleanup(@() warning(previousState));
            % THE DOCUMENTED CONSUMING FORM, AND A CLEANUP RATHER THAN A
            % TRAILING STATEMENT so that it fires on pass, on failure and on a
            % filtered assumption alike - which a trailing lastwarn('') does
            % not, and that is the whole reason the plugin's help specifies a
            % cleanup.
            consumeWarning = onCleanup(@() lastwarn('', ''));

            lastwarn('');
            warning(probeId, 'Probe for the disabled-warning question.');
            [~, disabledId] = lastwarn;
            updatesWhenOff = string(disabledId) == string(probeId);

            warning('on', probeId);
            lastwarn('');
            warningState = warning('off', 'all');       % keep the console clean
            warning(probeId, 'Probe for the disabled-warning question.');
            warning(warningState);
            [~, enabledId] = lastwarn;
            updatesWhenOn = string(enabledId) == string(probeId);

            testCase.log(1, TestPerformance.noteRecord("lastwarn probe", ...
                "updates when off: " + string(updatesWhenOff) + ...
                ", when on: " + string(updatesWhenOn), ...
                "WarningRecordingPlugin assumes off means invisible"));

            % THE ASSERTION IS THE PLUGIN'S CONTRACT, NOT THE LANGUAGE'S
            % BEHAVIOUR. If a disabled warning does update lastwarn, the
            % help of WarningRecordingPlugin is wrong and the tests that rely
            % on suppression need the lastwarn('') that TestEphemeris already
            % carries. Failing here says exactly that, which is more useful
            % than a green run and an unexplained row in WARNINGS.
            % THE MEASURED FACT IS THE ASSERTION, AND IT IS A REGRESSION
            % GUARD ON A LANGUAGE BEHAVIOUR THIS SUITE DEPENDS ON. Seven test
            % methods suppress a warning; every one of them relies on the
            % consuming cleanup because suppression alone does not hide the
            % warning from the plugin. If a release ever makes 'off' also
            % clear lastwarn, this fails, and the cleanups become optional
            % rather than load-bearing - which is worth being told.
            testCase.verifyTrue(updatesWhenOff, ...
                ['A disabled warning no longer updates lastwarn. That is a ', ...
                'change in MATLAB, not a defect here: the consuming ', ...
                'cleanups in seven test methods are then no longer ', ...
                'required, and WarningRecordingPlugin''s help should be ', ...
                'revised back.']);
            testCase.verifyTrue(updatesWhenOn, ...
                'An ENABLED warning did not update lastwarn at all.');
        end

        function toolbox_provenance_noFileReSplitsTheVersionAuthority(testCase)
            % THE GUARD A BROKEN REPORT PAID FOR. runTestSuite composed its report
            % title as extractBefore(helpTag, " | "), which was correct only
            % while the toolbox name, the version and the model shared one
            % string with a separator in it. That string was split in two, the
            % separator went with it, extractBefore returned <missing>, and
            % fprintf refused the ENTIRE report array - a green run of 577
            % tests wrote no report at all.
            %
            % toolboxVersion is the single authority for these values.
            % A caller that takes a SUBSTRING of one of them has silently made
            % itself a second authority, and it will keep agreeing with the
            % first until the day the composition changes - which is precisely
            % when nobody is looking for it. The fields are already separate;
            % ask for the one you want.
            %
            % Scanned on code only, so the sentence in this comment and the one
            % in runTestSuite.m explaining the defect are not findings.
            forbidden = "(extractBefore|extractAfter|strtok|split|erase|" + ...
                "regexp|regexprep)\s*\(\s*[A-Za-z0-9_.]*\.(helpTag|versionTag)\b";
            packageFile = dir(fullfile(testCase.packageFolder(), '*.m'));
            offence = strings(0, 1);

            for k = 1:numel(packageFile)
                fileName = string(packageFile(k).name);
                code = TestDispatch.codeOnly(string(fileread( ...
                    fullfile(packageFile(k).folder, fileName))));
                if ~isempty(regexp(code, forbidden, 'once'))
                    offence(end+1, 1) = fileName + ...
                        " takes a substring of a toolboxVersion tag instead " + ...
                        "of reading the field it wants"; %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(offence, "Files re-splitting the version " + ...
                "authority: " + TestDispatch.describeList(offence));
        end

        function toolbox_provenance_noContractExemptionSurvivesAnArgumentsBlock(testCase)
            % noCategoryExemptionIsStale catches an
            % exemption that HAS BECOME false. Nothing caught one that was
            % false the day it was written, and a re-read of the whole list
            % found two of sixteen in that state - buildMex and
            % downloadEop, both exempted from contract, both refusing an
            % invalid argument in microseconds without entering their bodies.
            %
            % THE RULE IS MECHANICAL AND HAS NO JUDGEMENT IN IT: a function
            % with an arguments block has a rejection path, a rejection path
            % runs before the body, and a test that drives it costs nothing
            % whatever the body would have cost. So contract may not be
            % exempted for such a function, and every function in this package
            % has an arguments block by the coding standard.
            %
            % It does not attempt the same rule for reference or precision,
            % because those genuinely can be impossible - a function that
            % computes nothing has nothing to check against anything. The
            % narrow rule is the one that can be enforced without argument.
            exemption = TestDispatch.categoryExemptions();
            offence = strings(0, 1);

            for k = 1:numel(exemption)
                if ~any(string(exemption(k).exempt) == "contract")
                    continue
                end
                name = string(exemption(k).name);
                file = fullfile(testCase.packageFolder(), name + ".m");
                if ~isfile(file)
                    continue          % the staleness test reports this one
                end
                code = TestDispatch.codeOnly(string(fileread(file)));
                if ~isempty(regexp(code, '^\s*arguments\s*$', 'lineanchors', 'once'))
                    offence(end+1, 1) = name + ...
                        " is exempted from contract and has an arguments " + ...
                        "block, so an invalid call is refused before its " + ...
                        "body runs and a contract test costs nothing"; %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(offence, "Contract exemptions that an " + ...
                "arguments block refutes: " + TestDispatch.describeList(offence));
        end

        function toolbox_provenance_onlyReadEphemerisFurnishesKernels(testCase)
            % NO LEAPSECONDS KERNEL, AS A STATIC GUARD, AND IT LIVES HERE BECAUSE OF
            % WHERE IT FAILED. Written in TestEphemeris it used a plain
            % contains() and matched the words "cspice_furnsh" in a COMMENT in
            % downloadKernels.m - one sentence explaining why a partial
            % transfer is dangerous - and reported a single-wrapper violation that did not
            % exist. A guard that cannot tell a call from a mention will be
            % switched off the first time it is wrong about something
            % important. TestDispatch owns codeOnly, which blanks comments and
            % string literals, and owns the other package-wide static checks,
            % so the guard belongs beside them rather than beside the functions
            % it polices.
            %
            % Furnishing a leapseconds kernel would install a second
            % leap-second authority beside leapSecondTable, silently: the two
            % agree until a leapSecondTable("load") override is installed and
            % SPICE does not see it. The design permits exactly one wrapper.
            packageFolder = fullfile(testCase.toolboxRoot(), '+referenceSystem');
            candidateFile = dir(fullfile(packageFolder, '**', '*.m'));

            offence = strings(0, 1);
            for k = 1:numel(candidateFile)
                fileName = string(candidateFile(k).name);
                code = TestDispatch.codeOnly(fileread(fullfile( ...
                    candidateFile(k).folder, fileName)));
                if contains(code, "cspice_furnsh")
                    offence(end+1, 1) = fileName; %#ok<AGROW>
                end
            end

            testCase.verifyEqual(sort(offence), "readEphemeris.m", ...
                "cspice_furnsh belongs in readEphemeris and nowhere else " + ...
                "(decision D26). Found in: " + ...
                TestDispatch.describeList(offence));
        end

        function toolbox_provenance_everyToleranceCarriesAJustification(testCase)
            % A tolerance is a
            % claim about which error dominates, so every one of them carries a
            % comment naming the algorithmic quantity it bounds. This is the
            % last point at which a bare number can be caught cheaply.
            %
            % WHAT THIS CAN AND CANNOT CHECK, stated plainly rather than
            % implied: it asserts that a method containing a numeric tolerance
            % also contains a comment. It cannot judge whether the comment is
            % true, or whether it names the right quantity. That remains a
            % review obligation, and a bound is changed only after its
            % residual is split by cause. What the check does buy is the floor: a tolerance with no
            % sentence beside it is a number nobody has had to justify, and 45
            % methods were in that state when the check was written.
            offence = testCase.methodsWithAnUnjustifiedTolerance();

            testCase.verifyEmpty(offence, "Test methods asserting a tolerance " + ...
                "with no comment in the method: " + ...
                TestDispatch.describeList(offence));
        end

        function toolbox_provenance_noToleranceIsJustifiedByEopMagnitude(testCase)
            % A TEST GUIDELINE, IN THE ONE FORM THAT IS MECHANICALLY CHECKABLE.
            % "A tolerance justified by EOP magnitudes is a defect" - it passes
            % a broken algorithm and must be re-argued every time the EOP series
            % improves. The phrasing that does this is recognisable: a comment
            % that mentions the EOP error and then concedes the point instead of
            % naming an algorithmic quantity.
            %
            % THE PHRASES ARE LISTED IN THE ARRAY BELOW AND NOWHERE ELSE, not
            % even as an example in this comment. A scanner that quotes its own
            % targets matches itself, and the first draft of this test did.
            %
            % The scan is deliberately narrow. A comment may mention EOP for
            % perfectly good reasons - interpolateEop's own tests must - so only
            % the concessive forms are refused, and the test names the line it
            % objects to rather than the method, because that is what has to be
            % rewritten.
            concession = ["about the eop error anyway", "eop error anyway", ...
                "dominated by the eop", "eop dominates anyway", ...
                "within the eop error", "no better than the eop"];
            offence = testCase.commentsMatching(concession);

            testCase.verifyEmpty(offence, "Tolerances justified by EOP " + ...
                "magnitude rather than by an algorithmic quantity: " + ...
                TestDispatch.describeList(offence));
        end

    end

    methods (Test, TestTags = {'speed'})

        function convertCoordinates_speed_manySinglePointCalls(testCase)
            % THE WORKLOAD THE N = 1e6 BENCHMARK CANNOT SEE. Graph construction
            % is a FIXED cost per call, so at a million points it hides under
            % two per cent of the leg and at one point it is the entire call.
            % Before a later change the graph was rebuilt every time, at 2 to 3 ms
            % on GLNXA64 and 20 to 39 ms on PCWIN64, so a loop over ten
            % thousand single-point conversions - a per-station or per-epoch
            % pipeline, which is an ordinary thing to write - spent between
            % twenty seconds and six minutes assembling the same 194 edges.
            %
            % A THOUSAND CALLS ARE TIMED TOGETHER because one is too fast to
            % measure and it is the PER-CALL cost that regressed. The first
            % call of the session still pays the build; at a thousand calls
            % that is under four per cent of the budget below.
            %
            % 1.7 s, AND THIS IS THE ONE TARGET IN THE SUITE THAT THE
            % RE-DERIVATION LOOSENS. Every other row was a prediction or a bound
            % far above what the code costs; this one was set from the only
            % host then measured, GLNXA64 at 0.445 s, and explicitly HELD at
            % 1.0 s rather than tightened, because the design predicted that
            % PCWIN64 would be several times slower at exactly this kind of
            % work - a 194-edge path search repeated a thousand times.
            %
            % THE PREDICTION IS NOW MEASURED AND IT WAS RIGHT. PCWIN64 costs
            % 0.837884 s, the slowest of three medians, which is 1.88x the
            % GLNXA64 figure the 1.0 s was built on. The rule is twice the
            % slowest host measured, so the target is 1.7 s, and the row stops
            % sitting at 0.84 of its own budget where any busy minute on the
            % runner raises a warning about the machine rather than the code.
            % See the class help of TestPerformance for the runs and the rule.
            targetSeconds = 1.7;
            callCount = 1000;
            point = [4075532.4772, 931770.2186, 4801623.4210];

            % FIVE REPETITIONS, AND THE HARD ASSERTION IS ON THE FASTEST
            % One run measured this row at 5.27 s against 0.74 s in
            % the two runs either side of it, on the same host and the same MEX
            % binary, while every other benchmark stayed inside 0.7x to 1.5x.
            % Another run did the same thing to rotationItrsToGcrs and left this row
            % alone. A regression does not move between tests between runs.
            %
            % External load can only ADD time, so the fastest repetition is the
            % honest estimate of what the code costs and the median is the
            % honest report of what the machine did. The failure is asserted on
            % the first and the warning is raised on the second, so a spike
            % informs without stopping the suite and a real regression - which
            % moves both - still fails.
            [medianSeconds, fastestSeconds] = TestPerformance.medianDuration(@() ...
                TestDispatch.repeatConversion(point, callCount), 5);

            testCase.log(matlab.unittest.Verbosity.Concise, ...
                TestPerformance.benchmarkRecord("convertCoordinates(N=1, 1000 calls)", ...
                callCount, medianSeconds, targetSeconds, fastestSeconds));
            if medianSeconds > targetSeconds
                warning('referenceSystem:test:slowerThanTarget', ...
                    ['%d single-point conversions took %.3f s against %.3f s ', ...
                    '(fastest of five %.3f s; a normal fastest with a slow ', ...
                    'median is the machine, not the toolbox).'], ...
                    callCount, medianSeconds, targetSeconds, fastestSeconds);
            end
            testCase.verifyLessThan(fastestSeconds, 5 * targetSeconds);
        end

        function convertCoordinates_speed_oneMillionPoints(testCase)
            % THE DISPATCHER HAD NO BENCHMARK AT FIRST, so the cost of routing
            % had never appeared in a report. The design target is 1.0 s for
            % the ITRS to GEODETIC edge at N = 1e6: the leg
            % itself is cartesianToGeodetic at 0.3 s, and the remaining 0.7 s is
            % the allowance for graph construction, path search and option
            % validation. If the measured figure sits near the leg's own target
            % the routing is free; if it sits near the whole budget, the graph
            % is being rebuilt per call, which is what an early run suggested when
            % convertCoordinates_contract_everyPublishedEdgeExecutes took 7.6 s
            % for about twenty calls.
            % 0.15 s, RE-DERIVED FROM THE SLOWEST OF THREE
            % MEASURED MEDIANS, 0.073529 s - see the class help of
            % TestPerformance for the runs and the rule. It replaces an older
            % 0.30 s, twice the 0.124 s an earlier host measured.
            % THE ROUTING IS STILL ESSENTIALLY FREE AT THIS SIZE, and this pair
            % of rows is now the cleanest evidence of it in the report: the
            % bare cartesianToGeodetic leg measures 0.074467 s on the same runs
            % and lands on the same 0.15 s target. The 194-edge graph is still
            % rebuilt per call and at N = 1e6 still amortises away. It is NOT
            % free at small N, which is why everyPublishedEdgeExecutes remains
            % among the slower tests and why the thousand-call row above exists.
            targetSeconds = 0.15;
            point = TestPerformance.earthFixedCloud(1000000);

            medianSeconds = TestPerformance.medianDuration(@() ...
                referenceSystem.convertCoordinates(point, "ITRS", "GEODETIC"), 3);

            testCase.log(matlab.unittest.Verbosity.Concise, ...
                TestPerformance.benchmarkRecord("convertCoordinates(ITRS>GEODETIC)", ...
                1000000, medianSeconds, targetSeconds));
            if medianSeconds > targetSeconds
                warning('referenceSystem:test:slowerThanTarget', ...
                    'convertCoordinates took %.3f s against a %.3f s target.', ...
                    medianSeconds, targetSeconds);
            end
            % A benchmark warns at the target and fails at five
            % times it, because the target is a property of the machine while a
            % fivefold miss is a property of the code.
            testCase.verifyLessThan(medianSeconds, 5 * targetSeconds);
        end

    end

    methods (Test, TestTags = {'contract'})

        function buildDocumentation_contract_writesAPageAndReportsWhatItDid(testCase)
            % THIS IS THE FIRST TEST THAT ACTUALLY RUNS THE GENERATOR. Before
            % it the shipped reference page was produced by an
            % equivalent parse outside MATLAB, and the MATLAB generator had
            % never executed - code that has never run is code nobody has
            % tested. It survived two green runs because nothing called it.
            % Setup now calls it on every fresh clone, so a defect here would
            % greet every new user.
            %
            % The page goes to a temporary file and the search step is not
            % requested, so the test neither touches the shipped documentation
            % nor pays for builddocsearchdb.
            outputFile = string(tempname) + ".html";
            cleaner = onCleanup(@() TestDispatch.deleteIfPresent(outputFile));

            report = referenceSystem.buildDocumentation('Output', outputFile, ...
                'Steps', "reference", 'Force', true);

            testCase.verifyEqual(report.referenceAction, "written");
            testCase.verifyEqual(report.searchAction, "skipped", ...
                'A step that was not requested must not report as done.');
            testCase.assertTrue(isfile(outputFile), 'No page was written.');

            pageText = lower(string(fileread(outputFile)));
            exported = testCase.exportedNames();
            quote = char(34);
            present = arrayfun(@(name) contains(pageText, ...
                "id=" + quote + lower(name) + quote), exported);
            testCase.verifyEmpty(exported(~present), ...
                "The generator omitted: " + ...
                TestDispatch.describeList(exported(~present)));
        end

        function buildDocumentation_contract_isCurrentOnASecondCall(testCase)
            % Idempotence is what makes it safe for setup to call this on every
            % session start. The second call must find the page current and do
            % nothing, or a startup.m that runs setup would reparse eighty help
            % blocks every morning.
            outputFile = string(tempname) + ".html";
            cleaner = onCleanup(@() TestDispatch.deleteIfPresent(outputFile));
            referenceSystem.buildDocumentation('Output', outputFile, ...
                'Steps', "reference", 'Force', true);

            second = referenceSystem.buildDocumentation('Output', outputFile, ...
                'Steps', "reference");

            testCase.verifyEqual(second.referenceAction, "current", ...
                'The generator rewrote a page that was already newer.');
        end

        function buildDocumentation_contract_refusesAnAbsentToolboxRoot(testCase)
            testCase.verifyError(@() referenceSystem.buildDocumentation( ...
                'ToolboxRoot', string(tempname)), ...
                'referenceSystem:buildDocumentation:packageNotFound');
        end

    end

    methods (Access = private)

        function file = testFiles(testCase)
            %TESTFILES Every test class of the suite, as dir entries.
            file = dir(fullfile(testCase.toolboxRoot(), 'tests', 'Test*.m'));
        end

        function coverage = categoryCoverage(testCase)
            %CATEGORYCOVERAGE Package function name to the category tags exercising it.
            %   One pass over every test class records, per method, its tags,
            %   the referenceSystem.* names it calls and the sibling test
            %   methods it calls. A second pass resolves ONE level of helper
            %   indirection, which is what cookbookRotationWithInfo and
            %   TestOrbit.epochAt need and is as deep as the suite goes.
            source = testCase.SuiteSource;
            methodKey = strings(0, 1);
            methodTag = {};
            methodPackageCall = {};
            methodHelperCall = {};

            for f = 1:numel(source)
                className = source(f).className;
                sourceLine = source(f).line;
                activeTag = strings(0, 1);
                inMethod = false;

                for k = 1:numel(sourceLine)
                    oneLine = char(sourceLine(k));

                    header = regexp(oneLine, '^\s*methods\s*\((.*)\)', ...
                        'tokens', 'once');
                    if ~isempty(header)
                        inMethod = false;
                        activeTag = TestDispatch.tagsOfHeader(header{1});
                        continue
                    end

                    signature = regexp(oneLine, ...
                        '^\s*function\s+(?:[^=]*=\s*)?(\w+)\s*\(', 'tokens', 'once');
                    if ~isempty(signature)
                        methodKey(end+1, 1) = className + "/" + ...
                            string(signature{1}); %#ok<AGROW>
                        methodTag{end+1, 1} = activeTag; %#ok<AGROW>
                        methodPackageCall{end+1, 1} = strings(0, 1); %#ok<AGROW>
                        methodHelperCall{end+1, 1} = strings(0, 1); %#ok<AGROW>
                        inMethod = true;
                        continue
                    end

                    if ~inMethod
                        continue
                    end
                    code = char(TestDispatch.codeOnlyLine(string(oneLine)));
                    index = numel(methodKey);
                    % Indexed assignment at a computed index, not an append; nothing to preallocate.
                    methodPackageCall{index} = union( ...
                        methodPackageCall{index}(:), ...
                        TestDispatch.capturedNames(code, 'referenceSystem\.(\w+)')); %#ok<AGROW>
                    % Indexed assignment at a computed index, not an append; nothing to preallocate.
                    methodHelperCall{index} = union( ...
                        methodHelperCall{index}(:), ...
                        TestDispatch.capturedNames(code, '(\w+)\s*\(')); %#ok<AGROW>
                end
            end

            % Bare method name to the indices carrying it. Built once: resolving
            % by a linear search per helper call is quadratic in the suite size,
            % and the suite is the thing that grows.
            indexOfName = containers.Map('KeyType', 'char', 'ValueType', 'any');
            for index = 1:numel(methodKey)
                bare = char(extractAfter(methodKey(index), "/"));
                if isKey(indexOfName, bare)
                    indexOfName(bare) = [indexOfName(bare), index];
                else
                    indexOfName(bare) = index;
                end
            end

            coverage = containers.Map('KeyType', 'char', 'ValueType', 'any');
            for index = 1:numel(methodKey)
                tag = methodTag{index};
                if isempty(tag)
                    continue
                end
                called = methodPackageCall{index}(:);
                helper = methodHelperCall{index};
                for h = 1:numel(helper)
                    bare = char(helper(h));
                    if ~isKey(indexOfName, bare)
                        continue
                    end
                    for sibling = indexOfName(bare)
                        called = union(called, methodPackageCall{sibling}(:));
                    end
                end
                for c = 1:numel(called)
                    key = char(called(c));
                    if isKey(coverage, key)
                        coverage(key) = union(coverage(key), tag(:));
                    else
                        coverage(key) = tag(:);
                    end
                end
            end
        end

        function offence = methodsWithAnUnjustifiedTolerance(testCase)
            %METHODSWITHANUNJUSTIFIEDTOLERANCE Methods asserting a bound with no comment.
            source = testCase.SuiteSource;
            offence = strings(0, 1);

            for f = 1:numel(source)
                className = source(f).className;
                sourceLine = source(f).line;
                current = "";
                hasComment = false;
                hasTolerance = false;

                for k = 1:numel(sourceLine)
                    oneLine = char(sourceLine(k));
                    signature = regexp(oneLine, ...
                        '^\s*function\s+(?:[^=]*=\s*)?(\w+)\s*\(', 'tokens', 'once');
                    if ~isempty(signature)
                        if hasTolerance && ~hasComment
                            offence(end+1, 1) = current; %#ok<AGROW>
                        end
                        current = className + "/" + string(signature{1});
                        hasComment = false;
                        hasTolerance = false;
                        continue
                    end
                    if current == ""
                        continue
                    end
                    if ~isempty(regexp(oneLine, '^\s*%', 'once'))
                        hasComment = true;
                    end
                    if contains(string(oneLine), "'AbsTol'") || ...
                            contains(string(oneLine), "'RelTol'")
                        hasTolerance = true;
                    end
                end

                if hasTolerance && ~hasComment
                    offence(end+1, 1) = current; %#ok<AGROW>
                end
            end
        end

        function offence = commentsMatching(testCase, phrase)
            %COMMENTSMATCHING Comment lines of the suite containing any phrase given.
            source = testCase.SuiteSource;
            offence = strings(0, 1);

            for f = 1:numel(source)
                fileName = source(f).fileName;
                sourceLine = source(f).line;
                for k = 1:numel(sourceLine)
                    if isempty(regexp(char(sourceLine(k)), '^\s*%', 'once'))
                        continue
                    end
                    if any(contains(lower(sourceLine(k)), phrase))
                        offence(end+1, 1) = fileName + " line " + k + ...
                            ": " + strip(sourceLine(k)); %#ok<AGROW>
                    end
                end
            end
        end

    end

    methods (Static, Access = private)

        function tag = tagsOfHeader(headerText)
            %TAGSOFHEADER The TestTags of one methods block header, empty if not a test.
            if ~contains(string(headerText), "Test")
                tag = strings(0, 1);
                return
            end
            tag = TestDispatch.capturedNames(headerText, '''([a-z]+)''');
        end

        function name = capturedNames(text, pattern)
            %CAPTUREDNAMES Every first capture of a pattern, as a string column.
            token = regexp(text, pattern, 'tokens');
            if isempty(token)
                name = strings(0, 1);
                return
            end
            name = string(cellfun(@(c) c{1}, token, 'UniformOutput', false));
            name = name(:);
        end

        function seen = lookupCoverage(coverage, name)
            %LOOKUPCOVERAGE The tags recorded for a function, empty where none are.
            if isKey(coverage, char(name))
                seen = coverage(char(name));
                seen = seen(:);
            else
                seen = strings(0, 1);
            end
        end

        function excused = exemptCategories(exemption, name)
            %EXEMPTCATEGORIES The categories one function is excused from.
            excused = strings(0, 1);
            for k = 1:numel(exemption)
                if string(exemption(k).name) == name
                    excused = string(exemption(k).exempt);
                    excused = excused(:);
                    return
                end
            end
        end

        function exemption = categoryExemptions()
            %CATEGORYEXEMPTIONS Functions for which a category cannot be written.
            %   EVERY ENTRY IS A CLAIM THAT THE TEST IS IMPOSSIBLE, NOT THAT IT
            %   IS INCONVENIENT, and the companion test refuses an entry whose
            %   category has since been covered. Two shapes recur. A function
            %   that reports the state of this machine or of this toolbox has no
            %   external authority to be checked against and no computed
            %   quantity whose precision could be asserted. A function that
            %   returns published constants verbatim has a reference test and
            %   nothing for a precision test to round-trip.
            %   THREE PROPOSED ENTRIES WERE WITHDRAWN BEFORE DELIVERY because
            %   the companion staleness test found coverage that already
            %   existed: mexInfo, attitudeConvention and leapSecondTable. One of
            %   those three, mexInfo, is credited through calls that appear only
            %   inside assume guards, which is the instrument's documented floor
            %   property showing itself. The entry was removed anyway: a stale
            %   exemption is worse than an over-generous count, because it
            %   licenses a gap permanently while the count merely misses one.
            exemption = struct('name', {}, 'exempt', {}, 'why', {});

            exemption(end+1) = TestDispatch.exemption("optionSet", ...
                ["reference" "precision"], ...
                "The front of the options standard (rev. 1.285) completes a " + ...
                "struct of choices: no external authority to check it against and " + ...
                "no computed quantity; the common engine has its own suite, " + ...
                "tOptionsEngine.");

            exemption(end+1) = TestDispatch.exemption("writeInterpolant", ...
                "reference", ...
                "Writes this toolbox's own file format. There is no " + ...
                "published file to check the output against; what has to " + ...
                "hold is that the round trip is exact, which the precision " + ...
                "test asserts with AbsTol 0.");
            exemption(end+1) = TestDispatch.exemption("readInterpolant", ...
                "reference", ...
                "Reads this toolbox's own file format; same argument as " + ...
                "writeInterpolant, and the two are only meaningful as a pair.");
            exemption(end+1) = TestDispatch.exemption("mexSourceDigest", ...
                ["reference", "precision"], ...
                "Answers 'did these files change' about this machine's own " + ...
                "sources. There is no published digest of them to check " + ...
                "against, and the value is an arbitrary label whose " + ...
                "numerical precision means nothing - only its equality does, " + ...
                "which is what the contract test asserts.");
            exemption(end+1) = TestDispatch.exemption("dataPool", ...
                "precision", ...
                "Resolves a path on THIS MACHINE. A path is not a computed " + ...
                "quantity whose precision could be round-tripped - only its " + ...
                "equality matters, which the contract tests assert across " + ...
                "set, query and reset. REFERENCE IS NOT EXEMPTED AND WAS " + ...
                "BRIEFLY CLAIMED TO BE: the kernel-backed tests call this " + ...
                "function to find their kernels, so it earns reference " + ...
                "coverage through them, and the staleness companion refused " + ...
                "the wider claim at run 95.");
            exemption(end+1) = TestDispatch.exemption("mexThreads", ...
                "reference", ...
                "Sets a resource limit of this process. There is no published " + ...
                "quantity to check it against; what has to hold is that it " + ...
                "changes no result, which the precision test asserts bit for bit.");
            exemption(end+1) = TestDispatch.exemption("toolboxVersion", ...
                ["reference", "precision"], ...
                "Reports the toolbox's own version and provenance.");
            exemption(end+1) = TestDispatch.exemption("buildDocumentation", ...
                ["reference", "precision"], ...
                "Transforms text and computes nothing, so there is no " + ...
                "published quantity to check against and no precision to " + ...
                "assert. That the page it writes covers the package IS " + ...
                "asserted, by functionReferenceCoversThePackage.");
            % CONTRACT REMOVED FROM THIS EXEMPTION: IT WAS WRONG WHEN WRITTEN,
            % not overtaken. The entry reasoned from an expensive SUCCESS to an
            % impossible test and never asked what a rejected call costs: an
            % arguments block runs before the body, so buildMex('OpenMp', "yes")
            % is refused in microseconds and compiles nothing.
            exemption(end+1) = TestDispatch.exemption("buildMex", ...
                ["reference", "precision"], ...
                "A valid call recompiles 255 sources and takes a minute, so " + ...
                "no test may make one, and there is no published quantity a " + ...
                "compiler invocation could be checked against. Its testable " + ...
                "contract - argument rejection, and that a locked output is " + ...
                "not misreported as an OpenMP failure - is asserted in " + ...
                "TestDispatch, and mexInfo covers the product.");
            exemption(end+1) = TestDispatch.exemption("runTestSuite", ...
                ["reference", "precision"], ...
                "The harness itself; its report format is a contract.");
            exemption(end+1) = TestDispatch.exemption("teardownReferenceSystem", ...
                ["reference", "precision"], ...
                "Reports what holds the folder on this machine.");
            % downloadData replaces downloadKernels and downloadEop. Its
            % reference coverage is the FIPS 180-2 digest every kernel transfer
            % is checked against, driven through an injected Downloader.
            exemption(end+1) = TestDispatch.exemption("downloadData", ...
                "precision", ...
                "Transfers files and computes nothing, so there is no " + ...
                "quantity whose precision could be asserted. A real transfer " + ...
                "needs the network and runs in the realdata tier only.");
            % REFERENCE COVERAGE REMOVED FROM THIS EXEMPTION. It was written
            % with a note: if the suite ever gains an optional kernel-backed
            % tier, a reference test becomes possible and the staleness test
            % will object - which is the intended outcome. That tier was
            % added, the test objected, and
            % this is the exemption retiring on schedule rather than being
            % patched around. Precision stays: readEphemeris still computes
            % nothing whose precision could be asserted.
            exemption(end+1) = TestDispatch.exemption("readEphemeris", ...
                "precision", ...
                "Furnishes kernels and computes nothing, so there is no " + ...
                "quantity whose precision could be asserted. Its reference " + ...
                "coverage arrived with the kernel-backed tier at P23b and " + ...
                "this entry was cut back rather than kept.");
            exemption(end+1) = TestDispatch.exemption("ephemerisBodies", ...
                "precision", ...
                "Returns a registry of published constants verbatim - the " + ...
                "SOFA header accuracy figures and the NAIF identifiers - so " + ...
                "there is nothing for a precision test to round-trip. This " + ...
                "is the second recurring shape named at the head of this " + ...
                "list. Its reference coverage is real: the heliocentric " + ...
                "band test drives every row of the registry.");
            exemption(end+1) = TestDispatch.exemption("dataCatalogue", ...
                "precision", ...
                "Returns a fixed table of published files, sizes and " + ...
                "digests, so there is nothing for a precision test to " + ...
                "round-trip. Its reference test checks the kernel sizes " + ...
                "against the integration intervals of Park et al. (2021).");
            exemption(end+1) = TestDispatch.exemption("timeScale", ...
                ["reference", "precision"], ...
                "A registry of scale names and boolean properties.");
            exemption(end+1) = TestDispatch.exemption("normalizeEpoch", ...
                "reference", ...
                "The canonical form is a section B.3 convention, not a published quantity.");
            exemption(end+1) = TestDispatch.exemption("itrfParameters", ...
                "precision", ...
                "Returns published constants verbatim; convertItrf carries the precision tests.");
            exemption(end+1) = TestDispatch.exemption("geoidUndulation", ...
                "reference", ...
                "No geoid grid is bundled (risk R8), so no published undulation can be asserted.");
        end

        function record = exemption(name, exempt, why)
            %EXEMPTION One row of the exemption table.
            record = struct('name', name, 'exempt', exempt, 'why', why);
        end


    end


    methods (Test, TestTags = {'provenance'})

        function dataCatalogue_provenance_dataPoolSectionSixIsTheCatalogue(testCase)
            % THE DATA-POOL PLAN OF 2026-11-29: docs/DATA_POOL.md section 6 is the
            % same table as the catalogue in code, and a test keeps the two in
            % step. Every row of the section 6.2 table must be a catalogue row
            % with the same folder, file and URL, every catalogue row must be in
            % the table, and every kernel size the table quotes in bytes must be
            % the catalogue's. A prose table no code reads is how the project
            % notes once carried a wrong kernel row for four sessions.
            text = string(fileread(fullfile(testCase.toolboxRoot(), 'docs', ...
                'DATA_POOL.md')));
            section = extractBetween(text, "### 6.2", "### 6.3");
            testCase.assertNotEmpty(section, 'DATA_POOL.md has no section 6.2.');
            line = splitlines(section(1));
            line = line(startsWith(line, "| `"));
            row = regexp(line, ['^\| `(\w+)/` \| `([^`]+)`[^|]*\| (\S+) \| ', ...
                '([^|]*)\|'], 'tokens', 'once');
            row = vertcat(row{:});
            testCase.assertNotEmpty(row, 'No table rows parsed from section 6.2.');

            catalogue = referenceSystem.dataCatalogue();
            documented = row(:, 1) + "/" + row(:, 2) + " " + row(:, 3);
            catalogued = catalogue.Product + "/" + catalogue.File + " " + catalogue.Url;
            testCase.verifyEqual(sort(documented), sort(catalogued), ...
                'Section 6.2 and dataCatalogue() name different files or URLs.');
            for k = 1:size(row, 1)
                quoted = regexp(row(k, 4), '^([\d ]+) B\s*$', 'tokens', 'once');
                if isempty(quoted)
                    continue
                end
                bytes = str2double(erase(quoted, " "));
                testCase.verifyEqual(bytes, catalogue.Bytes(catalogue.File == row(k, 2)), ...
                    row(k, 2) + ": the size in section 6.2 is not the catalogue's.");
            end
        end

        function toolbox_provenance_functionReferenceCoversThePackage(testCase)
            % The function reference is GENERATED, never
            % hand-written, so the risk is not that it is wrong but that it is
            % STALE - a page generated before the last three functions were
            % added looks exactly like a current one.
            %
            % The test asserts coverage, not bytes. Comparing against a freshly
            % generated file would be the stronger check and the wrong one: it
            % would fail on any whitespace difference between the generator's
            % output and the shipped copy, which is not a defect anybody needs
            % told about, and it would make the suite depend on the doc folder
            % being writable.
            referencePage = fullfile(testCase.toolboxRoot(), 'html', ...
                'referenceSystem_functionReference.html');
            testCase.assumeTrue(isfile(referencePage), ...
                'The generated function reference is not present.');
            pageText = string(fileread(referencePage));
            exported = testCase.exportedNames();
            missing = strings(0, 1);

            for k = 1:numel(exported)
                anchor = "id=""" + lower(exported(k)) + """";
                if ~contains(lower(pageText), lower(anchor))
                    missing(end+1, 1) = exported(k); %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(missing, "The function reference has no " + ...
                "section for: " + TestDispatch.describeList(missing) + ...
                ". Run referenceSystem.buildDocumentation.");
        end

    end

    methods (Test, TestTags = {'contract'})

        function setup_referenceSystem_contract_reportsTheDocumentationState(testCase)
            % Setup is a maintenance obligation rather than a
            % convenience: a change that adds a prerequisite extends setup in
            % the same change, because a setup function that silently stops
            % covering the toolbox is worse than none. Setup also registers
            % the Help browser pages.
            %
            % WHAT IS ASSERTED IS THAT THE STATE IS REPORTED, not what it says:
            % whether the pages are searchable is a property of this machine and
            % of whether builddocsearchdb has been run, which is a deliberate
            % and slow user action.
            previousFolder = pwd;
            previousPath = path;
            restorer = onCleanup(@() TestDispatch.restoreEnvironment( ...
                previousFolder, previousPath));

            % Save and Verbose are named because a later change turned them on by
            % default. See TestDispatch.setupOptionsForTesting.
            status = setup_referenceSystem(TestDispatch.setupOptionsForTesting{:});

            testCase.assertTrue(isfield(status, 'documentation'), ...
                'setup does not report the documentation state.');
            testCase.verifyTrue(all(isfield(status.documentation, ...
                {'registered', 'reason', 'infoFile', 'helpFolder', 'searchable'})), ...
                'The documentation state is missing a documented field.');
            testCase.verifyClass(status.documentation.registered, 'logical', ...
                'registered must be a plain logical, not a status code.');
            if ~status.documentation.registered
                testCase.verifyNotEmpty(char(status.documentation.reason), ...
                    'An unregistered doc set must say which file is absent.');
            end
        end

    end

end
