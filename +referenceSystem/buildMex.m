function buildReport = buildMex(options)
%BUILDMEX Compile the package-private MEX gateway against the bundled SOFA source.
%
%   buildReport = buildMex()
%   buildReport = buildMex(Name, Value)
%
%   Compiles every .c file at the top of mex/ together with every .c file in
%   mex/sofa/ and mex/iers/ into one MEX file in +referenceSystem/private/,
%   where it is callable from inside the package and from nowhere else. Run it
%   once after unpacking the toolbox, and again whenever the C sources change.
%   setup_referenceSystem runs it for you when the gateway is missing or stale.
%
% INPUT ARGUMENTS
%   (none) The sources, the output folder and the SOFA release are all fixed by
%   the layout of the distribution; nothing about the build is a caller's
%   choice except the two switches below.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name       Size   Type      Default  Description
%   ----       ----   ----      -------  -----------
%   OpenMp     1x1    logical   true     Attempt an OpenMP build. On failure
%                                        the serial build is used instead and
%                                        the fallback is reported.
%   Debug      1x1    logical   false    Build with -g and without -DNDEBUG.
%
% OUTPUT ARGUMENTS
%   Name                Size   Type      Units  Description
%   ----                ----   ----      -----  -----------
%   buildReport         1x1    struct    -      Fields below.
%   .file               1x1    string    -      The MEX file written.
%   .openMp             1x1    logical   -      Whether the BUILT BINARY has
%                                                OpenMP, read back from the
%                                                gateway, not inferred from the
%                                                build command succeeding.
%   .openMpFlags        1x1    string    -      Which flag spelling the
%                                                platform actually honoured,
%                                                or "" where OpenMP is absent.
%   .openMpFallback     1x1    string    -      Why OpenMP is absent, or "".
%   .sourceCount        1x1    double    -      Translation units compiled.
%   .sofaRelease        1x1    string    -      Release reported by the gateway.
%   .leapSecondsSummary 1x1    string    -      Coverage of the leap-second
%                                               table the new build exposes.
%   .duration           1x1    double    s      Wall-clock build time.
%   .compilerLog        1x1    string    -      Everything mex wrote while
%                                               compiling the gateway,
%                                               captured rather than printed.
%
% METHOD
%   The build is a plain mex call with four deliberate properties.
%
%   The output goes to +referenceSystem/private/. A private folder is not on
%   the MATLAB path and is visible only to the functions of its parent, so the
%   gateway cannot be called by a user or by a test, and everything a caller
%   legitimately needs from it is re-exported by mexInfo.
%
%   A +referenceSystem folder on the path is rejected before anything is
%   compiled. With +referenceSystem itself on the path every function becomes
%   visible both qualified and unqualified, which reintroduces every shadowing
%   problem the namespace was adopted to remove; building on top of that would
%   produce a working binary in a broken installation.
%
%   OpenMP is attempted and its absence is not an error. Apple clang ships
%   without it, so on macOS the serial build is used directly rather than after
%   a failed attempt, and the reason is reported rather than printed. With
%   Microsoft Visual C++ the LLVM OpenMP runtime (/openmp:llvm) is probed
%   before the classic one (/openmp), which implements OpenMP 2.0 and refuses
%   the min and max reductions of mex/rsCore.c (9.1.2).
%
%   A GCC or clang build forbids floating-point contraction
%   (-ffp-contract=off, 9.1.2). Without it the compiler may fuse a multiply
%   and an add into one FMA instruction where the processor has one, which
%   rounds once instead of twice: MEASURED on Linux (GitHub ubuntu-latest,
%   R2026a, 2026-12-14), SOFA's fundamental arguments l and F then differed
%   from the Windows build by up to 5.8e-13 rad in 217 and 62 of 799 epochs,
%   and with the flag they agree bit for bit again. Microsoft Visual C++ is
%   left at its default (/fp:precise), under which the same comparison holds.
%
%   NOTHING IN THIS FUNCTION PRINTS. Every mex call runs inside evalc: the
%   compiler log of the gateway build is returned in .compilerLog, and a
%   failed build carries mex's own message, which holds the compiler errors,
%   in buildFailed. The printing rule of the toolbox (handover section B.1,
%   principle 10): the installer summary of setup_referenceSystem,
%   downloadData's plan and progress lines under Verbose, runTestSuite's opt-in framework output and
%   the root-level CI gate runTest_referenceSystem may print; nothing else.
%
%   The result is verified by asking mexInfo, which queries the gateway itself,
%   so a build that produced a file the process cannot load is a failure here
%   rather than a puzzle later.
%
%   `clear mex` is issued before and after the build to release the old
%   gateway. It unloads EVERY MEX file of the session, the caller's own
%   included, not only this toolbox's gateway.
%
% ACCURACY
%   Not applicable; the function compiles code and computes no numerical
%   quantity. The numerical accuracy of what it produces is that of the
%   unmodified SOFA release named in .sofaRelease. The build keeps the
%   results of that release the same on every platform by forbidding
%   floating-point contraction (METHOD).
%
% ERRORS
%   referenceSystem:buildMex:packageFolderOnPath
%   referenceSystem:buildMex:missingSource
%   referenceSystem:buildMex:noCompiler
%   referenceSystem:buildMex:outputFileLocked
%       The gateway from an earlier build is still mapped into this process and
%       the linker cannot overwrite it. Raised BEFORE mex is invoked where the
%       preflight can see it, and also from either build attempt, so that a
%       locked output is never reported as an OpenMP flag failure.
%   referenceSystem:buildMex:buildFailed
%       mex raised; the message is mex's own, which holds the compiler errors.
%   referenceSystem:buildMex:gatewayNotLoadable
%       The build ran but mexInfo cannot load the result; the message carries
%       the captured compiler log.
%
% WARNINGS
%   referenceSystem:buildMex:manifestNotWritten
%       The gateway was built but private/mexGateway.sources could not be
%       written. setup_referenceSystem then has no digest to compare and falls
%       back to timestamps, so the next setup may rebuild or miss a change.
%
% REFERENCES
%   Handover sections B.1 (printing), C.4 (MEX rules), C.5 (namespace rules),
%   C.9 and C.10.
%   IAU SOFA release 20231011, bundled unmodified in mex/sofa/.
%
% EXAMPLE
%   report = referenceSystem.buildMex();
%   assert(report.openMp || strlength(report.openMpFallback) > 0);
%
% KEYWORDS
%   MEX, build, compile, SOFA, OpenMP, gateway, installation
%
% See also MEXINFO, LEAPSECONDTABLE.
%
% -------------------------------------------------------------------------
% referenceSystem v9.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-24 20:20 (CEST, UTC+02:00)
% Revised: 2026-12-14 05:40 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        options.OpenMp (1,1) logical = true
        options.Debug (1,1) logical = false
    end

    startTime = tic;
    packageFolder = fileparts(mfilename('fullpath'));
    toolboxRoot = fileparts(packageFolder);
    mexFolder = fullfile(toolboxRoot, 'mex');
    sofaFolder = fullfile(mexFolder, 'sofa');
    iersFolder = fullfile(mexFolder, 'iers');
    outputFolder = fullfile(packageFolder, 'private');

    pathEntry = split(string(path()), pathsep);
    if any(strcmpi(pathEntry, string(packageFolder)))
        error('referenceSystem:buildMex:packageFolderOnPath', ...
            ['The +referenceSystem folder is on the MATLAB path, which ', ...
            'makes every function visible both qualified and unqualified. ', ...
            'Remove it and add ', ...
            '"%s" instead, or run setup_referenceSystem, before building.'], ...
            toolboxRoot);
    end

    % EVERY .c AT THE TOP OF mex/ IS COMPILED, not a named pair (rev. 1.85).
    % Until now this listed mexGateway.c and rsCore.c by name, so mex/rsCheb.c
    % could be added at rev. 1.83, tested by gcc in the standalone harness, and
    % be absent from the binary MATLAB actually calls - with nothing anywhere
    % to notice. The vendored sofa/ and iers/ trees are already globbed; the top
    % level now is too, and a contract test asserts the folder and the build
    % agree so a future core file cannot go missing the same way.
    coreEntry = dir(fullfile(mexFolder, '*.c'));
    gatewaySource = fullfile(mexFolder, 'mexGateway.c');
    sofaEntry = dir(fullfile(sofaFolder, '*.c'));
    iersEntry = dir(fullfile(iersFolder, '*.c'));
    if ~isfile(gatewaySource) || ~isfile(fullfile(mexFolder, 'rsCore.c')) || ...
            isempty(sofaEntry) || isempty(iersEntry)
        error('referenceSystem:buildMex:missingSource', ...
            ['The C sources are incomplete: expected mexGateway.c and ', ...
            'rsCore.c in "%s", the SOFA .c files in "%s" and the ported ', ...
            'IERS Conventions .c files in "%s".'], ...
            mexFolder, sofaFolder, iersFolder);
    end

    if isempty(mex.getCompilerConfigurations('C', 'Selected'))
        error('referenceSystem:buildMex:noCompiler', ...
            ['No C compiler is selected. Run "mex -setup C" once and choose ', ...
            'a supported compiler, then build again.']);
    end

    if ~isfolder(outputFolder)
        mkdir(outputFolder);
    end

    % THE GATEWAY IS FORCED FIRST. MATLAB names the compiled artefact after the
    % FIRST source file, so with a bare dir() listing the output name depends on
    % alphabetical order - it happens to work today because 'm' sorts before
    % 'r', and it would stop working the day someone adds mex/aSomething.c. The
    % order is made explicit rather than inherited from the file system.
    otherCore = coreEntry(~strcmp({coreEntry.name}, 'mexGateway.c'));
    sourceFile = [{gatewaySource}, fullfile({otherCore.folder}, {otherCore.name}), ...
        fullfile({sofaEntry.folder}, {sofaEntry.name}), ...
        fullfile({iersEntry.folder}, {iersEntry.name})];
    baseArgument = [{'-outdir', outputFolder}, ...
        {['-I' mexFolder]}, {['-I' sofaFolder]}, {['-I' iersFolder]}, ...
        {'-output', 'mexGateway'}];
    if options.Debug
        baseArgument = [baseArgument, {'-g'}];
    else
        baseArgument = [baseArgument, {'-DNDEBUG'}];
    end
    baseArgument = [baseArgument, sourceFile];

    % A gateway built earlier in this session is a DLL mapped into this
    % process, and Windows refuses to let the linker overwrite a mapped image.
    % Unload it first, then MEASURE that the output file is writable rather
    % than discovering it from ld's message three attempts later.
    localReleaseAndCheckOutput(fullfile(outputFolder, ...
        ['mexGateway.' mexext()]));

    [fallbackReason, openMpFlagName, compilerLog] = localBuild(baseArgument, ...
        options.OpenMp);

    % The previously loaded binary must be released before the new one can be
    % queried; a private MEX function cannot be cleared by name from here.
    clear mex %#ok<CLMEX>
    mexState = referenceSystem.mexInfo();
    if ~mexState.built || mexState.sofaRelease == ""
        error('referenceSystem:buildMex:gatewayNotLoadable', ...
            ['The build produced no loadable gateway at "%s". The captured ', ...
            'compiler log follows:\n%s'], mexState.file, compilerLog);
    end

    % openMp comes from the BINARY, never from whether mex() threw. Until
    % revision 1.44 this field was set true simply because the build command
    % had not raised an error, which is not the same claim at all: a mex
    % variable assignment the platform's options file does not use is accepted
    % and ignored, so the build succeeds and _OPENMP is never defined. That is
    % exactly what happened on MinGW64, where buildMex reported openMp true
    % while the gateway reported false and the report header said "OpenMP: no".
    % Two sources of truth for one fact, with nothing comparing them. There is
    % now one source, and it is the compiled artefact.
    if ~mexState.openMp && fallbackReason == ""
        fallbackReason = "the compiler accepted the OpenMP flags but the " + ...
            "binary reports _OPENMP undefined";
    end

    buildReport = struct( ...
        'file', mexState.file, ...
        'openMp', mexState.openMp, ...
        'openMpFlags', openMpFlagName, ...
        'openMpFallback', fallbackReason, ...
        'sourceCount', numel(sourceFile), ...
        'sofaRelease', mexState.sofaRelease, ...
        'leapSecondsSummary', mexState.leapSecondsSummary, ...
        'duration', toc(startTime), ...
        'compilerLog', compilerLog);

    % THE MANIFEST IS WRITTEN LAST, AFTER THE BUILD SUCCEEDED. If the compile
    % fails, no manifest exists and the next setup rebuilds - which is the
    % right default. Written first, a failed build would leave a manifest
    % claiming sources that were never compiled.
    manifestFile = fullfile(packageFolder, 'private', 'mexGateway.sources');
    fileId = fopen(manifestFile, 'w');
    if fileId < 0
        warning('referenceSystem:buildMex:manifestNotWritten', ...
            ['The gateway was built but its source manifest %s could not ', ...
            'be written, so setup_referenceSystem cannot compare digests ', ...
            'and falls back to timestamps. Check write access to the ', ...
            'private folder and build again.'], manifestFile);
        return
    end
    fprintf(fileId, '%d\n', referenceSystem.mexSourceDigest(toolboxRoot));
    fclose(fileId);
