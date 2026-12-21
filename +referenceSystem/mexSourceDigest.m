function digest = mexSourceDigest(toolboxRoot)
%MEXSOURCEDIGEST Content checksum of every C source the gateway is built from.
%
%   digest = mexSourceDigest() returns a checksum (not a hash) that changes
%   when any byte of any .c or .h file under mex/ of this toolbox changes, and
%   when such a file is added or removed. It is what setup_referenceSystem
%   uses to decide whether the compiled gateway is stale.
%
%   digest = mexSourceDigest(toolboxRoot) digests the mex/ folder of another
%   distribution folder instead.
%
%   WHY NOT TIMESTAMPS
%   ------------------
%   Because they do not survive the way this toolbox is delivered. A ZIP entry
%   stores naive local time with no time zone, so an archive built on a UTC
%   machine and unpacked on a UTC+2 one produces sources that appear two hours
%   OLDER than they are: a changed C source can arrive stamped earlier than
%   the gateway built from the old one, and a timestamp check then reports the
%   binary current.
%
%   A content checksum has no such failure mode. It is immune to the time zone,
%   to clock skew between machines, to a git checkout that writes every file
%   with the checkout time, and to an archive unpacked in any order.
%
% INPUT ARGUMENTS
%   Name          Size   Type     Units  Description
%   ----          ----   ----     -----  -----------
%   toolboxRoot   1x1    string   -      Distribution folder holding mex/.
%                                        Optional; default the folder this
%                                        toolbox is installed in, found from
%                                        this file's own location.
%
% OUTPUT ARGUMENTS
%   Name     Size   Type     Units  Description
%   ----     ----   ----     -----  -----------
%   digest   1x1    double   -      Checksum, a non-negative integer below
%                                   2^31. Equal checksums mean the sources
%                                   are unchanged; different ones mean they
%                                   are not.
%
% METHOD
%   Every .c and .h under mex/, at the top level and in every subfolder, sorted
%   by path so the result cannot depend on the order the file system lists
%   them. Each file contributes a position-weighted sum of its bytes together
%   with its length and its name, and the file digests are folded together in
%   sorted order.
%
%   THE TOP LEVEL IS GLOBBED SEPARATELY FROM THE RECURSIVE PATTERN. Whether
%   MATLAB's ** spans zero folder levels is not something to rely on from
%   memory, and the answer decides whether mexGateway.c, rsCore.c, rsCheb.c and
%   rsApi.c are seen at all - they are the only files here that ever change,
%   since sofa/ and iers/ are vendored and frozen. The union is correct under
%   either reading.
%
% ACCURACY
%   Not a cryptographic hash and not intended as one. It answers "did these
%   files change", not "did an adversary change them". A weighted sum detects
%   any single-byte edit; two simultaneous edits that exactly cancel are
%   possible in principle and are not a failure mode a build check needs to
%   defend against.
%
% ERRORS
%   referenceSystem:mexSourceDigest:noSources
%       No .c or .h file under <toolboxRoot>/mex.
%   referenceSystem:mexSourceDigest:unreadableSource
%       A path matching *.c or *.h cannot be read as a file (a folder of
%       that name, or no read permission). It is refused rather than
%       skipped: a skipped file would let a changed source read as current.
%
% REFERENCES
%   Handover section C.4 (MEX rules) and C.10 (installation).
%
% EXAMPLE
%   digest = referenceSystem.mexSourceDigest();
%   root = fileparts(fileparts(which('referenceSystem.mexInfo')));
%   sameDigest = referenceSystem.mexSourceDigest(root);
%
% KEYWORDS
%   build, staleness, digest, checksum, MEX
%
% See also BUILDMEX, SETUP_REFERENCESYSTEM, MEXINFO.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-27 18:30 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        % "" stands for this toolbox; resolved below rather than in a default
        % expression, which would be evaluated on every call.
        toolboxRoot (1,1) string = ""
    end

    if strlength(toolboxRoot) == 0
        toolboxRoot = string(fileparts(fileparts(mfilename('fullpath'))));
    end

    mexFolder = fullfile(toolboxRoot, 'mex');
    entry = [dir(fullfile(mexFolder, '*.c')); dir(fullfile(mexFolder, '*.h')); ...
        dir(fullfile(mexFolder, '**', '*.c')); dir(fullfile(mexFolder, '**', '*.h'))];
    if isempty(entry)
        error('referenceSystem:mexSourceDigest:noSources', ...
            'No C sources under %s.', mexFolder);
    end

    % Sorted and de-duplicated, because the two globs overlap wherever ** does
    % span zero levels, and because dir order is not a contract.
    sourcePath = unique(string(fullfile({entry.folder}', {entry.name}')));

    % The checksum's constants. positionModulus keeps each byte's weight
    % below 2^16 (65521 is the largest prime below it, as in Adler-32);
    % checksumModulus is 2^31 - 1, a prime, so every sum stays an exact
    % integer in a double; foldFactor mixes the files in sorted order.
    positionModulus = 65521;
    checksumModulus = 2147483647;
    foldFactor = 31;

    digest = 0;
    for k = 1:numel(sourcePath)
        % A FILE THAT CANNOT BE READ IS REFUSED, NEVER SKIPPED. Skipping it
        % left its bytes out of the digest, so a changed but unreadable source
        % read as unchanged and the stale gateway was kept.
        fileId = -1;
        if ~isfolder(sourcePath(k))
            fileId = fopen(sourcePath(k), 'r');
        end
        if fileId < 0
            error('referenceSystem:mexSourceDigest:unreadableSource', ...
                ['%s matches a C source pattern but cannot be read as a ', ...
                'file. It is refused rather than left out of the digest, ', ...
                'which would let a changed source read as current. Make it ', ...
                'readable or remove it.'], sourcePath(k));
        end
        byte = fread(fileId, inf, '*uint8');
        fclose(fileId);

        % Position weighting so that a transposition is not invisible. The
        % weight is kept under 65521 and the byte under 256, so the largest
        % term is about 1.7e7 and a ten-megabyte file still sums well inside
        % the 2^53 a double represents exactly.
        position = mod((1:numel(byte))', positionModulus);
        fileDigest = mod(sum(double(byte) .* position), checksumModulus);

        [~, name, extension] = fileparts(sourcePath(k));
        nameDigest = mod(sum(double(char(name + extension))), checksumModulus);

        digest = mod(digest * foldFactor + fileDigest + numel(byte) + nameDigest, ...
            checksumModulus);
    end
end
