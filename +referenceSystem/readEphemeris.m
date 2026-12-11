function ephemeris = readEphemeris(kernelFile, options)
%READEPHEMERIS Furnish NAIF kernels into the SPICE pool and record what was furnished.
%
%   ephemeris = readEphemeris(kernelFile)
%   ephemeris = readEphemeris(kernelFile, Name, Value)
%
%   THIS CHANGES PROCESS-WIDE STATE: the kernels are loaded into the one SPICE
%   pool of the MATLAB session, which every MICE call sees, not only this
%   package's. The only function in the toolbox that loads SPICE kernels. It reads
%   each kernel's comment area, records identity rather than content, refuses
%   combinations that would be wrong in ways nothing downstream could notice,
%   and only then loads the set - in place of the set it loaded before.
%
% INPUT ARGUMENTS
%   Name         Size   Type              Units  Description
%   ----         ----   ----              -----  -----------
%   kernelFile   1xK    string | char     -      ABSOLUTE kernel paths, or bare
%                                                  file names which() finds on
%                                                  the MATLAB path (9.1), in
%                                                  load order.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name              Size   Type      Default  Description
%   ----              ----   ----      -------  -----------
%   ExpectedEphemeris 1x1    string    ""       Planetary ephemeris the kernels
%                                               must name, e.g. "DE440". When
%                                               the SPKs name one generation,
%                                               it must be that one; when they
%                                               name several, it must be one
%                                               of them; otherwise
%                                               mismatchedGeneration. When no
%                                               comment area names one, it is
%                                               taken as the caller's
%                                               declaration, with the
%                                               generationNotVerified warning.
%                                               Empty checks nothing and
%                                               reports what the files name.
%   AllowGenerations  1xG    string    []       Generations the caller has
%                                               DECIDED belong together, e.g.
%                                               ["DE440" "DE441"]. A mixed set
%                                               is always accepted; naming it
%                                               here stops the warning, for
%                                               exactly that set and nothing
%                                               wider. Empty warns on any
%                                               mixture, which is the default.
%   Digest            1x1    logical   true     Compute a SHA-256 of each file.
%
% OUTPUT ARGUMENTS
%   Name              Size   Type      Units  Description
%   ----              ----   ----      -----  -----------
%   ephemeris         1x1    struct    -      Handle for the body-state functions.
%   .meta             1x1    struct    -      Provenance, fields below.
%   .meta.file        Kx1    string    -      Absolute paths as furnished.
%   .meta.digest      Kx1    string    -      SHA-256, or "" when Digest false.
%   .meta.ephemeris   1x1    string    -      Planetary ephemeris named by the
%                                             SPK comment areas; for a mixed
%                                             set the names sorted and joined
%                                             with "+", e.g. "DE440+DE441";
%                                             the value of ExpectedEphemeris
%                                             when none names one. Read
%                                             generationVerified before
%                                             believing it.
%   .meta.generations 1xG    string    -      Every distinct planetary ephemeris
%                                             named across the comment areas.
%                                             Normally one entry; more when the
%                                             set mixes generations, which is
%                                             accepted with the mixedGenerations
%                                             warning unless AllowGenerations
%                                             names exactly that set.
%   .meta.generationVerified
%                     1x1    logical   -      True when the name was READ from a
%                                             comment area; false when nothing
%                                             could be read and the field is the
%                                             caller's own declaration.
%   .meta.toolkit     1x1    string    -      cspice_tkvrsn('TOOLKIT').
%   .meta.bodies      Nx6    table     -      Bodies the set covers, in the
%                                             ephemerisBodies layout; the
%                                             accuracy columns are NaN.
%
% METHOD
%   IDENTITY TRAVELS AND BULK DOES NOT. de440.bsp is about 2.6 GB and
%   sb441-n16.bsp about 650 MB against a whole toolbox of roughly two megabytes.
%   Nothing here copies, caches or bundles a kernel; meta records the filename
%   and a digest, which is what a result must carry to be reproducible and what
%   an archive can afford to carry. This is the rule data/README.md states and
%   the same rule mexSourceDigest applies to the C sources.
%
%   THE KERNEL PAIRING IS MEASURED, NOT DECLARED. SB441-N16 pairs with
%   DE440/441 and SB431-N16 with DE430; mixing generations shifts the
%   barycentre by of order 100 km, and nothing downstream would report it.
%   Each SPK names the planetary ephemeris it expects in its own comment area,
%   which cspice_dafec reads, so the pairing is checked against what the files
%   say rather than against what the caller believes. A set that names more
%   than one generation is accepted with a warning, never refused: comparing
%   two generations is ordinary work, and the choice is the caller's.
%
%   A LEAPSECONDS KERNEL IS REFUSED, AND THAT IS A DESIGN RULE RATHER THAN AN
%   INCONVENIENCE. cspice_spkezr takes TDB seconds past J2000 directly and
%   convertTimeScale already reaches TDB, so a .tls would install a second
%   leap-second authority beside leapSecondTable, and a silent one, because
%   the two agree until the day a leapSecondTable("load") override is
%   installed and SPICE does not see it. Refusing the file makes that
%   impossible by construction.
%
%   ONE FURNISHED SET IS LIVE AT A TIME. SPICE keeps one kernel pool per
%   process and answers from whatever is loaded, whatever struct a caller
%   passes. So every check runs before anything is loaded - a refused set
%   leaves the pool as it was - and loading unloads the set this function
%   loaded last. The MICE consumers (barycentricBodyState, geocentricBodyState,
%   bodyRotationElements, rotationIcrfToBodyFixed) refuse a struct whose
%   kernels are not exactly the loaded SPK and binary PCK files with
%   staleEphemeris, so an older result cannot quietly read a newer set. To
%   compare two generations, furnish them together in one call. Inside a
%   parfor worker the pool is the worker's own: call this function there.
%
%   THE RECORD OF WHAT WAS LOADED IS KEPT BETWEEN CALLS, in a persistent
%   variable of this file. clear functions, clear all or clear readEphemeris
%   erases it while the kernels stay loaded, so the next call cannot unload
%   them and the old set stays in the pool beside the new one. After such a
%   clear, run cspice_kclear before calling this function again.
%
%   THE TOOLKIT VERSION IS A CHECKED PRECONDITION AND NOT AN ASSUMPTION, because
%   pck00011.tpc's Mars system data used with Toolkit N0066 or earlier may cause
%   fatal run-time memory corruption in the calling process rather than a wrong
%   number. NAIF ships pck00011_n0066.tpc for that case. The check costs one
%   call to cspice_tkvrsn and this function refuses rather than proceeds.
%
% ACCURACY
%   Not applicable; this function computes nothing. The accuracy of a state
%   obtained through the furnished kernels is the kernel's own - about 1 m for
%   DE440 in the current century, the tier the toolbox adopts as its target.
%   A kernel does not state that figure, so the PositionError and
%   VelocityError columns of meta.bodies, and of ephemerisBodies for this set,
%   are NaN.
%
% ERRORS
%   referenceSystem:readEphemeris:pathNotAbsolute
%       A kernel path is neither absolute nor a bare file name on the
%       MATLAB path (since 9.0; bare names since 9.1).
%   referenceSystem:readEphemeris:miceUnavailable
%   referenceSystem:readEphemeris:fileNotFound
%   referenceSystem:readEphemeris:leapSecondKernelRefused
%   referenceSystem:readEphemeris:mismatchedGeneration
%   referenceSystem:readEphemeris:toolkitTooOld
%
% WARNINGS
%   referenceSystem:readEphemeris:mixedGenerations
%       The furnished kernels name more than one planetary ephemeris. A
%       WARNING and not an error: the choice of models and
%       of their combination belongs to the caller, and comparing two
%       generations is ordinary work. Silenced for a set named in
%       AllowGenerations.
%   referenceSystem:readEphemeris:generationNotVerified
%       ExpectedEphemeris was given and no comment area names a generation, so
%       the pairing could not be measured. A warning and not an error: a kernel
%       without that metadata is unusual, not wrong, and refusing it would make
%       a good file unusable over a comment.
%
% REFERENCES
%   NAIF SPICE Toolkit, MICE for MATLAB, https://naif.jpl.nasa.gov/naif/toolkit_MATLAB.html
%   NAIF generic kernels, https://naif.jpl.nasa.gov/pub/naif/generic_kernels/
%   JPL SSD small-body SPKs, https://ssd.jpl.nasa.gov/ftp/eph/small_bodies/asteroids_de441/
%   Folkner, W.M. et al., 2014, IPN Progress Report 42-196 (DE430/DE431).
%   downloadData("SPICE") fetches the kernel set into dataPool().
%
% EXAMPLE
%   % Needs MICE on the path and the kernels from downloadData("SPICE").
%   t = referenceSystem.datetimeToEpoch(datetime(2023, 3, 1), "TT");
%   [~, pool] = referenceSystem.dataPool();     % kernels: <pool>/SPICE
%   eph = referenceSystem.readEphemeris(fullfile(pool.SPICE, "de440s.bsp"));
%   r = referenceSystem.geocentricBodyState("moon", t, Ephemeris = eph);
%
% KEYWORDS
%   SPK, kernel, NAIF, MICE, DE440, ephemeris, provenance, digest, furnsh
%
% See also BARYCENTRICBODYSTATE, GEOCENTRICBODYSTATE, EPHEMERISBODIES,
%          DOWNLOADDATA.
%
% -------------------------------------------------------------------------
% referenceSystem v9.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-28 11:10 (CEST, UTC+02:00)
% Revised: 2026-12-11 15:10 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    arguments
        kernelFile (1,:) string {mustBeNonempty}
        options.ExpectedEphemeris (1,1) string = ""
        options.AllowGenerations (1,:) string = string.empty
        options.Digest (1,1) logical = true
    end

    % THE REFUSALS COME FIRST, BEFORE MICE IS EVEN LOOKED FOR. A .tls must be
    % refused on a machine without MICE too, or the guard would only hold where
    % it is least likely to be tested.
    localRefuseLeapSecondKernel(kernelFile);
    kernelFile = reshape(resolveFilePath(kernelFile, "readEphemeris", ...
        "kernelFile"), 1, []);

    missing = ~isfile(kernelFile);
    if any(missing)
        error('referenceSystem:readEphemeris:fileNotFound', ...
            ['%d of %d kernels were not found; the first is "%s". Kernels ', ...
            'are not bundled: referenceSystem.downloadData("SPICE") fetches ', ...
            'them into the SPICE folder of referenceSystem.dataPool(). ', ...
            'Note that sb441-n16.bsp is a JPL SSD file and is NOT on the ', ...
            'NAIF generic tree.'], ...
            sum(missing), numel(kernelFile), kernelFile(find(missing, 1)));
    end

    toolkit = localRequireMice();
    localRequireToolkitVersion(kernelFile, toolkit);

    absolutePath = strings(numel(kernelFile), 1);
    for k = 1:numel(kernelFile)
        info = dir(kernelFile(k));
        absolutePath(k) = string(fullfile(info.folder, info.name));
    end

    digest = strings(numel(kernelFile), 1);
    if options.Digest
        for k = 1:numel(kernelFile)
            digest(k) = fileSha256(absolutePath(k));
        end
    end

    [namedEphemeris, generationVerified, generations] = localCheckPairing( ...
        absolutePath, options.ExpectedEphemeris, options.AllowGenerations);

    % Loaded last, after every refusal above, in place of the previous set.
    localFurnish(absolutePath);

    ephemeris = struct('meta', struct( ...
        'file', absolutePath, ...
        'digest', digest, ...
        'ephemeris', namedEphemeris, ...
        'generations', generations, ...
        'generationVerified', generationVerified, ...
        'toolkit', toolkit, ...
        'bodies', localCoveredBodies(absolutePath)));