end

% =========================== local functions ===========================

function [fallbackReason, flagName, compilerLog] = localBuild(baseArgument, ...
        tryOpenMp)
%LOCALBUILD Detect the OpenMP flag spelling, then compile once.
%   Returns why OpenMP is not expected, or "", the name of the spelling
%   that took effect, and the captured compiler log of the build. It does
%   not return whether OpenMP is present: that is a property of the binary
%   and the caller reads it from mexInfo.
%
%   WHY A PROBE RATHER THAN TRIAL BUILDS. Which variable name mex honours is a
%   property of the platform's options file, not of the compiler family, and
%   the two do not line up: Windows with MSVC wants COMPFLAGS and /openmp,
%   Windows with MinGW is a GCC toolchain wanting -fopenmp, Unix wants CFLAGS
%   and LDFLAGS. An assignment mex does not use is accepted and silently
%   ignored, so the spelling has to be established by experiment.
%
%   Revision 1.44 established it by building the whole toolbox with each
%   spelling in turn and asking the binary afterwards. That was correct and
%   cost 203 seconds on MinGW64, because the first spelling tried was wrong and
%   255 sources were compiled twice. The question is settled here instead by a
%   five-line C file that FAILS TO COMPILE unless _OPENMP is defined, run
%   through mex -c: about a second per candidate, no linking, no loading, and
%   the same answer. The full build then happens exactly once.
%
%   The order below is measured rather than assumed. On R2026a with MinGW64 the
%   spelling that takes effect is CFLAGS and LDFLAGS -- the Unix names, on
%   Windows -- which is not what the platform would lead one to guess and is
%   why the ordering is recorded here rather than reasoned about again.
%
%   Optimisation flags are deliberately not bundled with the OpenMP concern.
%   They were, and when the assignment was ignored the -O3 went with it, so the
%   build quietly lost its optimisation as well. One concern per flag.

    fallbackReason = "";
    flagName = "";

    % 9.1.2: every build of a GCC or clang toolchain forbids floating-point
    % contraction, the OpenMP one and the serial one alike (see
    % localContractionFlag). It rides in the CFLAGS assignment the build makes
    % anyway, never in a second assignment of the same variable.
    contractionFlag = localContractionFlag();

    if ~tryOpenMp
        fallbackReason = "OpenMp was set false by the caller";
    elseif ismac
        fallbackReason = "Apple clang ships without OpenMP support";
    else
        [variant, rejected] = localDetectOpenMpFlags();
        if ~isempty(variant)
            try
                compilerLog = localCompile([ ...
                    localWithCFlag(variant.flag, contractionFlag), ...
                    baseArgument]);
                flagName = variant.name;
                return
            catch cause
                % A locked output file is not an OpenMP problem and must not
                % be recorded as one. Falling through to the non-OpenMP build
                % here would fail again for the same reason, and if it ever
                % succeeded it would produce a serial binary blamed on a
                % compiler flag - a silent wrong answer of exactly the kind
                % revision 1.44 recorded. Abort instead.
                if localIsLockedOutput(cause.message)
                    localRaiseLocked(cause.message);
                end
                fallbackReason = "the probe accepted " + variant.name + ...
                    " but the full build failed with it (" + ...
                    string(cause.message) + ")";
            end
        else
            fallbackReason = "no OpenMP flag spelling took effect: " + ...
                join(rejected, "; ");
        end
    end

    try
        compilerLog = localCompile([ ...
            localWithCFlag({}, contractionFlag), baseArgument]);
    catch cause
        if localIsLockedOutput(cause.message)
            localRaiseLocked(cause.message);
        end
        error('referenceSystem:buildMex:buildFailed', ...
            'The MEX build failed: %s', cause.message);
    end
