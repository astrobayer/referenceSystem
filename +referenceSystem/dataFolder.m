function [folder, location] = dataFolder(newFolder, options)
%DATAFOLDER Get or set the root of the data pool the toolbox downloads into.
%
%   folder = dataFolder() returns the ROOT OF THE DATA POOL: the one folder,
%   shared by every astrobayer toolbox, under which downloaded data is kept by
%   product. SPICE kernels live in <pool>/SPICE and Earth orientation series
%   in <pool>/EOP. Nothing downloaded is ever kept in the toolbox folder, and
%   there is no default inside it: without a configured pool this function
%   REFUSES rather than invent one.
%
%   [folder, location] = dataFolder() also returns where each product of this
%   toolbox lives under that root, and which rule chose the root.
%
%   folder = dataFolder(path) stores path as the pool root and returns it. It
%   is stored in the SHARED preference astrobayer/dataPool, which every
%   astrobayer setup given DataPool writes and every toolbox reads, so it is
%   made once for all of them and PERSISTS ACROSS SESSIONS; no startup.m is
%   needed. The retired preference referenceSystem/dataFolder is removed in
%   the same call, because the shared one supersedes it.
%
%   folder = dataFolder("reset") discards BOTH stored choices - the shared
%   astrobayer/dataPool, which other toolboxes read too, and the retired
%   referenceSystem/dataFolder - and returns the root the remaining rules
%   resolve to now, or "" when none does. A reset is a successful act, so it
%   does not raise when the pool is then unset.
%
%   folder = dataFolder(DataPool = path) uses path as the root FOR THIS CALL
%   ONLY and stores nothing. It is the explicit first rule below, and what an
%   installer that was told where the pool is passes on.
%
% INPUT ARGUMENTS
%   Name                     Size   Type     Units  Description
%   ----                     ----   ----     -----  -----------
%   newFolder                1x1    string   -      Pool root to store, the
%                                                   literal "reset" to discard
%                                                   the stored choices, or
%                                                   omitted to query.
%                                                   Default "".
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name                     Size   Type     Default  Description
%   ----                     ----   ----     -------  -----------
%   DataPool                 1x1    string   ""       Pool root for this call,
%                                                     stored nowhere. Wins over
%                                                     every other rule. "" means
%                                                     not given.
%
% OUTPUT ARGUMENTS
%   Name                     Size   Type     Units  Description
%   ----                     ----   ----     -----  -----------
%   folder                   1x1    string   -      ABSOLUTE path of the pool
%                                                   root, which exists on
%                                                   return; "" only after a
%                                                   "reset" that leaves no rule
%                                                   standing.
%   location                 1x1    struct   -      Fields listed below.
%   .root                    1x1    string   -      The same path as folder.
%   .source                  1x1    string   -      The rule that chose it:
%                                                   "argument", "DATAPOOL",
%                                                   "preference" (the shared
%                                                   astrobayer/dataPool), and
%                                                   for one release the
%                                                   fallbacks
%                                                   "legacyPreference" and
%                                                   "READING_DATA_POOL"; ""
%                                                   when none did.
%   .SPICE                   1x1    string   -      <root>/SPICE, where
%                                                   downloadKernels writes.
%   .EOP                     1x1    string   -      <root>/EOP, where
%                                                   downloadEop writes.
%
% METHOD
%   THE POOL ROOT IS RESOLVED IN THE ORGANISATION'S ONE ORDER (docs/
%   DATA_POOL.md section 1, approved by the owner on 2026-11-28), the same in
%   every astrobayer toolbox:
%     1. the DataPool argument of this call;
%     2. getenv("DATAPOOL");
%     3. the shared preference getpref('astrobayer', 'dataPool'), which
%        dataFolder(path) and every setup given DataPool write;
%     4. FOR ONE RELEASE ONLY, two fallbacks, each with the warning
%        referenceSystem:dataFolder:legacySource naming its replacement: the
%        retired preference getpref('referenceSystem', 'dataFolder'), then
%        getenv("READING_DATA_POOL");
%     5. otherwise referenceSystem:dataFolder:noDataPool. NOTHING IS WRITTEN
%        INTO THE TOOLBOX FOLDER AS A FALLBACK, because a download that lands
%        in a git checkout makes the checkout dirty and is a second copy of a
%        product another toolbox already holds.
%   An environment variable holding only blanks counts as unset.
%
%   THE ENVIRONMENT VARIABLE NOW OUTRANKS EVERY PREFERENCE (D134). Until 3.1
%   the stored preference came second and DATAPOOL third, so a preference
%   left by an older installation silently outranked the pool every other
%   toolbox followed (seen 2026-11-09 on the CI runner, NonGravForces #141).
%   With DATAPOOL above the preferences that override cannot happen, and the
%   warning that reported it, preferenceOverridesPool, is retired with it.
%
%   THE LAYOUT IS BY PRODUCT AND SHARED. One copy of each product, whichever
%   toolbox fetched it, so NonGravForces and this toolbox read one de440s.bsp.
%   The two folder names are spelled here and nowhere else in the toolbox, and
%   case-exact, because a Linux runner reads "spice" and "SPICE" as two
%   folders. The product folders are NOT created on query: the downloader
%   that writes into one creates it, and a reader that finds none reports it.
%
%   ONE AUTHORITY FOR THE LOCATION, AND THIS IS IT. downloadEop,
%   downloadKernels, setupReferenceSystem, the test suite and its report all
%   resolve through this function and read the fields of location; none of
%   them composes a path of its own. The two preference names are spelled
%   here and nowhere else in the package.
%
%   THE ROOT IS CREATED ON QUERY, WHICH IS A SIDE EFFECT AND IS INTENDED.
%   Every caller is about to read or write under it, and returning a path that
%   does not exist moves the mkdir into each of them. It is the pool, never
%   the toolbox, that is created.
%
%   A STORED PREFERENCE OR AN ENVIRONMENT VARIABLE IS INVISIBLE IN A SCRIPT,
%   which is the cost of configuration and is stated here rather than
%   discovered. Where that matters - a test, a published result, a CI run -
%   pass the folder explicitly: DataPool here, or CacheDir to downloadEop and
%   downloadKernels, which no rule above touches.
%
% ACCURACY
%   Not applicable; the function resolves a path and computes no numerical
%   quantity.
%
% ERRORS
%   referenceSystem:dataFolder:noDataPool
%       No rule named a pool root: no DataPool argument, DATAPOOL unset, no
%       stored preference and no retired fallback. Set DATAPOOL (Windows:
%       setx DATAPOOL E:\DATAPOOL), call referenceSystem.dataFolder(path)
%       once, or pass DataPool to any one astrobayer setup. Nothing is written
%       anywhere before this is raised.
%   referenceSystem:dataFolder:pathIsAFile
%       The resolved root is an existing FILE, so no folder can be made there.
%       Raised before anything is written, because mkdir would otherwise fail
%       later inside a transfer and report a kernel when the defect is in the
%       configuration.
%   referenceSystem:dataFolder:notCreated
%       The root does not exist and could not be created; the message carries
%       the reason the file system gave.
%
% WARNINGS
%   Each once per session and folder, so a CI log shows it and a loop does
%   not repeat it.
%   referenceSystem:dataFolder:legacySource
%       The root came from a fallback kept for one release: the retired
%       preference referenceSystem/dataFolder or READING_DATA_POOL. It still
%       answers; the message names the replacement (dataFolder(path), which
%       writes astrobayer/dataPool, or DATAPOOL). The fallbacks are removed in
%       the release after 3.1.
%   referenceSystem:dataFolder:oldLayout
%       A stored preference names a folder holding kernels or EOP series FLAT,
%       the per-toolbox layout before 3.0. Nothing reads files there, so the
%       preference is almost certainly a 2.x leftover: point it at the pool or
%       reset it, and move the files into <pool>/SPICE and <pool>/EOP.
%
% REFERENCES
%   docs/DATA_POOL.md, the organisation's data-pool convention (sections 1-5
%   identical in every astrobayer repository). Handover decisions D119, D133
%   and D134, section C.10.
%
% EXAMPLE
%   % Where does downloaded data go, and how do I name the pool?
%   [folder, location] = referenceSystem.dataFolder()  % refuses if unset
%   referenceSystem.dataFolder("E:\DATAPOOL");          % astrobayer/dataPool
%   referenceSystem.downloadKernels(Mode = "download"); % to E:\DATAPOOL\SPICE
%   referenceSystem.dataFolder("reset");                % DATAPOOL answers now
%
% KEYWORDS
%   data pool, DATAPOOL, data folder, preference, cache, installation, kernels
%
% See also DOWNLOADKERNELS, DOWNLOADEOP, SETUPREFERENCESYSTEM
%
% -------------------------------------------------------------------------
% referenceSystem v3.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-08-21 18:05 (CEST, UTC+02:00)
% Revised: 2026-11-28 21:30 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        newFolder (1,1) string = ""
        options.DataPool (1,1) string = ""
    end

    % D134: THE SHARED PREFERENCE OF DATA_POOL.md, AND THE RETIRED ONE, READ
    % FOR ONE RELEASE. Both names are spelled here and nowhere else.
    sharedGroup = 'astrobayer';
    sharedName = 'dataPool';
    retiredGroup = 'referenceSystem';
    retiredName = 'dataFolder';

    isReset = newFolder == "reset";
    if isReset
        localRemovePreference(sharedGroup, sharedName);
        localRemovePreference(retiredGroup, retiredName);
        newFolder = "";
    end

    if strlength(strtrim(newFolder)) > 0
        setpref(sharedGroup, sharedName, char(strtrim(newFolder)));
        localRemovePreference(retiredGroup, retiredName);
    end

    % D134: THE ORDER OF DATA_POOL.md SECTION 1, EACH RULE TRIED ONLY WHEN THE
    % ONE ABOVE IT IS SILENT.
    folder = strtrim(options.DataPool);
    source = "argument";
    if strlength(folder) == 0
        folder = strtrim(string(getenv("DATAPOOL")));
        source = "DATAPOOL";
    end
    if strlength(folder) == 0 && ispref(sharedGroup, sharedName)
        folder = strtrim(string(getpref(sharedGroup, sharedName)));
        source = "preference";
    end
    if strlength(folder) == 0 && ispref(retiredGroup, retiredName)
        folder = strtrim(string(getpref(retiredGroup, retiredName)));
        source = "legacyPreference";
    end
    if strlength(folder) == 0
        folder = strtrim(string(getenv("READING_DATA_POOL")));
        source = "READING_DATA_POOL";
    end

    if strlength(folder) == 0
        if isReset
            folder = "";
            location = struct('root', "", 'source', "", 'SPICE', "", 'EOP', "");
            return
        end
        error('referenceSystem:dataFolder:noDataPool', ...
            ['No data pool is configured, and referenceSystem keeps no ', ...
            'downloaded data in the toolbox folder. Set the environment ', ...
            'variable DATAPOOL to the pool root (Windows: setx DATAPOOL ', ...
            'E:\\DATAPOOL), or store it once with ', ...
            'referenceSystem.dataFolder(path), or pass DataPool = path to ', ...
            'any one astrobayer setup (it stores astrobayer/dataPool). ', ...
            'Kernels then go to <pool>/SPICE and EOP series to <pool>/EOP.']);
    end

    if isfile(folder)
        error('referenceSystem:dataFolder:pathIsAFile', ...
            ['The data pool "%s" (from %s) is an existing FILE, so no folder ', ...
            'can be made there. Name a directory, or a path that does not ', ...
            'exist yet.'], folder, source);
    end

    if ~isfolder(folder)
        [made, message] = mkdir(char(folder));
        if ~made
            error('referenceSystem:dataFolder:notCreated', ...
                'The data pool "%s" (from %s) could not be created: %s', ...
                folder, source, message);
        end
    end

    % ABSOLUTE FROM HERE ON. A relative root would resolve against whatever
    % the working directory happened to be when each caller ran, and two calls
    % in one session could then name different folders. what() answers for a
    % folder that now exists.
    resolved = what(char(folder));
    if ~isempty(resolved)
        folder = string(resolved(1).path);
    end

    % THE ONLY SPELLING OF THE PRODUCT FOLDERS IN THE TOOLBOX (D133).
    % Case-exact, as DATA_POOL.md section 2 requires of readers and writers.
    location = struct('root', folder, 'source', source, ...
        'SPICE', string(fullfile(folder, 'SPICE')), ...
        'EOP', string(fullfile(folder, 'EOP')));

    if ismember(source, ["preference", "legacyPreference", "READING_DATA_POOL"])
        localDiagnose(folder, source);
    end