end

% =========================== local functions ===========================

function localFurnish(absolutePath)
%LOCALFURNISH Unload the set loaded last, then load this one.
%   The record is this function's own: only readEphemeris furnishes kernels,
%   so only it can know what it loaded. Kernels loaded outside this toolbox
%   are left alone. The record is persistent and is lost on clear functions;
%   see METHOD.
    persistent furnished
    if isempty(furnished)
        furnished = strings(0, 1);
    end
    for k = 1:numel(furnished)
        cspice_unload(char(furnished(k)));
    end
    furnished = strings(0, 1);
    for k = 1:numel(absolutePath)
        cspice_furnsh(char(absolutePath(k)));
        furnished(end + 1, 1) = absolutePath(k); %#ok<AGROW> a handful of kernels
    end
end

function localRefuseLeapSecondKernel(kernelFile)
%LOCALREFUSELEAPSECONDKERNEL The leapseconds-kernel refusal, enforced.

    isLeapSecondKernel = endsWith(lower(kernelFile), ".tls");
    if any(isLeapSecondKernel)
        error('referenceSystem:readEphemeris:leapSecondKernelRefused', ...
            ['"%s" is a leapseconds kernel and this toolbox will not ', ...
            'furnish one. Loading it would install a second leap-second ', ...
            'authority beside leapSecondTable, silently, because the two ', ...
            'agree until a leapSecondTable("load") override is installed ', ...
            'and SPICE does not see it. None is needed: cspice_spkezr takes ', ...
            'TDB seconds past J2000 and convertTimeScale already produces ', ...
            'them.'], kernelFile(find(isLeapSecondKernel, 1)));
    end