end

function flag = localContractionFlag()
%LOCALCONTRACTIONFLAG The compiler flag that forbids floating-point contraction.
%   "-ffp-contract=off" for a GCC or clang toolchain (Linux, macOS, MinGW on
%   Windows) and "" for Microsoft Visual C++.
%
%   WHY. C lets a compiler evaluate a*b + c as one fused multiply-add where
%   the processor has the instruction, rounding once instead of twice. GCC
%   does so by default (-ffp-contract=fast) as soon as the target has FMA,
%   and MATLAB's Linux build of a MEX file evidently targets it: MEASURED
%   on GitHub's ubuntu-latest image with R2026a (referenceSystem CI run
%   49210346037, 2026-12-14), iauFal03 and iauFaf03 differed from the Windows
%   build in 217 and 62 of the 799 epochs of tests/data/fundargIers.csv, by
%   up to 5.8e-13 rad against a tolerance of 1e-15. REPRODUCED WITHOUT MATLAB
%   with gcc 13.3 on the same sources and fixture: -O2 gives 0 epochs over
%   the tolerance, -O2 -mfma gives exactly 217 and 62, and
%   -O2 -mfma -ffp-contract=off gives 0 again. The polynomial of the mean
%   anomaly reaches 1.7e9 arcseconds per century, so one differently rounded
%   product is 2.4e-7 arcsec, which is the 1.2e-12 rad step seen.
%
%   The toolbox promises the results of the unmodified SOFA release, the same
%   on every platform, and several tests compare bit for bit. So contraction
%   is switched off rather than a tolerance widened per platform.
%
%   Microsoft Visual C++ is left alone: its default /fp:precise passed the
%   same comparison in the same run, and it has no -ffp-contract spelling.

    flag = "";
    if ispc && ~localSelectedCompilerIsMinGw()
        return
    end
    flag = "-ffp-contract=off";
