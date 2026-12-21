function status = setup_referenceSystem(options)
%SETUP_REFERENCESYSTEM Install referenceSystem: set the path, build, check the data.
%
%   status = setup_referenceSystem() adds the folder containing this file to the
%   MATLAB path, SAVES the whole MATLAB path (see Save), removes any
%   misconfigured or stale entry belonging to this toolbox, verifies that the
%   package is reachable, CHECKS THE DATA POOL - for every file of
%   referenceSystem.dataCatalogue it prints [ok] or [missing], and for a
%   missing one where to get it and the folder it goes in - prints a summary,
%   and returns what it did.
%
%   It is also the INSTALLER: it compiles the MEX gateway and builds the
%   documentation whenever either is missing or out of date, so a fresh zip or
%   git clone takes one command and not three. Every step is idempotent, so
%   calling setup from startup.m costs milliseconds once all is in place.
%
%   SETUP DOWNLOADS NOTHING, CREATES NO DATA FOLDER AND STORES NO DATA
%   LOCATION (docs/DATA_POOL.md section 5). The data are the user's to fetch:
%   the summary prints, for every default file, where it is published, its
%   format and the folder below a data folder of your choice where it is
%   expected, and names referenceSystem.downloadData as the one command that
%   fetches them. Missing data never make setup fail. No environment variable
%   and no preference is read: every function takes the absolute path of the
%   file or folder it works on.
%
%   THIS IS THE ONE SETUP OF THE TOOLBOX, setup_<reponame>.m as in every
%   astrobayer repository (setupReferenceSystem.m through 8.x). It checks the
%   toolboxes this one needs - none - and never fetches or sets one up.
%
%   status = setup_referenceSystem(DataPool="E:\DATAPOOL") also reports, for
%   that folder, which files are there; the folder is inspected only.
%   status = setup_referenceSystem(Save=false) sets the path for this session only.
%   status = setup_referenceSystem(Verbose=false) prints no summary; warnings
%   still appear.
%   status = setup_referenceSystem(Build="always") rebuilds everything.
%   status = setup_referenceSystem(Build="never") only reports, building nothing.
%
%   The quiet, session-only call - what a script, a test, a CI job or a
%   shared installation wants - is therefore:
%
%       status = setup_referenceSystem(Save=false, Verbose=false);
%
%   Run it once, from anywhere:
%
%       run('<path>/referenceSystem/setup_referenceSystem.m')
%
%   This file lives in the distribution folder and not in the package, because
%   the package cannot be addressed before the path is set. It is therefore the
%   one global, unqualified name the toolbox installs, and it carries the
%   product name for exactly that reason.
%
% INPUT ARGUMENTS
%   (none) Everything is a name-value option.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name         Size   Type      Default   Description
%   ----         ----   ----      -------   -----------
%   Save         1x1    logical   true      Call savepath, which writes the
%                                           ENTIRE current MATLAB path - not
%                                           only this entry: also anything
%                                           else added this session, and the
%                                           entries this call removed - to
%                                           the pathdef.m in use, so it
%                                           survives a restart. Use
%                                           Save=false in scripts, CI and
%                                           shared installations.
%   Verbose      1x1    logical   true      Print a summary to the command
%                                           window, with the data block of
%                                           docs/DATA_POOL.md section 5.
%                                           Setup DETECTS the NAIF MICE
%                                           toolkit and reports it, but never
%                                           installs it. See status.toolkit.
%   FileID       1x1    double    -1        File identifier from fopen the
%                                           summary also goes to; -1 none
%                                           (R8, logbook).
%   ShowOnScreen 1x1    logical   true      Print the summary on screen.
%   Build        1x1    string    "auto"    Whether to build the MEX gateway
%                                           and the documentation: "auto"
%                                           (build when the sources differ
%                                           from or are newer than the
%                                           product), "always" or "never".
%   DataPool     1x1    string    ""        ABSOLUTE path of an existing
%                                           folder holding your data, whose
%                                           <DataPool>/EOP and
%                                           <DataPool>/SPICE the data check
%                                           reads. It is INSPECTED ONLY: not
%                                           created, not stored, nothing is
%                                           written to it. "" means no
%                                           check: the list is printed
%                                           against <data folder>. Nothing
%                                           is looked up (DATAPOOL is not
%                                           read).
%
%   REMOVED OPTIONS. Fetch, KernelSet, KernelSpan, TestData, Downloader and
%   TestDataSources were removed in 4.0, when setup stopped downloading;
%   passing any of them raises optionRemoved, which names
%   referenceSystem.downloadData and its equivalent option. MovePool was
%   removed in 5.0: the old folder <pool>/Ephemeris/spice is no longer read
%   or reported, and optionRemoved says to move the kernels into
%   <pool>/SPICE by hand. DataFolder, the older name of DataPool, was removed
%   in 7.0: optionRemoved names DataPool.
%
% OUTPUT ARGUMENTS
%   Name                  Size   Type      Units  Description
%   ----                  ----   ----      -----  -----------
%   status                1x1    struct    -      Fields listed below.
%   .toolboxRoot          1x1    string    -      Folder added to the path.
%   .version              1x1    string    -      Toolbox version now reachable.
%   .matlabRelease        1x1    string    -      Release that ran the setup.
%   .pathAdded            1x1    logical   -      False if it was already there.
%   .pathSaved            1x1    logical   -      True if savepath succeeded.
%   .removedFromPath      Nx1    string    -      Entries removed, possibly empty.
%   .build                1x1    struct    -      What each build step did:
%                                                  .mode, .mexAction,
%                                                  .mexReason,
%                                                  .documentationAction,
%                                                  .searchAction. Actions are
%                                                  "built" or "written",
%                                                  "current", "skipped" or
%                                                  "failed".
%   .documentation        1x1    struct    -      Help browser registration:
%                                                  .registered, .reason,
%                                                  .infoFile, .helpFolder,
%                                                  .searchable.
%   .unlistedFiles        Nx1    string    -      Package files absent from
%                                                 Contents.m, possibly empty.
%   .mex                  1x1    struct    -      The mexInfo report, see there.
%   .dataPool             1x1    struct    -      The location struct of
%                                                 referenceSystem.dataPool:
%                                                 .root, the ABSOLUTE folder
%                                                 the DataPool option named,
%                                                 .source ("argument"), .SPICE
%                                                 and .EOP; all "" without
%                                                 DataPool.
%   .eopSources           Nx1    string    -      EOP series in <pool>/EOP and
%                                                 the tables committed to the
%                                                 toolbox's data/, labelled.
%   .kernels              Nx1    string    -      Kernels in <pool>/SPICE.
%   .data                 Mx8    table     -      One row per default file
%                                                 of dataCatalogue: Product,
%                                                 Series, File, Url, Bytes,
%                                                 Folder, Path and State -
%                                                 "present", "missing" or
%                                                 "size differs" (a size
%                                                 check, so setup stays cheap;
%                                                 the SHA-256 check is
%                                                 downloadData's). The summary
%                                                 prints "present" as [ok].
%                                                 Folder and Path start with
%                                                 "<pool>" without a pool.
%   .toolkit              1x1    string    -      Whether NAIF MICE is on the
%                                                 path (never installed).
%   .leapSecondsSummary   1x1    string    -      One line naming the
%                                                 leap-second source and
%                                                 coverage in use, as
%                                                 mexInfo().leapSecondsSummary.
%   .ready                1x1    logical   -      Always true in a returned
%                                                 struct: it states that this
%                                                 folder is on the path and
%                                                 referenceSystem resolves to
%                                                 it. Every check that could
%                                                 make it false raises instead
%                                                 (see ERRORS). It says
%                                                 NOTHING about the gateway or
%                                                 the data: read .mex.built
%                                                 and .data.State for those.
%
% METHOD
%   SETUP TOUCHES NO DATA FOLDER (docs/DATA_POOL.md sections 1 and 5). It
%   writes no file into one, creates none and stores no location: the shared
%   preference astrobayer/dataPool, which 3.1 to 8.x wrote for a named
%   DataPool, is neither written nor read, and DATAPOOL is not read here. For
%   every default file of referenceSystem.dataCatalogue the summary prints
%   where it is published, its name, its format and the folder it goes in,
%   below "<data folder>"; it ends with the downloadData call that fetches
%   them. Given DataPool - checked by referenceSystem.dataPool: absolute, an
%   existing folder - each file is also marked [ok], [missing] or
%   [size differs] for that folder, and the products sit under it as SPICE/
%   and EOP/, spelled by referenceSystem.dataPool alone. The two EOP tables
%   committed to the repository's data/ folder are part of the toolbox, not
%   downloads: they stay, nothing writes there, and the summary lists them.
%
%   THE TOOLBOXES THIS ONE NEEDS ARE CHECKED, NEVER FETCHED. referenceSystem
%   needs none, so the table of dependencies is empty; the check is the
%   pattern of every astrobayer setup: a toolbox that is missing or too old
%   stops the setup with missingDependency, which names the repository to
%   clone and the setup_<reponame>.m to run first.
%
%   Three things are checked, in the order in which they break a session.
%
%   The MATLAB release comes first, and the floor is R2026a. It is not the
%   oldest release the sources might run on - it is the only one they have
%   ever been RUN on, and a support claim nobody has tested is worse than a
%   narrower one that has been, because it is believed. The comparison stays
%   numeric on the version string rather than verLessThan or
%   isMATLABReleaseOlderThan, so it works on every release either of those
%   two is missing from - including the ones now refused, which must still
%   reach the error rather than fail to parse it.
%
%   Then the path is cleaned. Two states are wrong and both are removed with a
%   warning: a +referenceSystem folder on the path, which makes every function
%   visible qualified and unqualified at once and reintroduces every shadowing
%   problem the namespace exists to prevent; and a second distribution folder
%   of this toolbox, which would leave it undefined which copy answers a call.
%
%   Resolution is checked with which and never with exist: a package function is
%   not visible to exist, because the package folder is deliberately not on the
%   path. Path comparisons fold case on Windows and ignore a trailing
%   separator, so one folder spelled two ways is not read as two
%   installations.
%
%   Only then is this folder added and the package asked to resolve. Setup fails
%   loudly rather than leaving a half-configured path behind, because a path
%   that resolves the wrong copy is the hardest defect in this project to
%   diagnose from a test report.
%
%   Contents.m is the manifest of the package, so a .m file in the package that
%   is not listed there is either undocumented or a leftover from an earlier
%   version that was unpacked over this one. Both are reported. The layering test
%   reads the same manifest for the same reason; one authority, two readers.
%
%   PRINTING. The toolbox's printing rule (handover section B.1, principle
%   10) allows the installer summary of this function, downloadData's plan
%   and progress lines under Verbose, runTestSuite's opt-in framework output
%   and the root-level CI gate runTest_referenceSystem to print; nothing else.
%   Setup prints because it runs before there is a toolbox to return anything
%   through; the compiler log of the gateway build is captured by buildMex and
%   not printed.
%
%   THE DEFAULTS FOLLOW WHO CALLS THIS. The caller is almost always a person
%   running the one documented command on a fresh clone, so the path is
%   saved and the summary is printed. SINCE 4.0 NOTHING IS DOWNLOADED: Fetch,
%   KernelSet, KernelSpan, TestData, Downloader and TestDataSources are
%   refused with optionRemoved, whose message names the downloadData call
%   that replaces them; MovePool, removed in 5.0 with the old folder it moved
%   from, is refused the same way. The test suite passes Save=false and
%   Verbose=false, since a suite that saved the path would be changing the
%   machine it is measuring.
%
%   A FAILED SETUP TAKES BACK THE PATH ENTRY IT ADDED. Any error raised after
%   this folder was added to the path removes it again (and, with Save,
%   saves the path once more), so a refused call does not leave a
%   half-configured installation behind.
%
% ACCURACY
%   Not applicable; the function configures the session and computes no
%   numerical quantity.
%
% ERRORS
%   referenceSystem:setup_referenceSystem:packageMissing
%       The +referenceSystem folder is not next to this file. The distribution
%       folder has been split; unpack it again as one folder.
%   referenceSystem:setup_referenceSystem:unsupportedRelease
%       The MATLAB release is older than R2026a.
%   referenceSystem:setup_referenceSystem:packageNotReachable
%       The folder was added but referenceSystem.toolboxVersion still does not
%       resolve, which means the package folder is unreadable or damaged. The
%       message reports the file it expected and whether that file is on disk.
%   referenceSystem:setup_referenceSystem:otherInstallationResolved
%       The name resolves to a copy of the toolbox outside this folder.
%   referenceSystem:setup_referenceSystem:missingDependency
%       A toolbox this one needs is not on the path or is too old. The
%       message names the repository to clone and the setup to run first.
%       referenceSystem needs none, so this is not raised today.
%   referenceSystem:dataPool:pathNotAbsolute
%   referenceSystem:dataPool:pathIsAFile
%   referenceSystem:dataPool:noSuchFolder
%       DataPool is relative, a file, or does not exist; raised by
%       referenceSystem.dataPool. Setup creates no folder.
%   referenceSystem:setup_referenceSystem:optionRemoved
%       A download option removed in 4.0 was passed (Fetch, KernelSet,
%       KernelSpan, TestData, Downloader, TestDataSources), MovePool,
%       removed in 5.0, or DataFolder, removed in 7.0. The message names the
%       replacement: referenceSystem.downloadData and its equivalent, for
%       MovePool a move by hand into <pool>/SPICE, for DataFolder DataPool.
%
% WARNINGS
%   All suppressible by identifier.
%   referenceSystem:setup_referenceSystem:packageFolderRemoved
%       A +referenceSystem folder was on the path and has been removed; only
%       the distribution folder belongs there.
%   referenceSystem:setup_referenceSystem:otherInstallationRemoved
%       Another distribution folder of referenceSystem was on the path and
%       has been removed, so only this copy answers calls.
%   referenceSystem:setup_referenceSystem:pathNotSaved
%       Save was true but savepath failed (no write access to the pathdef.m
%       in use); the path is set for this session only.
%   referenceSystem:setup_referenceSystem:unlistedPackageFile
%       A .m file in the package is not listed in Contents.m: undocumented,
%       or left behind by an earlier version unpacked over this one.
%   referenceSystem:setup_referenceSystem:mexBuildFailed
%       The MEX build raised; the message carries buildMex's error.
%   referenceSystem:setup_referenceSystem:mexNotBuilt
%       After the build step no gateway exists.
%   referenceSystem:setup_referenceSystem:documentationBuildFailed
%       buildDocumentation raised.
%   referenceSystem:setup_referenceSystem:documentationNotRegistered
%       "doc referenceSystem" cannot reach the help pages.
%
% REFERENCES
%   Handover sections B.8 (directory layout), C.5 (namespace rules) and
%   C.10 (installation and this entry point); docs/DATA_POOL.md.
%
% EXAMPLE
%   status = setup_referenceSystem();                  % install, save, instruct
%   status = setup_referenceSystem( ...                % and report on a folder
%       DataPool="E:\DATAPOOL");
%   status = setup_referenceSystem(Save=false, ...     % quiet, this session
%       Verbose=false);
%   status.data(status.data.State ~= "present", ["Product", "File"])
%   t = referenceSystem.iersConstants();
%
% KEYWORDS
%   setup, install, path, namespace, package, getting started
%
% See also RUNTESTSUITE, MEXINFO, TOOLBOXVERSION, DOWNLOADDATA, DATACATALOGUE.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 13:45 (CEST, UTC+02:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        options.Save (1,1) logical = true
        options.Verbose (1,1) logical = true
        options.FileID (1,1) double {mustBeInteger} = -1
        options.ShowOnScreen (1,1) logical = true
        options.Build (1,1) string {mustBeMember(options.Build, ...
            ["auto", "always", "never"])} = "auto"
        options.DataPool (1,1) string = ""
        % REMOVED IN 4.0 (D135), MovePool IN 5.0 (D136), DataFolder IN 7.0.
        % Declared only so that passing one raises optionRemoved with its
        % replacement, instead of MATLAB's generic "invalid name", which says
        % nothing about where the option went.
        options.Fetch = []
        options.KernelSet = []
        options.KernelSpan = []
        options.TestData = []
        options.Downloader = []
        options.TestDataSources = []
        options.MovePool = []
        options.DataFolder = []
    end

    refuseRemovedOptions(options);

    % CHECKED, NEVER FETCHED OR SET UP FROM HERE (docs/DATA_POOL.md section 5).
    checkDependencies(dependencyTable());

    toolboxRoot = string(fileparts(mfilename('fullpath')));
    packageFolder = fullfile(toolboxRoot, '+referenceSystem');
    if ~isfolder(packageFolder)
        error('referenceSystem:setup_referenceSystem:packageMissing', ...
            ['The package folder %s does not exist. This file must stay in the ', ...
            'distribution folder next to +referenceSystem.'], packageFolder);
    end

    % D120: R2026a. 26.1 is its version number; see the METHOD block for why
    % the floor is the tested release and not the oldest plausible one.
    minimumRelease = 26.1;
    releaseNumber = str2double(regexp(version(), '^\d+\.\d+', 'match', 'once'));
    if releaseNumber < minimumRelease
        error('referenceSystem:setup_referenceSystem:unsupportedRelease', ...
            ['referenceSystem requires MATLAB R2026a or later; this is %s. ', ...
            'R2026a is the only release the toolbox has been run on.'], ...
            version('-release'));
    end

    removedFromPath = cleanPath(toolboxRoot);

    pathAdded = ~any(normalizePath(splitPath()) == normalizePath(toolboxRoot));
    if pathAdded
        addpath(char(toolboxRoot));
    end

    % A FAILED SETUP TAKES BACK WHAT IT ADDED. Every error below this point
    % leaves the path as setup found it (less the wrong entries cleanPath
    % removed), so a refused call is not a half-configured installation.
    try
        report = installAndReport(toolboxRoot, packageFolder, pathAdded, ...
            removedFromPath, options);
    catch failure
        undoAddedPath(toolboxRoot, pathAdded, options.Save);
        rethrow(failure);
    end

    if options.Verbose
        printSummary(report, options);
    end

    % ASSIGNED ONLY WHEN ASKED FOR. Called as a statement, this function
    % otherwise set ans to a struct that was then echoed in full immediately
    % after the Verbose summary had already said all of it - twice the output
    % and the second copy the less readable one.
    if nargout > 0
        status = report;
    end
end

function report = installAndReport(toolboxRoot, packageFolder, pathAdded, ...
        removedFromPath, options)
%INSTALLANDREPORT Verify, save, build, check the data and compose the report.
%   Everything setup does after its folder is on the path, in one function so
%   the caller can take the path entry back if any of it raises.

    % which resolves a package-qualified name; exist cannot, because the package
    % folder is deliberately not on the path (§C.5 rule 9, measured rev. 1.30).
    resolvedFile = string(which('referenceSystem.toolboxVersion'));
    expectedFile = fullfile(packageFolder, 'toolboxVersion.m');
    if strlength(resolvedFile) == 0
        error('referenceSystem:setup_referenceSystem:packageNotReachable', ...
            ['%s is on the path but referenceSystem.toolboxVersion does not ', ...
            'resolve.\n  expected file : %s\n  file on disk  : %s\n', ...
            'Try "rehash toolboxcache" and check that the folder is readable.'], ...
            toolboxRoot, expectedFile, string(isfile(expectedFile)));
    end
    if ~startsWith(normalizePath(resolvedFile), normalizePath(toolboxRoot))
        error('referenceSystem:setup_referenceSystem:otherInstallationResolved', ...
            ['referenceSystem.toolboxVersion resolves to %s, which is outside ', ...
            '%s. Remove the other installation from the path.'], ...
            resolvedFile, toolboxRoot);
    end

    pathSaved = false;
    if options.Save
        pathSaved = savepath() == 0;
        if ~pathSaved
            warning('referenceSystem:setup_referenceSystem:pathNotSaved', ...
                ['The path was set for this session but could not be saved. ', ...
                'Check write access to the pathdef.m in use.']);
        end
    end

    unlistedFile = unlistedPackageFiles(packageFolder);
    if ~isempty(unlistedFile)
        warning('referenceSystem:setup_referenceSystem:unlistedPackageFile', ...
            ['%d file(s) in the package are not listed in Contents.m, the first ', ...
            'being %s.m. A file left behind by an earlier version still answers ', ...
            'calls and still shadows nothing you can see. Unpack the toolbox into ', ...
            'an empty folder, or delete the file.'], numel(unlistedFile), ...
            unlistedFile(1));
    end

    % RESOLVED HERE, BEFORE ANY REPORT READS IT. The data check and the state
    % readers below take the folder as an argument, so this line is the single
    % place the location is decided and nothing downstream can pick another.
    poolLocation = resolveDataPool(options.DataPool);

    % SETUP IS THE INSTALLER. The toolbox ships as a zip or a git clone, so
    % nothing stands between the repository and the user: whatever has to
    % happen before the toolbox works has to happen here. Two things do - the
    % MEX gateway and the documentation - and until this revision setup only
    % told the user to go and do them, which is three commands where one will
    % do.
    %
    % IT IS IDEMPOTENT, AND THAT IS WHAT MAKES IT SAFE TO CALL FROM startup.m.
    % Each step compares its inputs against its output and does nothing when
    % the output is newer, so a warm session costs milliseconds while a fresh
    % clone costs a minute. Build=always forces both; Build=never restores the
    % report-only behaviour, which is what a diagnostic run or a read-only
    % installation wants.
    build = performBuildSteps(toolboxRoot, options.Build);

    mexState = referenceSystem.mexInfo();
    if ~mexState.built
        warning('referenceSystem:setup_referenceSystem:mexNotBuilt', ...
            ['The MEX gateway is not built, so leap seconds, time-scale ', ...
            'conversion and the fundamental arguments are unavailable. ', ...
            'Setup tried and did not succeed: %s. Run ', ...
            'referenceSystem.buildMex() for the full error, or read the ', ...
            'compilerLog field of its report; it needs a C compiler ', ...
            'selected with "mex -setup C".'], ...
            build.mexReason);
    end

    % Section C.10: every prompt that adds a prerequisite extends setup in the
    % same session. A doc set that has silently stopped being reachable is
    % worse than none.
    documentation = documentationState(toolboxRoot);
    if ~documentation.registered
        warning('referenceSystem:setup_referenceSystem:documentationNotRegistered', ...
            ['"doc referenceSystem" will not open the Getting Started page: ', ...
            '%s. MATLAB finds custom documentation through an info.xml on the ', ...
            'path, whose help_location names the folder holding the HTML and ', ...
            'helptoc.xml. Custom documentation does not display in MATLAB ', ...
            'Online at all.'], documentation.reason);
    end

    % D135: THE DATA ARE CHECKED, NEVER FETCHED. After the path is set,
    % because the catalogue is a package function.
    data = dataState(poolLocation);

    report = struct( ...
        'toolboxRoot', toolboxRoot, ...
        'version', referenceSystem.toolboxVersion().version, ...
        'matlabRelease', string(version('-release')), ...
        'pathAdded', pathAdded, ...
        'pathSaved', pathSaved, ...
        'removedFromPath', removedFromPath, ...
        'unlistedFiles', unlistedFile, ...
        'dataPool', poolLocation, ...
        'eopSources', eopSource(poolLocation.EOP, fullfile(toolboxRoot, 'data')), ...
        'kernels', kernelState(poolLocation.SPICE), ...
        'toolkit', toolkitState(), ...
        'data', data, ...
        'mex', mexState, ...
        'leapSecondsSummary', mexState.leapSecondsSummary, ...
        'documentation', documentation, ...
        'build', build, ...
        'ready', true);
end

function undoAddedPath(toolboxRoot, pathAdded, saveRequested)
%UNDOADDEDPATH Remove the folder this call added, after setup failed.
%   With Save the path is saved again, so pathdef.m does not keep the entry
%   a successful savepath in the failed call may already have written.

    if ~pathAdded
        return
    end
    rmpath(char(toolboxRoot));
    if saveRequested
        savepath();
    end
end

function removedFromPath = cleanPath(toolboxRoot)
%CLEANPATH Remove package folders and other installations of this toolbox.

    pathEntry = splitPath();
    normalizedEntry = normalizePath(pathEntry);
    normalizedRoot = normalizePath(toolboxRoot);
    isPackageFolder = endsWith(normalizedEntry, normalizePath("+referenceSystem"));
    isOtherRoot = false(size(pathEntry));
    for k = 1:numel(pathEntry)
        isOtherRoot(k) = ~isPackageFolder(k) && normalizedEntry(k) ~= normalizedRoot && ...
            isfolder(fullfile(pathEntry(k), '+referenceSystem'));
    end

    if any(isPackageFolder)
        warning('referenceSystem:setup_referenceSystem:packageFolderRemoved', ...
            ['Removed %d package folder(s) from the path. Only the distribution ', ...
            'folder belongs there; a +referenceSystem folder on the path makes ', ...
            'every function visible both qualified and unqualified.'], ...
            sum(isPackageFolder));
    end
    if any(isOtherRoot)
        warning('referenceSystem:setup_referenceSystem:otherInstallationRemoved', ...
            ['Removed %d other installation(s) of referenceSystem from the path, ', ...
            'the first being %s. Two copies leave it undefined which one answers ', ...
            'a call.'], sum(isOtherRoot), pathEntry(find(isOtherRoot, 1)));
    end

    removedFromPath = pathEntry(isPackageFolder | isOtherRoot);
    if ~isempty(removedFromPath)
        rmpath(char(join(removedFromPath, pathsep)));
    end
end

function unlisted = unlistedPackageFiles(packageFolder)
%UNLISTEDPACKAGEFILES Package files that Contents.m does not mention.

    unlisted = strings(0, 1);
    contentsFile = fullfile(packageFolder, 'Contents.m');
    if ~isfile(contentsFile)
        return
    end

    packageFile = dir(fullfile(packageFolder, '*.m'));
    presentName = erase(string({packageFile.name}), ".m");
    presentName = presentName(presentName ~= "Contents");

    listedToken = regexp(string(fileread(contentsFile)), '^%\s{3,}(\w+)\s+-\s', ...
        'tokens', 'lineanchors');
    if isempty(listedToken)
        return
    end
    listedName = vertcat(listedToken{:});

    unlisted = setdiff(presentName(:), listedName(:));
end

function build = performBuildSteps(toolboxRoot, mode)
%PERFORMBUILDSTEPS Compile the gateway and build the documentation, as needed.
%   Every step is wrapped, because A BUILD FAILURE MUST NOT STOP SETUP. The
%   path is the one thing setup absolutely has to get right, and a toolbox on
%   the path with no MEX gateway still gives the user a working namespace,
%   readable help, and an error that names the missing piece. A setup that
%   refused to finish because a compiler was absent would give them none of
%   that.

    build = struct('mode', mode, ...
        'mexAction', "skipped", 'mexReason', "building was turned off", ...
        'documentationAction', "skipped", 'searchAction', "skipped");
    if mode == "never"
        return
    end

    [needed, build.mexReason] = mexRebuildNeeded(toolboxRoot, mode);
    if needed
        try
            referenceSystem.buildMex();
            build.mexAction = "built";
        catch cause
            build.mexAction = "failed";
            build.mexReason = string(cause.message);
            % IT WARNS (rev. 1.101). Setup is quiet by default, it deliberately
            % does not stop on a build failure, and it returns ready = 1
            % because the path is what ready means - so before this warning
            % existed a failed compile produced a struct that looked entirely
            % healthy, and the only trace was a field nobody had a reason to
            % open. Four consecutive test reports were then read as evidence
            % about C code that was not in the binary.
            %
            % The documentation build already warned on failure. The MEX build,
            % which matters far more, did not. That asymmetry was the defect.
            warning('referenceSystem:setup_referenceSystem:mexBuildFailed', ...
                ['The MEX gateway could not be built, so the compiled ', ...
                'gateway on this machine does NOT match the C sources. ', ...
                'Anything measured against it describes the old binary.\n\n%s'], ...
                build.mexReason);
        end
    else
        build.mexAction = "current";
    end

    try
        report = referenceSystem.buildDocumentation('ToolboxRoot', toolboxRoot, ...
            'Force', mode == "always");
        build.documentationAction = report.referenceAction;
        build.searchAction = report.searchAction;
    catch cause
        build.documentationAction = "failed";
        warning('referenceSystem:setup_referenceSystem:documentationBuildFailed', ...
            ['The documentation could not be built: %s. The toolbox itself ', ...
            'is unaffected; only the function reference page and the Help ', ...
            'browser entry are out of date.'], cause.message);
    end
end

function [needed, reason] = mexRebuildNeeded(toolboxRoot, mode)
%MEXREBUILDNEEDED Whether the gateway must be compiled, and why.
%   THE STALE-BINARY CASE IS THE ONE WORTH THE CODE. A missing binary announces
%   itself: every call fails with gatewayMissing. A binary compiled from older
%   C sources does not - it runs, it returns numbers, and the user is executing
%   one version of the algorithm from MATLAB and another from C. Under git that
%   is not hypothetical: pulling a branch that touched mex/ leaves exactly this
%   state, the binary is a build artefact and therefore untracked, and nothing
%   else in the toolbox would notice.

    if mode == "always"
        needed = true;
        reason = "a full rebuild was requested";
        return
    end

    % THE FILE IS ASKED, NEVER THE GATEWAY. This read mexInfo().built, and
    % mexInfo answers by CALLING the gateway, which maps the DLL into this
    % process. MEASURED on R2026a with MinGW64: after one mexGateway('info')
    % call, "clear mex" empties inmem but the file stays unwritable, so the
    % build this very function was about to request could not link - in a
    % fresh MATLAB too, because setup did the loading itself. Deciding whether
    % to rebuild must therefore not touch the binary it may have to replace.
    binaryFile = fullfile(toolboxRoot, '+referenceSystem', 'private', ...
        ['mexGateway.' mexext]);
    if ~isfile(binaryFile)
        needed = true;
        reason = "the gateway is not compiled on this machine";
        return
    end

    % THE DIGEST DECIDES, NOT THE CLOCK (rev. 1.100). Three consecutive
    % revisions shipped a changed C source and none rebuilt: a ZIP entry
    % stores naive local time, so an archive built on a UTC machine and
    % unpacked on a UTC+2 one produces sources that look two hours OLDER than
    % they are. mex/rsApi.c arrived stamped 15:44 against a gateway built at
    % 17:26. The timestamp comparison below is kept only as a fallback for the
    % case where no manifest exists yet.
    manifestFile = fullfile(toolboxRoot, '+referenceSystem', 'private', ...
        'mexGateway.sources');
    if isfile(manifestFile)
        recorded = str2double(strtrim(fileread(manifestFile)));
        current = referenceSystem.mexSourceDigest(toolboxRoot);
        needed = ~isequal(recorded, current);
        if needed
            reason = "a C source differs from the one the gateway was built from";
        else
            reason = "the gateway matches every C source byte for byte";
        end
        return
    end

    binary = dir(fullfile(toolboxRoot, '+referenceSystem', 'private', ...
        ['mexGateway.' mexext]));
    % THE TOP OF mex/ IS GLOBBED SEPARATELY, AND THAT IS THE WHOLE DEFECT
    % (rev. 1.95). This read only 'mex/**/*.c'. Whether MATLAB's ** spans zero
    % folder levels or one or more is not something to be confident about from
    % memory, and the answer decides whether mexGateway.c, rsCore.c and
    % rsCheb.c are seen at all. They are the ONLY files here that ever change:
    % sofa/ and iers/ are vendored and frozen, so if ** skips the top level
    % then max(datenum) is pinned to timestamps that never move and the
    % staleness check can never fire. That matches every observation - three
    % separate changes to top-level sources produced no rebuild, and both
    % rebuilds that did happen followed a fresh install with no binary present,
    % which takes the earlier branch.
    %
    % The union is correct under either reading of **, and duplicates are
    % harmless because only the maximum is used. Not diagnosing which reading
    % is right is deliberate: the fix should not depend on the answer.
    source = [dir(fullfile(toolboxRoot, 'mex', '*.c')); ...
        dir(fullfile(toolboxRoot, 'mex', '*.h')); ...
        dir(fullfile(toolboxRoot, 'mex', '**', '*.c')); ...
        dir(fullfile(toolboxRoot, 'mex', '**', '*.h'))];
    if isempty(binary) || isempty(source)
        needed = false;
        reason = "the gateway reports built and there is no manifest to compare";
        return
    end

    needed = max([source.datenum]) > binary.datenum;
    if needed
        reason = "a C source is newer than the compiled gateway";
    else
        reason = "the compiled gateway is newer than every C source";
    end
end

function state = documentationState(toolboxRoot)
%DOCUMENTATIONSTATE Whether "doc referenceSystem" can reach the help pages.
%   Three files have to line up and any one of them missing is silent: info.xml
%   on the path, the folder its help_location names, and a helptoc.xml INSIDE
%   that folder. The check reports which one is absent rather than that
%   something is, because the three have three different repairs.
%
%   It reports and never repairs. Building the search database is a separate,
%   slow step the user runs deliberately (builddocsearchdb), and this function
%   runs on every setup.

    infoFile = fullfile(toolboxRoot, 'info.xml');
    state = struct('registered', false, 'reason', "", ...
        'infoFile', string(infoFile), 'helpFolder', "", 'searchable', false);

    if ~isfile(infoFile)
        state.reason = "there is no info.xml in " + string(toolboxRoot);
        return
    end

    location = regexp(fileread(infoFile), ...
        '<help_location>\s*([^<]*?)\s*</help_location>', 'tokens', 'once');
    if isempty(location) || isempty(strip(string(location{1})))
        state.reason = "info.xml names no help_location";
        return
    end

    helpFolder = fullfile(toolboxRoot, strip(string(location{1})));
    state.helpFolder = string(helpFolder);
    if ~isfolder(helpFolder)
        state.reason = "info.xml names a help_location that does not exist, " + ...
            string(helpFolder);
        return
    end
    if ~isfile(fullfile(helpFolder, 'helptoc.xml'))
        state.reason = "there is no helptoc.xml in " + string(helpFolder);
        return
    end

    state.registered = true;
    % The database folder carries its version - helpsearch-v3, helpsearch-v4
    % and onward - and the number changes between releases, so it is
    % discovered rather than enumerated. Naming two versions was already wrong
    % for the third.
    found = dir(fullfile(helpFolder, 'helpsearch*'));
    state.searchable = ~isempty(found) && any([found.isdir]);
end

function poolLocation = resolveDataPool(dataPoolOption)
%RESOLVEDATAPOOL The data folder this call reports on, or none.
%
%   NOTHING IS LOOKED UP, CREATED OR STORED (9.0, docs/DATA_POOL.md sections 1
%   and 5). An omitted DataPool gives an empty location: dataState then lists
%   every file below "<data folder>", and the path, the build and the
%   documentation are done regardless. A named one is checked by
%   referenceSystem.dataPool - absolute, an existing folder, not a file - and
%   its refusal is the setup's refusal; the product folders come from that
%   one authority.

    requested = strtrim(dataPoolOption);
    if strlength(requested) == 0
        poolLocation = struct('root', "", 'source', "", 'SPICE', "", 'EOP', "");
        return
    end
    [~, poolLocation] = referenceSystem.dataPool(DataPool = requested);
end

function dependency = dependencyTable()
%DEPENDENCYTABLE The toolboxes referenceSystem needs: none.
%   The table is the pattern of every astrobayer setup: one row per toolbox,
%   with the function whose presence on the path proves it and which returns
%   its version as "X.Y.Z" (probe), the lowest version that works, the
%   repository and its setup.

    dependency = struct('name', {}, 'probe', {}, 'minimumVersion', {}, ...
        'repository', {}, 'setup', {});
end

function checkDependencies(dependency)
%CHECKDEPENDENCIES Refuse the setup when a needed toolbox is missing or too old.
%   One error that lists every one of them and what to do about each. Nothing
%   is cloned, added to the path or set up from here.

    line = strings(0, 1);
    for k = 1:numel(dependency)
        if isempty(which(dependency(k).probe))
            line(end + 1) = sprintf("%s is not on the path", ...
                dependency(k).name); %#ok<AGROW>
        else
            have = string(feval(dependency(k).probe));
            if ~versionIsLower(have, dependency(k).minimumVersion)
                continue
            end
            line(end + 1) = sprintf("%s is v%s, v%s or later is needed", ...
                dependency(k).name, have, dependency(k).minimumVersion); %#ok<AGROW>
        end
        line(end + 1) = sprintf("    clone %s and run %s there", ...
            dependency(k).repository, dependency(k).setup); %#ok<AGROW>
    end
    if ~isempty(line)
        error('referenceSystem:setup_referenceSystem:missingDependency', ...
            ['referenceSystem was not set up, because a toolbox it needs is ', ...
            'missing or too old:\n%s\nThen run setup_referenceSystem again.'], ...
            strjoin("  " + line, newline));
    end
end

function isLower = versionIsLower(have, need)
%VERSIONISLOWER True when version text have ("X.Y.Z") is lower than need.
    h = sscanf(char(have), '%d.%d.%d').';
    n = sscanf(char(need), '%d.%d.%d').';
    h(end + 1:3) = 0;
    n(end + 1:3) = 0;
    k = find(h ~= n, 1);
    isLower = ~isempty(k) && h(k) < n(k);
end

function refuseRemovedOptions(options)
%REFUSEREMOVEDOPTIONS Name the replacement of an option removed in 4.0, 5.0 or 7.0.
%   Setup downloads nothing since 4.0 (D135). Each removed download option is
%   answered with the downloadData call that does what it did, so a script
%   written for 3.x fails with its fix in the message rather than with
%   "invalid name". MovePool went in 5.0 with the old folder it moved from
%   (D136); DataFolder in 7.0, as the older name of DataPool.

    removed = ["Fetch", "KernelSet", "KernelSpan", "TestData", "Downloader", ...
        "TestDataSources", "MovePool", "DataFolder"];
    replacement = [ ...
        "referenceSystem.downloadData(products), products ""EOP"", ""SPICE"" or both"; ...
        "referenceSystem.downloadData(""SPICE"", Set = ...)"; ...
        "referenceSystem.downloadData(""SPICE"", Span = ...)"; ...
        "referenceSystem.downloadData() to fill the pool the realdata " + ...
            "tests read; the other tests read committed files only"; ...
        "referenceSystem.downloadData(..., Downloader = ...)"; ...
        "referenceSystem.dataCatalogue(); test/data/SOURCES.json is gone"; ...
        "a move by hand of the kernels from <pool>/Ephemeris/spice into " + ...
            "<pool>/SPICE (docs/DATA_POOL.md section 3)"; ...
        "setup_referenceSystem(DataPool = folder), which reports on the " + ...
            "folder and stores nothing"];
    release = ["4.0", "4.0", "4.0", "4.0", "4.0", "4.0", "5.0", "7.0"];
    reason = [repmat( ...
        "setup no longer downloads (docs/DATA_POOL.md section 5)", 1, 6), ...
        "the old folder <pool>/Ephemeris/spice is no longer read", ...
        "it was the older name of DataPool, and one option has one name"];
    given = arrayfun(@(name) ~isempty(options.(name)), removed);
    if any(given)
        k = find(given, 1);
        error('referenceSystem:setup_referenceSystem:optionRemoved', ...
            ['setup_referenceSystem option %s was removed in referenceSystem %s: ', ...
            '%s. Use %s instead.'], removed(k), release(k), reason(k), replacement(k));
    end
end

function data = dataState(poolLocation)
%DATASTATE Each default catalogue file: where it belongs and whether it is there.
%   Presence and SIZE only. Hashing the 646 MB small-body kernel on every
%   setup would make a startup.m call cost seconds; the digest check belongs
%   to downloadData, which skips a kernel only on a matching SHA-256. A file
%   whose size differs from the catalogue's is reported, never touched. The
%   EOP series grow daily, so for them presence is the whole check.

    catalogue = referenceSystem.dataCatalogue();
    catalogue = catalogue(catalogue.Default, :);
    count = height(catalogue);
    folder = strings(count, 1);
    target = strings(count, 1);
    state = repmat("missing", count, 1);
    for k = 1:count
        product = catalogue.Product(k);
        if strlength(poolLocation.root) == 0
            folder(k) = "<data folder>" + filesep + product;
            target(k) = folder(k) + filesep + catalogue.File(k);
            continue
        end
        folder(k) = poolLocation.(product);
        target(k) = string(fullfile(folder(k), catalogue.File(k)));
        if isfile(target(k))
            state(k) = "present";
            if product == "SPICE" && dir(target(k)).bytes ~= catalogue.Bytes(k)
                state(k) = "size differs";
            end
        end
    end
    data = table(catalogue.Product, catalogue.Series, catalogue.File, ...
        catalogue.Url, catalogue.Bytes, folder, target, state, 'VariableNames', ...
        ["Product", "Series", "File", "Url", "Bytes", "Folder", "Path", "State"]);
end

function printData(status, options)
%PRINTDATA The data block of docs/DATA_POOL.md section 5, and the next command.
%   One line per file present; for a missing one also where it is published
%   and the folder it goes in, so the user can fetch it by hand or with the
%   downloadData call printed last.

    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8
    data = status.data;
    hasPool = strlength(status.dataPool.root) > 0;
    say(['Data. referenceSystem downloads nothing by itself and reads the ', ...
        'files you name by absolute path.\n']);
    if hasPool
        say('Report for the data folder %s\n', status.dataPool.root);
    else
        say(['<data folder> is any folder of your choice; pass its ', ...
            'absolute path as DataPool for a report on what it holds.\n']);
    end
    for k = 1:height(data)
        label = data.File(k);
        if strlength(data.Series(k)) > 0
            label = data.Series(k) + "   " + data.File(k);
        end
        if hasPool && data.State(k) == "present"
            say('  [ok]      %-6s %s\n', data.Product(k), label);
            continue
        end
        mark = "[" + data.State(k) + "]";
        if ~hasPool
            mark = "[file]";
        end
        say('  %-9s %-6s %s\n', mark, data.Product(k), label);
        say('            from    %s\n', data.Url(k));
        say('            format  %s\n', fileFormat(data.File(k)));
        say('            to      %s%s\n', data.Folder(k), filesep);
    end
    wanted = ~hasPool | data.State ~= "present";
    if any(wanted)
        products = unique(data.Product(wanted), 'stable');
        root = status.dataPool.root;
        if ~hasPool
            root = "<data folder>";
        end
        say(['  fetch the %d file(s), ~%.0f MB, with ', ...
            'referenceSystem.downloadData(["%s"], DataPool = "%s")\n'], ...
            sum(wanted), sum(data.Bytes(wanted), 'omitnan')/1e6, ...
            strjoin(products, '", "'), root);
        say('  (it runs only when you call it; every file is kept as downloaded)\n');
    end
end

function description = fileFormat(file)
%FILEFORMAT The format of a catalogue file, in words, from its name.
    if endsWith(file, ".bsp")
        description = "SPICE SPK kernel (binary DAF), kept as downloaded";
    elseif endsWith(file, ".bpc")
        description = "SPICE binary PCK kernel (binary DAF), kept as downloaded";
    elseif endsWith(file, [".tpc", ".tf", ".tls"])
        description = "SPICE text kernel (ASCII), kept as downloaded";
    else
        description = "IERS ASCII table, fixed columns, kept as downloaded";
    end
end

function state = toolkitState()
%TOOLKITSTATE Report whether the NAIF MICE toolkit is available.
%
%   DETECTION AND AN INSTRUCTION, NEVER AN INSTALLATION. Fetching a data file
%   is one thing; downloading and installing a platform-specific binary toolkit
%   into somebody's MATLAB path is another. MICE ships as compiled MEX, so an
%   installer here would have to choose the right platform package, unpack it,
%   modify the path persistently, and then be unable to verify the one thing
%   that matters - that the binary matches this MATLAB on this machine. A
%   half-installed toolkit fails later, somewhere else, in a way that points
%   nowhere near setup. Many sites also manage MICE centrally and pin its
%   version.
%
%   So this reports, and says where to get it. Nothing in the toolbox requires
%   MICE: the bundled SOFA provider and WGCCRE Table 1 work without it, and the
%   kernel-backed tests report SKIP (runTestSuite's allow-list) rather than
%   failing.

    if exist('cspice_tkvrsn', 'file') == 2 || exist('cspice_tkvrsn', 'file') == 3
        try
            state = "MICE " + string(cspice_tkvrsn('TOOLKIT')) + " on the path";
        catch
            state = "cspice_tkvrsn found but not callable";
        end
        return
    end
    state = "not found (optional; " + ...
        "https://naif.jpl.nasa.gov/naif/toolkit_MATLAB.html)";
end

function found = kernelState(spiceFolder)
%KERNELSTATE SPICE kernels present in <pool>/SPICE, with their size and age.
%   The same installer obligation eopSource discharges for the Earth orientation
%   series: a session running against a kernel it forgot it had should say so
%   here, where it is cheap to notice.

    found = strings(0, 1);
    if strlength(spiceFolder) == 0 || ~isfolder(spiceFolder)
        return
    end

    candidate = [dir(fullfile(spiceFolder, '*.bsp')); ...
        dir(fullfile(spiceFolder, '*.bpc')); ...
        dir(fullfile(spiceFolder, '*.tpc')); ...
        dir(fullfile(spiceFolder, '*.tf'))];
    candidate = candidate(~[candidate.isdir]);

    for k = 1:numel(candidate)
        age = days(datetime('now') - ...
            datetime(candidate(k).datenum, 'ConvertFrom', 'datenum'));
        found(end+1, 1) = sprintf('%s (%.1f MB, %.0f day(s) old)', ...
            candidate(k).name, candidate(k).bytes/1048576, age); %#ok<AGROW>
    end
end

function found = eopSource(eopFolder, committedFolder)
%EOPSOURCE Earth orientation series present, with their size and age.
%   The installer's obligation (handover section C.10): setup reports the EOP
%   sources actually in use, so that a session which is quietly running on a
%   two-year-old cached series says so at the point where it is cheap to
%   notice, rather than at the point where an arc falls off the end of the
%   table.
%
%   Only the file name, size and modification time are read. Parsing the series
%   here would duplicate readEop, which owns format identification, and would
%   make setup fail on a file that is merely stale rather than broken.
%
%   TWO PLACES, LABELLED, AND THE LABEL IS THE POINT (D133). Downloads are in
%   <pool>/EOP. The repository also COMMITS two tables to its data/ folder;
%   they are part of the toolbox, not downloads, and stay. Both are listed,
%   each with where it is, so a session reading a committed table of a given
%   age is told so rather than left to assume it is reading a fresh download.

    found = [eopFilesIn(eopFolder, "pool"); ...
        eopFilesIn(committedFolder, "committed")];
end

function found = eopFilesIn(folder, label)
%EOPFILESIN The EOP series in one folder, each line tagged with its place.

    found = strings(0, 1);
    if strlength(string(folder)) == 0 || ~isfolder(folder)
        return
    end

    candidate = [dir(fullfile(folder, 'eopc04*')); ...
        dir(fullfile(folder, 'finals*')); ...
        dir(fullfile(folder, 'EOP*'))];
    candidate = candidate(~[candidate.isdir]);
    % ONE LINE PER FILE. Windows matches 'EOP*' case-insensitively, so it
    % found eopc04_* a second time and the summary listed that file twice.
    [~, first] = unique(string({candidate.name}), 'stable');
    candidate = candidate(first);

    for k = 1:numel(candidate)
        age = days(datetime('now') - ...
            datetime(candidate(k).datenum, 'ConvertFrom', 'datenum'));
        found(end+1, 1) = sprintf('%s (%s, %.1f MB, %.0f day(s) old)', ...
            candidate(k).name, label, candidate(k).bytes/1048576, age); %#ok<AGROW>
    end
end

function normalized = normalizePath(rawPath)
%NORMALIZEPATH Comparable form of a folder name.
%   Trailing separators are dropped and, on Windows, case is folded, so that
%   two spellings of the same folder do not look like two installations.

    normalized = regexprep(string(rawPath), '[\\/]+$', '');
    if ispc()
        normalized = lower(normalized);
    end
end

function pathEntry = splitPath()
%SPLITPATH The MATLAB path as a column of non-empty folder names.

    pathEntry = split(string(path()), pathsep);
    pathEntry = pathEntry(strlength(pathEntry) > 0);
end

function printSummary(status, options)
%PRINTSUMMARY The Verbose report; with downloadData's, the only printing here.

    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8
    say('referenceSystem %s is ready.\n', status.version);
    say('  root    : %s\n', status.toolboxRoot);
    say('  MATLAB  : %s\n', status.matlabRelease);
    say('  path    : %s%s\n', addedText(status.pathAdded), savedText(status.pathSaved));
    for k = 1:numel(status.removedFromPath)
        say('  removed : %s\n', status.removedFromPath(k));
    end
    for k = 1:numel(status.unlistedFiles)
        say('  unlisted: %s.m is in the package but not in Contents.m\n', ...
            status.unlistedFiles(k));
    end
    say('  MEX     : %s\n', status.mex.summary);
    say('  leapsec : %s\n', status.leapSecondsSummary);
    % "mex built (the gateway is not compiled on this machine)" read as a
    % contradiction in the first real install run: the parenthetical is the
    % reason the rebuild was TRIGGERED, rendered in the present tense as
    % though it were the state afterwards. It is now introduced as a cause.
    if status.build.mexAction == "built"
        say('  build   : mex rebuilt, because %s; reference %s, search %s\n', ...
            status.build.mexReason, status.build.documentationAction, ...
            status.build.searchAction);
    else
        say('  build   : mex %s (%s), reference %s, search %s\n', ...
            status.build.mexAction, status.build.mexReason, ...
            status.build.documentationAction, status.build.searchAction);
    end
    if status.documentation.registered
        say('  doc     : registered, %s\n', status.documentation.helpFolder);
    else
        say('  doc     : NOT registered - %s\n', status.documentation.reason);
    end
    say('  toolkit : %s\n', status.toolkit);
    if isempty(status.eopSources)
        say('  EOP     : none found; fetch with referenceSystem.downloadData("EOP")\n');
    else
        for k = 1:numel(status.eopSources)
            say('  EOP     : %s\n', status.eopSources(k));
        end
    end
    say('  tests   : referenceSystem.runTestSuite()\n');
    % D115/D119: SILENCE ABOUT AN EMPTY POOL WAS THE DEFECT, so the data block
    % always ends with the command that fills it (D135: downloadData).
    printData(status, options);
end

function text = addedText(pathAdded)
%ADDEDTEXT Wording for whether the folder had to be added.

    if pathAdded
        text = "added for this session";
    else
        text = "already present";
    end
end

function text = savedText(pathSaved)
%SAVEDTEXT Wording for whether the path was stored permanently.

    if pathSaved
        text = ", saved permanently";
    else
        text = "";
    end
end