end

function toolkit = localRequireMice()
%LOCALREQUIREMICE Resolve MICE or say exactly where to get it.

    if exist('cspice_tkvrsn', 'file') ~= 2 && exist('cspice_tkvrsn', 'file') ~= 3
        error('referenceSystem:readEphemeris:miceUnavailable', ...
            ['The NAIF MICE toolkit is not on the MATLAB path. It is free ', ...
            'and is at https://naif.jpl.nasa.gov/naif/toolkit_MATLAB.html . ', ...
            'Nothing else in this toolbox needs it: the bundled SOFA ', ...
            'provider works without it, at the accuracy ', ...
            'ephemerisBodies tabulates.']);
    end
    toolkit = string(cspice_tkvrsn('TOOLKIT'));
end

function localRequireToolkitVersion(kernelFile, toolkit)
%LOCALREQUIRETOOLKITVERSION The pck00011 crash, refused rather than risked.

    needsN0067 = any(endsWith(lower(kernelFile), "pck00011.tpc"));
    if ~needsN0067
        return
    end

    token = regexp(toolkit, 'N(\d+)', 'tokens', 'once');
    if isempty(token) || str2double(token{1}) < 67
        error('referenceSystem:readEphemeris:toolkitTooOld', ...
            ['pck00011.tpc carries Mars system rotation data that requires ', ...
            'SPICE Toolkit N0067 or newer; this toolkit reports "%s". With ', ...
            'an older toolkit the Mars, Phobos or Deimos orientation may ', ...
            'cause fatal run-time memory corruption in this process rather ', ...
            'than return a wrong number, which is why this is refused and ', ...
            'not warned about. NAIF ships pck00011_n0066.tpc for older ', ...
            'toolkits.'], toolkit);
    end