end

function assignment = localWithCFlag(assignment, extraFlag)
%LOCALWITHCFLAG Add one compiler flag to the CFLAGS assignment of a mex call.
%   assignment is a cell row of mex variable assignments such as
%   {'CFLAGS="$CFLAGS -fopenmp"', 'LDFLAGS="$LDFLAGS -fopenmp"'}, or {}.
%   extraFlag is a string scalar; "" returns assignment unchanged.
%
%   THE FLAG JOINS THE EXISTING CFLAGS ASSIGNMENT WHEN THERE IS ONE, and a
%   new 'CFLAGS="$CFLAGS <flag>"' is appended only when there is none. Two
%   assignments of the same variable in one mex call are not relied on: which
%   of them $CFLAGS then expands from is not documented. CFLAGS is the name
%   mex honours for GCC on Unix and, measured on R2026a, for MinGW64 too
%   (localBuild); the OpenMP probe proves the same assignment took effect
%   whenever OpenMP is built.

    if extraFlag == ""
        return
    end

    isCFlags = startsWith(string(assignment), "CFLAGS=");
    if any(isCFlags)
        k = find(isCFlags, 1);
        existing = string(assignment{k});
        % The assignment ends with its closing quote; the flag goes before it.
        assignment{k} = char(insertBefore(existing, strlength(existing), ...
            " " + extraFlag));
    else
        assignment = [assignment, ...
            {char("CFLAGS=""$CFLAGS " + extraFlag + """")}];
    end
end

function tf = localSelectedCompilerIsMinGw()
%LOCALSELECTEDCOMPILERISMINGW Whether the selected C compiler is MinGW.
%   false when no compiler is selected or the configuration cannot be read;
%   the callers then treat a Windows machine as a Microsoft toolchain, and
%   every flag spelling is still proved by a probe or by the build itself.

    tf = false;
    try
        configuration = mex.getCompilerConfigurations('C', 'Selected');
        tf = ~isempty(configuration) && ...
            contains(configuration(1).Name, "MinGW", 'IgnoreCase', true);
    catch
        % No selected compiler to interrogate.
    end
end

function compilerLog = localCompile(mexArgument)
%LOCALCOMPILE One mex call, its console output captured and returned, not printed.
%   mex prints its own progress and the compiler's; evalc keeps it off the
%   console (handover section B.1, principle 10). On failure mex raises and its message carries the
%   compiler errors, so nothing a caller needs is lost with the capture.

    % Called through evalc below, which the analyser cannot read.
    compileGateway = @() mex(mexArgument{:}); %#ok<NASGU>
    compilerLog = string(evalc('compileGateway()'));
end

function localReleaseAndCheckOutput(outputFile)
%LOCALRELEASEANDCHECKOUTPUT Unload any mapped gateway and prove it is writable.
%   clear mex first, because the common case is a gateway this very session
%   loaded and the unload usually succeeds. Then ask the operating system
%   whether the file can be opened for writing, which is the property the
%   linker is about to need: Windows maps a loaded image with FILE_SHARE_READ,
%   so an open for writing is refused while it is mapped. Nothing is written
%   and the handle is closed immediately.
%
%   The check is here rather than left to the linker because ld's message
%   names a path and a permission and not a cause, and because the OpenMP
%   search would otherwise run first and attribute the failure to a flag.

    % clear mex UNLOADS the gateway so the next build can overwrite it.
    clear mex %#ok<CLMEX>

    if ~isfile(outputFile)
        return
    end

    fileId = fopen(outputFile, 'r+');
    if fileId >= 0
        fclose(fileId);
        return
    end

    localRaiseLocked("the existing gateway could not be opened for writing");
end

function tf = localIsLockedOutput(message)
%LOCALISLOCKEDOUTPUT Recognise a locked output file across linkers.
%   GNU ld says "cannot open output file ... Permission denied"; MSVC link
%   says "LNK1104: cannot open file" or "Access is denied". Matching several
%   spellings is not defensive padding: the point of the classification is to
%   stop this failure being reported as an OpenMP one, and a missed spelling
%   restores exactly that confusion.

    message = string(message);
    tf = contains(message, "cannot open output file", 'IgnoreCase', true) || ...
        contains(message, "Permission denied", 'IgnoreCase', true) || ...
        contains(message, "LNK1104", 'IgnoreCase', true) || ...
        contains(message, "Access is denied", 'IgnoreCase', true);
end

function localRaiseLocked(detail)
%LOCALRAISELOCKED One diagnosis and one cure, in place of the linker's message.

    error('referenceSystem:buildMex:outputFileLocked', ...
        ['The existing mexGateway is still mapped into this MATLAB ', ...
        'process, so the linker cannot overwrite it (%s).\n\n', ...
        'Windows locks a mapped DLL and every ancestor folder of it, which ', ...
        'is the same handle that prevents the toolbox folder being ', ...
        'deleted.\n\nRESTART MATLAB and build before calling anything else. ', ...
        'That is the reliable cure, not the last resort: on R2026a with ', ...
        'MinGW64 and OpenMP live, "clear mex" was MEASURED not to release ', ...
        'the mapped gateway, and the relink failed again until MATLAB was ', ...
        'shut down.\n\n"clear mex" then referenceSystem.buildMex is still ', ...
        'worth one attempt, since it costs a second and does work when no ', ...
        'OpenMP thread pool is holding the library. ', ...
        'referenceSystem.teardownReferenceSystem reports which case you are ', ...
        'in.'], detail);
end

function [variant, rejected] = localDetectOpenMpFlags()
%LOCALDETECTOPENMPFLAGS Which flag spelling actually defines _OPENMP here.
%   The probe compiles only when _OPENMP is defined, so mex -c succeeding is
%   itself the answer; nothing has to be linked, loaded or called. Compiler
%   output is captured rather than shown, because a rejected candidate prints
%   an alarming error that is an expected part of the search.

    variant = [];
    rejected = strings(0, 1);

    probeFolder = tempname;
    if ~mkdir(probeFolder)
        rejected(end+1, 1) = "could not create a probe folder";
        return
    end
    removeProbe = onCleanup(@() rmdir(probeFolder, 's'));

    probeFile = fullfile(probeFolder, 'rsOpenMpProbe.c');
    writelines([ ...
        "/* buildMex probe: compiles only when _OPENMP is defined. */"
        "#ifndef _OPENMP"
        "#error OpenMP is not enabled"
        "#endif"
        "int rsOpenMpProbe(void) { return 1; }"], probeFile);

    candidate = localOpenMpFlagVariants();
    for k = 1:numel(candidate)
        % Called through evalc below, which the analyser cannot read.
        compileProbe = @() mex('-c', candidate(k).flag{:}, ...
            '-outdir', probeFolder, probeFile); %#ok<NASGU>
        try
            evalc('compileProbe()');
            variant = candidate(k);
            return
        catch cause
            firstLine = strtrim(extractBefore(string(cause.message) + newline, ...
                newline));
            rejected(end+1, 1) = candidate(k).name + " (" + firstLine + ")"; %#ok<AGROW>
        end
    end
end

function variant = localOpenMpFlagVariants()
%LOCALOPENMPFLAGVARIANTS The spellings worth probing, most likely first.
%   The selected compiler decides the order only. Every candidate is proved by
%   the probe before it is used, so a wrong guess costs about a second.

    % No selected compiler to interrogate gives false; the probe still decides.
    isMinGw = localSelectedCompilerIsMinGw();

    gccUnixNames = struct('name', "CFLAGS/LDFLAGS -fopenmp", ...
        'flag', {{'CFLAGS="$CFLAGS -fopenmp"', 'LDFLAGS="$LDFLAGS -fopenmp"'}});
    gccWindowsNames = struct('name', "COMPFLAGS/LINKFLAGS -fopenmp", ...
        'flag', {{'COMPFLAGS="$COMPFLAGS -fopenmp"', ...
                  'LINKFLAGS="$LINKFLAGS -fopenmp"'}});
    msvc = struct('name', "COMPFLAGS /openmp", ...
        'flag', {{'COMPFLAGS="$COMPFLAGS /openmp"'}});
    % 9.1.2: THE LLVM RUNTIME BEFORE THE CLASSIC ONE. /openmp is Microsoft's
    % OpenMP 2.0, which has no min and max reduction; mex/rsCore.c uses both,
    % so the probe accepted /openmp, the full build failed with it and the
    % gateway came out serial (GitHub windows-latest, Microsoft Visual C++
    % 2026, run 49210346037: "OpenMP: no"). /openmp:llvm implements the newer
    % clauses. A compiler too old to know it rejects the probe, and the classic
    % spelling is tried next as before.
    msvcLlvm = struct('name', "COMPFLAGS /openmp:llvm", ...
        'flag', {{'COMPFLAGS="$COMPFLAGS /openmp:llvm"'}});

    if ~ispc
        variant = gccUnixNames;
    elseif isMinGw
        % Measured on R2026a with MinGW64: the Unix names are the ones mex
        % honours, despite the platform.
        variant = [gccUnixNames, gccWindowsNames, msvc];
    else
        variant = [msvcLlvm, msvc, gccWindowsNames, gccUnixNames];
    end
end
