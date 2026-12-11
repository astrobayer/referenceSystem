function [folder, location] = dataPool(options)
%DATAPOOL Optional helper: the absolute root of a data pool and its folders.
%
%   folder = dataPool(DataPool = path) checks path - absolute, an existing
%   folder - and returns it as the ROOT OF THE DATA POOL: one folder under
%   which downloaded data is kept by product, SPICE kernels in <pool>/SPICE
%   and Earth orientation series in <pool>/EOP.
%
%   folder = dataPool() returns the folder the environment variable DATAPOOL
%   names, for those who keep one pool per machine. Without the variable it
%   REFUSES rather than invent a folder.
%
%   [folder, location] = dataPool(...) also returns where each product of this
%   toolbox lives under that root, and which rule chose the root.
%
%   NO FUNCTION OF THE TOOLBOX CALLS THIS ONE FOR YOU (since 9.0, docs/
%   DATA_POOL.md section 1). The readers take the absolute path of a file,
%   downloadData takes the absolute folder to fill, and nothing is stored: you
%   call this helper yourself and pass its result on.
%
% INPUT ARGUMENTS
%   (none) Everything is a name-value option.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name                     Size   Type     Default  Description
%   ----                     ----   ----     -------  -----------
%   DataPool                 1x1    string   ""       ABSOLUTE path of the pool
%                                                     root, an existing folder.
%                                                     It is checked and returned,
%                                                     stored nowhere. "" means
%                                                     not given: DATAPOOL then
%                                                     decides.
%
% OUTPUT ARGUMENTS
%   Name                     Size   Type     Units  Description
%   ----                     ----   ----     -----  -----------
%   folder                   1x1    string   -      ABSOLUTE path of the pool
%                                                   root, an existing folder.
%   location                 1x1    struct   -      Fields listed below.
%   .root                    1x1    string   -      The same path as folder.
%   .source                  1x1    string   -      The rule that chose it:
%                                                   "argument" or "DATAPOOL".
%   .SPICE                   1x1    string   -      <root>/SPICE, where
%                                                   downloadData writes kernels.
%   .EOP                     1x1    string   -      <root>/EOP, where
%                                                   downloadData writes EOP.
%
% METHOD
%   THE ROOT COMES FROM THE CALLER, OR FROM ONE VARIABLE (docs/DATA_POOL.md
%   section 1, revised by the owner on 2026-12-11), the same in every
%   astrobayer toolbox:
%     1. the DataPool argument of this call;
%     2. getenv("DATAPOOL");
%     3. otherwise referenceSystem:dataPool:noDataPool.
%   An environment variable holding only blanks counts as unset. A candidate
%   that is set decides: one that is relative, a file or no folder is refused
%   and is not passed over for the next rule.
%
%   NOTHING IS STORED AND NOTHING IS CREATED (since 9.0). Through 8.x
%   dataPool(newFolder) wrote the shared preference astrobayer/dataPool,
%   dataPool("reset") discarded it, the preference was the third rule, and a
%   root that did not exist was created on query. All four are gone: a stored
%   location is invisible in a script, which is what the rule "every function
%   takes absolute paths" removes, and a setup or a query that creates a
%   folder decides where data live without being asked. A leftover preference
%   is inert: it is not read, written or removed.
%
%   A RELATIVE ROOT IS REFUSED, NOT RESOLVED. It would name a different
%   folder after every cd; through 8.x it was resolved against the current
%   folder. "." and ".." segments of an absolute root are folded away.
%
%   THE LAYOUT IS BY PRODUCT AND SHARED. One copy of each product, whichever
%   toolbox fetched it, so NonGravForces and this toolbox read one de440s.bsp.
%   The two folder names are spelled here and nowhere else in the toolbox, and
%   case-exact, because a Linux runner reads "spice" and "SPICE" as two
%   folders. The product folders are NOT created on query: the downloader
%   that writes into one creates it, and a reader that finds none reports it.
%
%   ONE AUTHORITY FOR THE LAYOUT, AND THIS IS IT. downloadData,
%   setup_referenceSystem, the test suite and its report all take the fields
%   of location; none of them composes a product path of its own. Only the
%   test suite and the CI job call this function without DataPool, which is
%   how DATAPOOL reaches them and nothing else.
%
% ACCURACY
%   Not applicable; the function resolves a path and computes no numerical
%   quantity.
%
% ERRORS
%   referenceSystem:dataPool:noDataPool
%       No DataPool argument and DATAPOOL unset. Pass DataPool, or set
%       DATAPOOL (Windows: setx DATAPOOL E:\DATAPOOL, then restart MATLAB).
%   referenceSystem:dataPool:pathNotAbsolute
%       The root that decided is a relative path.
%   referenceSystem:dataPool:pathIsAFile
%       The root that decided is an existing FILE.
%   referenceSystem:dataPool:noSuchFolder
%       The root that decided does not exist. Nothing creates it (since 9.0):
%       create the folder yourself.
%
% REFERENCES
%   docs/DATA_POOL.md, the organisation's convention for setup, tests and data
%   (sections 1-5 identical in every astrobayer repository). Handover section
%   C.10.
%
% EXAMPLE
%   % Where would downloaded data go below a folder? Nothing is stored.
%   [folder, location] = referenceSystem.dataPool(DataPool = tempdir);
%   disp(location.SPICE)
%
%   % NOT RUN here: the first line needs DATAPOOL, the second downloads about
%   % 830 MB of kernels into the folder named.
%   %   pool = referenceSystem.dataPool();
%   %   referenceSystem.downloadData("SPICE", DataPool = pool);
%
% KEYWORDS
%   data pool, DATAPOOL, pool root, absolute path, installation, kernels
%
% See also DOWNLOADDATA, DATACATALOGUE, SETUP_REFERENCESYSTEM
%
% -------------------------------------------------------------------------
% referenceSystem v9.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-08-21 18:05 (CEST, UTC+02:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        options.DataPool (1,1) string = ""
    end

    % THE ORDER OF DATA_POOL.md SECTION 1: THE CALLER'S FOLDER, ELSE THE ONE
    % VARIABLE. No preference is read (9.0).
    folder = strtrim(options.DataPool);
    source = "argument";
    if strlength(folder) == 0
        folder = strtrim(string(getenv("DATAPOOL")));
        source = "DATAPOOL";
    end

    if strlength(folder) == 0
        error('referenceSystem:dataPool:noDataPool', ...
            ['No data pool is named. Pass DataPool = <absolute folder>, or ', ...
            'set the environment variable DATAPOOL to the pool root ', ...
            '(Windows: setx DATAPOOL E:\\DATAPOOL, then restart MATLAB). ', ...
            'Nothing is stored and no preference is read since 9.0; ', ...
            'setup_referenceSystem prints which data go where.']);
    end

    requireAbsolutePath(folder, "dataPool");

    if isfile(folder)
        error('referenceSystem:dataPool:pathIsAFile', ...
            ['The data pool "%s" (from %s) is an existing FILE. Name a ', ...
            'folder.'], folder, source);
    end

    if ~isfolder(folder)
        error('referenceSystem:dataPool:noSuchFolder', ...
            ['The data pool "%s" (from %s) does not exist. Nothing creates ', ...
            'it since 9.0: create the folder yourself.'], folder, source);
    end

    % "." AND ".." FOLDED AWAY. what() answers for a folder that exists.
    resolved = what(char(folder));
    if ~isempty(resolved)
        folder = string(resolved(1).path);
    end

    % THE ONLY SPELLING OF THE PRODUCT FOLDERS IN THE TOOLBOX (D133).
    % Case-exact, as DATA_POOL.md section 2 requires of readers and writers.
    location = struct('root', folder, 'source', source, ...
        'SPICE', string(fullfile(folder, 'SPICE')), ...
        'EOP', string(fullfile(folder, 'EOP')));
end