end

function [namedEphemeris, generationVerified, generations] = localCheckPairing( ...
        absolutePath, expected, allowed)
%LOCALCHECKPAIRING The generation pairing, answered from the comment areas.
%
%   The comment area is the kernel's own statement of which planetary ephemeris
%   it belongs to; commnt -r prints it and cspice_dafec reads it. Asking the
%   file is the difference between a measured pairing and a declared one.
%
%   IT NEVER REFUSES A COMBINATION. Two labels can differ for
%   a reason that is not a different fit - DE440 and DE441 are one solution
%   over two spans - and a user comparing two generations deliberately is
%   doing ordinary work. The disagreement is reported, in meta.generations and
%   in a warning; the judgement is the caller's. The one thing still refused
%   is a stated ExpectedEphemeris that none of the files supports, because
%   that is a check the caller explicitly asked to have made.
%
%   AND IT REPORTS WHEN IT COULD NOT ASK. When no comment area names a
%   generation, meta.ephemeris carries the caller's own ExpectedEphemeris,
%   which would be indistinguishable from a measured value. So
%   generationVerified is returned beside the name, false means nothing was
%   read from any file, and a caller who stated an expectation is warned
%   rather than quietly agreed with.

    isSpk = endsWith(lower(absolutePath), ".bsp");
    named = strings(0, 1);

    for k = find(isSpk).'
        comment = localReadCommentArea(absolutePath(k));
        token = regexp(strjoin(comment, " "), 'DE-?(\d{3})', 'tokens', 'once');
        if ~isempty(token)
            named(end + 1, 1) = "DE" + string(token{1}); %#ok<AGROW>
        end
    end

    generations = reshape(unique(named), 1, []);

    if isempty(named)
        namedEphemeris = expected;
        generationVerified = false;
        if expected ~= ""
            % ONE WARNING, NOT AN ERROR. A kernel whose comment area names no
            % generation is unusual but not wrong, and refusing it would make
            % a legitimate file unusable over a piece of METADATA. What may
            % not happen is silence: the caller asserted a pairing, nothing
            % confirmed it, and meta.generationVerified now says so on every
            % call rather than only in this message.
            warning('referenceSystem:readEphemeris:generationNotVerified', ...
                ['ExpectedEphemeris is "%s" and NO furnished kernel names ', ...
                'a planetary ephemeris in its comment area, so the ', ...
                'expectation could not be checked against anything. ', ...
                'meta.ephemeris carries your declaration, not a measured ', ...
                'value, and meta.generationVerified is false. The pairing ', ...
                'is meant to be measured; this is the case where it ', ...
                'cannot be.'], expected);
        end
        return
    end
    generationVerified = true;

    distinct = unique(named);
    if numel(distinct) > 1
        % IT WARNS. IT DOES NOT REFUSE. Mixing generations is not harmless,
        % but it is now reported - in meta.generations and in the warning -
        % so the choice is not between refusing and silence. And the check
        % compares LABELS: DE440 and DE441 were fit to the SAME DATA SET and
        % differ only in the lunar core damping assumption - below 1 m in the
        % planets over DE440's span and below 2 m in the Moon across
        % 1970-2020 (Park et al. 2021, AJ 161:105) - so refusing would block
        % a legitimate pairing and a deliberate comparison alike. The
        % judgement is the user's; this function's duty is to make sure they
        % cannot make it unknowingly.
        namedEphemeris = strjoin(sort(distinct), "+");
        if isempty(allowed) || ~all(ismember(distinct, allowed))
            warning('referenceSystem:readEphemeris:mixedGenerations', ...
                ['The furnished SPKs name more than one planetary ', ...
                'ephemeris in their comment areas: %s. This may be exactly ', ...
                'what you intend - DE440 and DE441 were fit to the same ', ...
                'data set and differ by under 1 m in the planets and under ', ...
                '2 m in the Moon over 1970-2020 (Park et al. 2021), and ', ...
                'comparing two generations deliberately is ordinary work. ', ...
                'It is NOT harmless if unintended: the barycentre moved ', ...
                'about 100 km between DE430 and DE440, and SPICE resolves ', ...
                'an overlapping body from whichever kernel was furnished ', ...
                'last. meta.generations lists what was found; name the set ', ...
                'in AllowGenerations once you have decided, and this ', ...
                'warning stops.'], strjoin(distinct, ", "));
        end
        if expected ~= "" && ~ismember(expected, distinct)
            error('referenceSystem:readEphemeris:mismatchedGeneration', ...
                ['ExpectedEphemeris is "%s" and the furnished kernels name ', ...
                '%s. A mixed set is allowed; a stated expectation that none ', ...
                'of the files supports is not, because you asked for it to ', ...
                'be checked.'], expected, strjoin(distinct, ", "));
        end
        return
    end

    namedEphemeris = distinct;
    if expected ~= "" && expected ~= namedEphemeris
        error('referenceSystem:readEphemeris:mismatchedGeneration', ...
            ['ExpectedEphemeris is "%s" but the kernels name "%s" in their ', ...
            'comment areas. The files are the authority here; correct the ', ...
            'expectation or furnish the kernels you meant.'], ...
            expected, namedEphemeris);
    end
