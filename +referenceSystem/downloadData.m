function manifest = downloadData(varargin)
%DOWNLOADDATA Download referenceSystem's data products into the data pool.
%
%   manifest = downloadData(DataPool = folder)
%   manifest = downloadData(products, DataPool = folder)
%   manifest = downloadData(products, DataPool = folder, Name = Value)
%
%   THE ONE FUNCTION OF THE TOOLBOX THAT USES THE NETWORK, as the
%   organisation's data-pool convention requires. It runs only when YOU call
%   it, with the absolute folder to fill (DataPool, required). Without
%   products it downloads every default product of referenceSystem.dataCatalogue - the
%   two IERS Earth orientation series and the full SPICE kernel set, about
%   840 MB on a first run - into the data pool, states the size before the
%   first transfer, and skips every file already there. downloadData(["EOP", "SPICE"]) names the
%   products; downloadData("EOP") takes the two EOP series alone.
%
%   Nothing in the toolbox calls it: not setup_referenceSystem, not a test of
%   the fast tier, not a workflow on a pull request. The setup prints what is
%   missing and names this function; the user decides when bytes move.
%
% INPUT ARGUMENTS
%   Name       Size   Type     Units  Description
%   ----       ----   ----     -----  -----------
%   products   1xP    string   -      Products to download: "EOP", "SPICE"
%                                     or both, in any order. Default both.
%                                     The names are the pool folders and the
%                                     fields of referenceSystem.dataPool's
%                                     location.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size  Type              Default   Description
%   ----        ----  ----              -------   -----------
%   Set         1x1   string            "all"     Kernel content, cumulative
%                                                 in this order: "minimal",
%                                                 "orientation",
%                                                 "smallBodies" (adds the
%                                                 646 MB sb441-n16.bsp) or
%                                                 "all" (adds also the
%                                                 legacy de421.bsp, which no
%                                                 other value reaches).
%   Span        1x1   string            "both"    Planetary ephemeris issue:
%                                                 "short" (de440s.bsp),
%                                                 "full" (de440.bsp) or
%                                                 "both".
%   Series      1xS   string            empty     EOP series to download, by
%                                                 readEop's names. Empty means
%                                                 the catalogue's defaults,
%                                                 "EOP 20 C04" and
%                                                 "finals2000A". Needs "EOP"
%                                                 among the products.
%   DataPool    1x1   string            ""        ABSOLUTE path of the folder
%                                                 to fill, an existing folder:
%                                                 the files go to its product
%                                                 folders EOP and SPICE.
%                                                 REQUIRED (since 9.0 it is not
%                                                 looked up). To use the folder
%                                                 DATAPOOL names, pass
%                                                 referenceSystem.dataPool().
%   Overwrite   1x1   logical           false     Download a file again even
%                                                 when it is present.
%   MaxAge      1x1   duration          days(7)   An EOP series younger than
%                                                 this is kept; the IERS
%                                                 rewrites them daily.
%   Timeout     1x1   double            900       Seconds per transfer.
%   Verbose     1x1   logical           true      Print the plan and each
%                                                 transfer (see METHOD).
%   FileID      1x1   double            -1        File identifier from fopen
%                                                 the messages also go to; -1
%                                                 none (R8, logbook).
%   ShowOnScreen 1x1  logical           true      Print the messages on screen.
%   Downloader  1x1   function_handle   []        Called as Downloader(url,
%                                                 target, timeout); it must
%                                                 write target or raise. []
%                                                 means websave. The seam a
%                                                 test injects so it never
%                                                 touches the network.
%   Catalogue   Mx12  table             empty     Rows to use INSTEAD of
%                                                 dataCatalogue(), in its
%                                                 layout. Empty means the
%                                                 built-in one. For a private
%                                                 mirror, and for tests that
%                                                 need a known digest. Held
%                                                 to the same rules (no
%                                                 leapseconds kernel; File
%                                                 is the Url's last path
%                                                 element).
%
% OUTPUT ARGUMENTS
%   Name           Size   Type      Units  Description
%   ----           ----   ----      -----  -----------
%   manifest       Nx10   table     -      One row per selected file.
%   .Product       Nx1    string    -      "EOP" or "SPICE".
%   .Series        Nx1    string    -      EOP series; "" for a kernel.
%   .File          Nx1    string    -      File name, as the server
%                                          publishes it.
%   .Url           Nx1    string    -      Source.
%   .Path          Nx1    string    -      Where it is, or would be, in the
%                                          pool.
%   .Bytes         Nx1    double    B      Catalogue size (planning).
%   .Sha256        Nx1    string    -      Catalogue digest; "" for EOP.
%   .State         Nx1    string    -      "present", "fetched" or
%                                          "FAILED | reason".
%   .BytesOnDisk   Nx1    double    B      Measured size; NaN if absent.
%   .Sha256OnDisk  Nx1    string    -      Measured SHA-256; "" if absent.
%
% METHOD
%   EVERY FILE IS WRITTEN UNDER ITS UPSTREAM NAME: the last path
%   element of its Url, exactly what a download by hand gives. Nothing is
%   renamed, unpacked or moved after the transfer, and a Catalogue row whose
%   File differs from that name is refused before any transfer.
%
%   THE FOLDER TO FILL IS THE CALLER'S, AND WITHOUT ONE THE CALL REFUSES.
%   DataPool is required and is not looked up; referenceSystem.dataPool
%   checks it (absolute, an existing folder) before any transfer. Files go to
%   <DataPool>/EOP and <DataPool>/SPICE, spelled by referenceSystem.dataPool
%   alone. There is no fallback inside the toolbox folder.
%
%   A KERNEL IS SKIPPED WHEN IT IS PRESENT WITH THE RECORDED DIGEST. One that
%   is present with ANOTHER digest is left untouched and reported as FAILED:
%   overwriting a file a person put in the pool is not this function's call,
%   and Overwrite = true is how the person makes it. A fresh transfer whose
%   digest disagrees with the catalogue is discarded. AN EOP SERIES IS
%   SKIPPED WHEN IT IS YOUNGER THAN MaxAge: the IERS rewrites it daily, so
%   no digest can be recorded and age is the question a user has.
%
%   EVERY TRANSFER GOES TO A TEMPORARY NAME AND IS MOVED ONLY WHEN COMPLETE
%   (and, for a kernel, verified), so an interruption never leaves a
%   truncated file under the real name. A truncated EOP series parses and
%   silently shortens the usable epoch range; a truncated kernel fails deep
%   inside cspice_furnsh.
%
%   EVERY ENTRY IS ATTEMPTED AND EVERY FAILURE RECORDED, THEN ONE WARNING.
%   A function that throws returns nothing, so raising on the third of
%   ten files would destroy the record of the two that arrived. With the
%   built-in transfer, a failed row also names the files the server's
%   directory listing holds with the same extension, which turns a renamed
%   file into a fix rather than a dead end.
%
%   THIS FUNCTION PRINTS ITS PLAN AND PROGRESS UNDER Verbose, which defaults
%   to true here, an exception to the rule that Verbose defaults to false.
%   The toolbox's printing rule (handover section B.1, principle 10): the
%   installer summary of setup_referenceSystem, these plan and progress lines
%   of downloadData under Verbose, the opt-in framework output of runTestSuite and the
%   root-level CI gate runTest_referenceSystem may print; nothing else does.
%   The size has to be stated before anything moves, and a 646 MB transfer
%   that shows nothing is indistinguishable from a hang. Verbose = false
%   silences it.
%
% ACCURACY
%   Not applicable; the function transfers files and computes no quantity.
%   BytesOnDisk and Sha256OnDisk are measured from the file on disk; Bytes
%   is the catalogue's planning figure.
%
% ERRORS
%   referenceSystem:downloadData:unknownSet
%   referenceSystem:downloadData:unknownSpan
%   referenceSystem:downloadData:unknownSeries
%       Series names a series the catalogue does not hold.
%   referenceSystem:downloadData:seriesWithoutEop
%       Series is given but "EOP" is not among the products.
%   referenceSystem:downloadData:badDownloader
%       Downloader is neither [] nor a scalar function handle.
%   referenceSystem:downloadData:badCatalogue
%       Catalogue lacks a variable of dataCatalogue's layout.
%   referenceSystem:downloadData:leapSecondKernelInCatalogue
%       Catalogue holds a .tls file. leapSecondTable is the one leap-second
%       authority, and SPICE does not see its overrides.
%   referenceSystem:downloadData:renamedFile
%       A catalogue row's File is not the last path element of its Url;
%       every file keeps the name its server publishes.
%   referenceSystem:downloadData:folderNotWritable
%       A product folder below the pool could not be created. Raised before
%       any transfer.
%   referenceSystem:downloadData:dataPoolRequired
%       DataPool was not given. The folder to fill is not looked up (since
%       9.0): no environment variable and no preference is read.
%   referenceSystem:dataPool:pathNotAbsolute
%   referenceSystem:dataPool:pathIsAFile
%   referenceSystem:dataPool:noSuchFolder
%       DataPool is relative, a file, or does not exist. Raised by
%       referenceSystem.dataPool before any transfer; see there.
%   referenceSystem:downloadData:nothingWritten
%       Raised for one entry when the Downloader returned without writing
%       the file, and caught: that row's State reads "FAILED | " and the
%       message.
%   referenceSystem:downloadData:digestMismatch
%       Raised for one kernel whose transfer has another SHA-256 than the
%       catalogue, and caught: the transfer is discarded and the row FAILS.
%
% WARNINGS
%   referenceSystem:downloadData:incompleteFetch
%       At least one row FAILED. A warning, not an error, because the
%       manifest is the result and must survive a failed transfer. Inspect
%       State and run again.
%
% REFERENCES
%   docs/DATA_POOL.md sections 5 and 6; handover sections B.1 and C.10.
%
% EXAMPLE
%   catalogue = referenceSystem.dataCatalogue();     % what would come, offline
%   % NOT RUN here: these lines use the network and write into the folder
%   % named (your own pool in place of E:\DATAPOOL).
%   %   pool = "E:\DATAPOOL";
%   %   eopManifest = referenceSystem.downloadData("EOP", DataPool = pool);
%   %   eop = referenceSystem.readEop(eopManifest.Path(1));
%   %   kernelManifest = referenceSystem.downloadData("SPICE", ...
%   %       DataPool = pool, Set = "orientation", Span = "short");
%
% KEYWORDS
%   download, data pool, EOP, C04, finals2000A, SPICE, kernel, NAIF, IERS
%
% See also DATACATALOGUE, DATAPOOL, SETUP_REFERENCESYSTEM, READEOP, READEPHEMERIS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-11-30 20:45 (CET, UTC+01:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments (Repeating)
        varargin
    end
    [options, dataPairs, leading] = referenceSystem.internal.optionsEntry( ...
        "downloadData", ["MaxAge" "Downloader" "Catalogue"], varargin, 1);
    products = leadingArguments(leading{:});
    data = dataArguments(dataPairs{:});
    for dataName = string(fieldnames(data))'
        options.(dataName) = data.(dataName);
    end
    isBuiltInDownloader = isempty(options.Downloader);
    if isBuiltInDownloader
        options.Downloader = @localWebsave;
    end
    if ~isa(options.Downloader, 'function_handle') || ~isscalar(options.Downloader)
        error('referenceSystem:downloadData:badDownloader', ...
            ['Downloader must be a function handle called as ', ...
            'Downloader(url, target, timeout), or [] for the built-in ', ...
            'websave transfer; it is a %s.'], class(options.Downloader));
    end

    rows = localSelectRows(products, options);

    % THE POOL, BEFORE ANYTHING ELSE TOUCHES THE DISK OR THE NETWORK.
    % REQUIRED, NEVER LOOKED UP (9.0): the caller says where bytes go.
    if strlength(strtrim(options.DataPool)) == 0
        error('referenceSystem:downloadData:dataPoolRequired', ...
            ['DataPool is required: the absolute path of the existing ', ...
            'folder to fill (docs/DATA_POOL.md section 1). It is not looked ', ...
            'up since 9.0; pass DataPool = referenceSystem.dataPool() to ', ...
            'use the folder the environment variable DATAPOOL names.']);
    end
    [~, location] = referenceSystem.dataPool(DataPool = options.DataPool);
    count = height(rows);
    target = strings(count, 1);
    for k = 1:count
        target(k) = string(fullfile(location.(rows.Product(k)), rows.File(k)));
    end
    for product = unique(rows.Product).'
        localRequireFolder(location.(product));
    end

    manifest = table(rows.Product, rows.Series, rows.File, rows.Url, target, ...
        rows.Bytes, rows.Sha256, strings(count, 1), nan(count, 1), ...
        strings(count, 1), 'VariableNames', ["Product", "Series", "File", ...
        "Url", "Path", "Bytes", "Sha256", "State", "BytesOnDisk", "Sha256OnDisk"]);

    manifest = localMarkPresent(manifest, options);
    pending = find(strlength(manifest.State) == 0);
    if options.Verbose
        localAnnouncePlan(manifest, pending, count, location.root, options);
    end

    manifest = localFetchPending(manifest, pending, options, isBuiltInDownloader);

    failed = startsWith(manifest.State, "FAILED");
    if options.Verbose
        localAnnounceOutcome(manifest, failed, options);
    end
    if any(failed)
        warning('referenceSystem:downloadData:incompleteFetch', ...
            ['%d of %d file(s) could not be fetched; the other %d are fine. The ', ...
            'returned manifest carries a FAILED row for each. First failure: %s'], ...
            sum(failed), count, sum(~failed), manifest.State(find(failed, 1)));
    end
end

% =========================== local functions ===========================

function rows = localSelectRows(products, options)
%LOCALSELECTROWS The catalogue rows this call selects, after the rule checks.
%   Nothing here touches the disk or the network: the catalogue is held to
%   its rules and filtered by products, Set, Span and Series.

    products = unique(products, 'stable');
    catalogue = referenceSystem.dataCatalogue();
    if ~isempty(options.Catalogue)
        catalogue = localCallerCatalogue(options.Catalogue, catalogue);
    end
    if any(endsWith(lower(catalogue.File), ".tls"))
        error('referenceSystem:downloadData:leapSecondKernelInCatalogue', ...
            ['A leapseconds kernel is in the catalogue, which is not ', ...
            'allowed: leapSecondTable is the single leap-second authority and ', ...
            'SPICE does not see its overrides.']);
    end
    % D137: A FILE IS STORED UNDER THE NAME ITS SERVER PUBLISHES, never
    % renamed, so a manual download and this function give the same file.
    upstream = regexprep(catalogue.Url, '^.*/', '');
    renamed = find(catalogue.File ~= upstream, 1);
    if ~isempty(renamed)
        error('referenceSystem:downloadData:renamedFile', ...
            ['Catalogue row "%s" names the file %s, but %s publishes it as ', ...
            '%s. Files are stored under the name the server publishes ', ...
            '(docs/DATA_POOL.md section 2); set File to %s.'], ...
            catalogue.File(renamed), catalogue.File(renamed), ...
            catalogue.Url(renamed), upstream(renamed), upstream(renamed));
    end
    selected = false(height(catalogue), 1);
    if any(products == "SPICE")
        selected = selected | (catalogue.Product == "SPICE" & ...
            localSelectKernels(catalogue, options.Set, options.Span));
    end
    selected = selected | localSelectSeries(catalogue, products, options.Series);
    rows = catalogue(selected, :);
end

function manifest = localMarkPresent(manifest, options)
%LOCALMARKPRESENT State of every file already in the pool, before any transfer.
%   A kernel is "present" with the recorded digest and FAILED with another;
%   an EOP series is "present" while younger than MaxAge. Anything left with
%   an empty State is to be fetched.

    for k = 1:height(manifest)
        if options.Overwrite || ~isfile(manifest.Path(k))
            continue
        end
        if manifest.Product(k) == "EOP"
            age = datetime('now') - datetime(dir(manifest.Path(k)).datenum, ...
                'ConvertFrom', 'datenum');
            if age <= options.MaxAge
                manifest.State(k) = "present";
            end
        else
            [manifest.BytesOnDisk(k), manifest.Sha256OnDisk(k)] = ...
                localSizeAndSha256(manifest.Path(k));
            if manifest.Sha256OnDisk(k) == manifest.Sha256(k)
                manifest.State(k) = "present";
            else
                manifest.State(k) = "FAILED | " + manifest.Path(k) + " is present " + ...
                    "with another SHA-256 than the catalogue's; left as it is " + ...
                    "(Overwrite = true replaces it)";
            end
        end
    end
end

function manifest = localFetchPending(manifest, pending, options, isBuiltInDownloader)
%LOCALFETCHPENDING Attempt every pending transfer and record each outcome (D98).

    for n = 1:numel(pending)
        k = pending(n);
        if options.Verbose
            localAnnounceTransfer(n, numel(pending), manifest.File(k), ...
                manifest.Bytes(k), options);
        end
        try
            localFetch(manifest(k, :), options.Downloader, options.Timeout);
            manifest.State(k) = "fetched";
            [manifest.BytesOnDisk(k), manifest.Sha256OnDisk(k)] = ...
                localSizeAndSha256(manifest.Path(k));
        catch failure
            manifest.State(k) = "FAILED | " + string(failure.message);
            if isBuiltInDownloader
                manifest.State(k) = manifest.State(k) + ...
                    localSuggestAlternatives(manifest.Url(k), options.Timeout);
            end
        end
    end
end

function localAnnouncePlan(manifest, pending, count, poolRoot, options)
%LOCALANNOUNCEPLAN The size stated before anything moves (Verbose only, D135).

    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8
    say(['referenceSystem.downloadData: %d of %d file(s) to fetch, ', ...
        '~%.0f MB, into %s; %d already present.\n'], numel(pending), count, ...
        sum(manifest.Bytes(pending), 'omitnan')/1e6, poolRoot, ...
        sum(manifest.State == "present"));
end

function localAnnounceTransfer(n, pendingCount, file, bytes, options)
%LOCALANNOUNCETRANSFER One progress line per transfer (Verbose only).

    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8
    say('  fetching %d/%d  %-34s ~%.0f MB\n', n, pendingCount, file, bytes/1e6);
end

function localAnnounceOutcome(manifest, failed, options)
%LOCALANNOUNCEOUTCOME The closing count line (Verbose only).

    say = @(varargin) referenceSystem.internal.logbook(sprintf(varargin{:}), ...
        options.FileID, options.ShowOnScreen);                 % R8
    say('referenceSystem.downloadData: %d fetched, %d present, %d failed.\n', ...
        sum(manifest.State == "fetched"), sum(manifest.State == "present"), ...
        sum(failed));
end

function selected = localSelectKernels(catalogue, setName, spanName)
%LOCALSELECTKERNELS Kernel rows of a cumulative Set and an exclusive Span.
%   "all" MEANS ALL (D99): every content group, the legacy de421.bsp
%   included, which no other value of Set reaches. "smallBodies" is
%   everything but that legacy kernel.

    switch setName
        case "minimal"
            wanted = "minimal";
        case "orientation"
            wanted = ["minimal", "orientation"];
        case "smallBodies"
            wanted = ["minimal", "orientation", "smallBodies"];
        case "all"
            wanted = ["minimal", "orientation", "smallBodies", "legacy"];
        otherwise
            error('referenceSystem:downloadData:unknownSet', ...
                ['Set is "%s"; it must be "minimal", "orientation", ', ...
                '"smallBodies" or "all", which accumulate in that order. The ', ...
                'length of the planetary ephemeris is the separate option Span.'], ...
                setName);
    end
    switch spanName
        case "both"
            wantedSpan = ["any", "short", "full"];
        case {"short", "full"}
            wantedSpan = ["any", spanName];
        otherwise
            error('referenceSystem:downloadData:unknownSpan', ...
                ['Span is "%s"; it must be "short" (de440s.bsp, 1849-2150), ', ...
                '"full" (de440.bsp, 1550-2650) or "both". The two files are ', ...
                'one integration over two spans.'], spanName);
    end
    selected = ismember(catalogue.Set, wanted) & ismember(catalogue.Span, wantedSpan);
end

function selected = localSelectSeries(catalogue, products, series)
%LOCALSELECTSERIES EOP rows: the requested series, or the catalogue's defaults.

    isEop = catalogue.Product == "EOP";
    if ~isempty(series) && ~any(products == "EOP")
        error('referenceSystem:downloadData:seriesWithoutEop', ...
            ['Series names %s, but "EOP" is not among the products %s. Add ', ...
            '"EOP", or leave Series out.'], strjoin(series, ", "), strjoin(products, ", "));
    end
    if ~any(products == "EOP")
        selected = false(height(catalogue), 1);
        return
    end
    if isempty(series)
        selected = isEop & catalogue.Default;
        return
    end
    unknown = series(~ismember(series, catalogue.Series(isEop)));
    if ~isempty(unknown)
        error('referenceSystem:downloadData:unknownSeries', ...
            'Series "%s" is not catalogued; the catalogue holds %s.', ...
            unknown(1), strjoin(catalogue.Series(isEop), ", "));
    end
    selected = isEop & ismember(catalogue.Series, series);
end

function catalogue = localCallerCatalogue(given, builtIn)
%LOCALCALLERCATALOGUE A caller's catalogue, in the layout of dataCatalogue.
%   Taken by variable name, so the order does not matter; converted to the
%   built-in classes, so the rest of the function sees one layout.

    required = string(builtIn.Properties.VariableNames);
    missing = required(~ismember(required, string(given.Properties.VariableNames)));
    if ~isempty(missing)
        error('referenceSystem:downloadData:badCatalogue', ...
            'A Catalogue must carry the variables %s; it is missing %s.', ...
            strjoin(required, ", "), strjoin(missing, ", "));
    end
    catalogue = table(string(given.Product), string(given.Series), ...
        string(given.File), string(given.Url), string(given.Set), ...
        string(given.Span), logical(given.Default), double(given.Bytes), ...
        lower(string(given.Sha256)), string(given.Licence), string(given.Purpose), ...
        string(given.Note), 'VariableNames', required);
end

function localRequireFolder(folder)
%LOCALREQUIREFOLDER Make a product folder, or say why it cannot be made.

    if isfolder(folder)
        return
    end
    [made, message] = mkdir(folder);
    if ~made
        error('referenceSystem:downloadData:folderNotWritable', ...
            'Cannot create "%s": %s', folder, message);
    end
end

function localFetch(entry, downloader, timeout)
%LOCALFETCH Transfer to a temporary name, check, then move into place.

    temporary = entry.Path + ".partial";
    cleanup = onCleanup(@() localDiscard(temporary));
    downloader(entry.Url, temporary, timeout);
    if ~isfile(temporary)
        error('referenceSystem:downloadData:nothingWritten', ...
            'The downloader returned without writing %s.', temporary);
    end
    if strlength(entry.Sha256) > 0
        digest = fileSha256(temporary);
        if digest ~= entry.Sha256
            error('referenceSystem:downloadData:digestMismatch', ...
                'The transfer of %s has SHA-256 %s; the catalogue records %s.', ...
                entry.File, digest, entry.Sha256);
        end
    end
    movefile(temporary, entry.Path, 'f');
end

function localDiscard(temporary)
%LOCALDISCARD Remove a partial transfer if one survived.

    if isfile(temporary)
        delete(temporary);
    end
end

function [bytes, digest] = localSizeAndSha256(file)
%LOCALSIZEANDSHA256 Size and SHA-256 of a file on disk, through the one hashing authority.

    bytes = dir(file).bytes;
    digest = fileSha256(file);
end

function localWebsave(url, target, timeout)
%LOCALWEBSAVE The built-in Downloader: one byte-exact HTTP transfer.

    websave(target, url, weboptions('Timeout', timeout, 'ContentType', 'binary'));
end

function suggestion = localSuggestAlternatives(url, timeout)
%LOCALSUGGESTALTERNATIVES Ask the parent directory what it actually holds.
%   NAIF, JPL SSD and the IERS serve directory listings, so a renamed file
%   can be found without a person going to look. Returns "" when the listing
%   cannot be read: a failed suggestion must never mask the failure itself.

    suggestion = "";
    try
        parts = split(url, "/");
        parent = join(parts(1:end - 1), "/") + "/";
        [~, ~, extension] = fileparts(parts(end));
        listing = string(webread(parent, weboptions('Timeout', timeout, ...
            'ContentType', 'text')));
        found = regexp(listing, 'href="([^"?/][^"]*)"', 'tokens');
        found = unique(string(cellfun(@(c) c{1}, found, 'UniformOutput', false)));
        if strlength(extension) > 0
            found = found(endsWith(found, extension));
        end
        if ~isempty(found)
            suggestion = " | " + parent + " holds: " + strjoin(found, ", ");
        end
    catch
        % Deliberately silent: see above.
    end
end

function products = leadingArguments(products)
% The optional positional arguments, as the arguments block declared them.
arguments
    products (1,:) string {mustBeMember(products, ["EOP", "SPICE"])} = ...
    ["EOP", "SPICE"]
end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.MaxAge (1,1) duration = days(7)
    data.Downloader = []
    data.Catalogue table = table()
end
end