end

function localRemovePreference(group, name)
%LOCALREMOVEPREFERENCE Discard one preference if it exists.
    if ispref(group, name)
        rmpref(group, name);
    end
end

function localDiagnose(folder, source)
%LOCALDIAGNOSE What a stored or retired rule can hide, said once.
%   Warnings, not errors: a configuration that was legal yesterday must not
%   stop a session today. Each is raised once per session for one folder,
%   keyed on the paths, so a test with its own scratch folders sees its
%   warning whatever ran before it.
    persistent raised
    if isempty(raised)
        raised = strings(0, 1);
    end

    if source == "legacyPreference" || source == "READING_DATA_POOL"
        key = "legacy|" + source + "|" + folder;
        if ~any(raised == key)
            raised(end + 1) = key;
            if source == "legacyPreference"
                label = "the retired preference referenceSystem/dataFolder";
                replacement = "the shared preference astrobayer/dataPool, " + ...
                    "referenceSystem.dataFolder(path)";
            else
                label = "READING_DATA_POOL";
                replacement = "the environment variable DATAPOOL";
            end
            warning('referenceSystem:dataFolder:legacySource', ...
                ['The data pool "%s" comes from %s, a fallback read for one ', ...
                'release only (docs/DATA_POOL.md section 1). Replace it with %s.'], ...
                folder, label, replacement);
        end
    end

    if source == "READING_DATA_POOL"
        return
    end

    flat = strings(1, 0);
    for pattern = ["*.bsp", "*.bpc", "*.tpc", "*.tf", "*.tls", ...
            "finals2000A*", "eopc04*"]
        entry = dir(fullfile(folder, pattern));
        flat = [flat, string({entry(~[entry.isdir]).name})]; %#ok<AGROW>
    end
    key = "oldLayout|" + folder;
    if ~isempty(flat) && ~any(raised == key)
        raised(end + 1) = key;
        shown = flat(1:min(3, numel(flat)));
        if numel(flat) > 3
            shown(end + 1) = sprintf("and %d more", numel(flat) - 3);
        end
        warning('referenceSystem:dataFolder:oldLayout', ...
            ['The stored data folder "%s" holds %d kernel or EOP file(s) at ', ...
            'its top level (%s), the layout before referenceSystem 3.0. ', ...
            'Since 3.0 it is the POOL ROOT and nothing reads files there. ', ...
            'Point the preference at the pool, referenceSystem.dataFolder(pool), ', ...
            'or discard it, referenceSystem.dataFolder("reset"), and move the ', ...
            'files into <pool>/SPICE and <pool>/EOP.'], ...
            folder, numel(flat), strjoin(shown, ", "));
    end
end