end

function comment = localReadCommentArea(kernelPath)
%LOCALREADCOMMENTAREA Non-empty lines of one SPK's comment area.
%
%   cspice_dafec TAKES A DAF HANDLE, NOT A FILE NAME, and three arguments,
%   so the file is opened with cspice_dafopr and closed again on exit.

    handle = cspice_dafopr(char(kernelPath));
    closeHandle = onCleanup(@() cspice_dafcls(handle));
    comment = strings(0, 1);
    done = false;
    while ~done
        % string(chunk) AND NOT string(chunk(:)). cspice_dafec returns a CHAR
        % MATRIX of bufsiz rows by lenout columns, and string() of a char
        % matrix gives one string PER ROW - which is what a comment line is.
        % chunk(:) would flatten it column-major into single characters, and
        % the strjoin of the caller would then put a space between every
        % letter: "D E 4 4 0", which no pattern matches.
        [chunk, done] = cspice_dafec(handle, 100, 1000);
        comment = [comment; string(chunk)];   %#ok<AGROW>
    end
    clear closeHandle

    % THE PADDING IS NUL, NOT BLANK. The unused tail of each fixed-width
    % row comes back as char(0), which strtrim does not remove and which
    % turns a text file into a binary one the moment it is written out.
    comment = strip(erase(comment, char(0)));
    comment = comment(strlength(comment) > 0);
end

function bodies = localCoveredBodies(absolutePath)
%LOCALCOVEREDBODIES What the kernels contain, asked of the kernels.
%
%   The registry the MICE provider reports is the union of the SPK body tables,
%   not a hard-coded list: de440s.bsp and de440.bsp cover different intervals
%   and sb441-n16.bsp adds sixteen asteroids, so a fixed table would report a
%   body that cannot be evaluated the first time a different kernel was used.

    naifId = [];
    for k = 1:numel(absolutePath)
        if ~endsWith(lower(absolutePath(k)), ".bsp")
            continue
        end
        naifId = union(naifId, double(cspice_spkobj(char(absolutePath(k)), 100)));
    end
    naifId = naifId(:);

    % CANONICAL NAMES WHERE THEY EXIST, SYNTHETIC ONES ONLY WHERE THEY DO NOT.
    % This table first answered to "naif10" and never to "sun", which meant the
    % MICE provider could not be reached by any name a caller would use and the
    % whole point of the provider split - the SAME name working with either
    % source - was lost. The mapping is taken from ephemerisBodies rather than
    % restated, so there is still exactly one place that knows a body's NAIF
    % identifier. Asteroids and anything else the bundled registry does not
    % name keep the naif<id> form, which is addressable and honest.
    known = referenceSystem.ephemerisBodies();
    name = "naif" + string(naifId);
    for k = 1:numel(naifId)
        match = known.NaifId == naifId(k);
        if any(match)
            name(k) = known.Body(find(match, 1));
        end
    end

    count = numel(naifId);
    bodies = table( ...
        name, ...
        naifId, ...
        repmat("cspice_spkezr", count, 1), ...
        nan(count, 1), ...
        nan(count, 1), ...
        nan(count, 1), ...
        'VariableNames', ["Body", "NaifId", "Model", "PositionError", ...
        "VelocityError", "BodyIndex"]);

    % THE ACCURACY COLUMNS ARE NaN AND THAT IS DELIBERATE. A kernel does not
    % state its own accuracy, and inventing one here would be exactly the
    % "far below" this project refuses everywhere else. They are filled when a
    % measured comparison exists, such as a DE440 minus DE441 residual
    % measured rather than assumed negligible.
end
