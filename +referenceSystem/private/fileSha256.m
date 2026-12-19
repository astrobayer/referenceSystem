function digest = fileSha256(fileName)
%FILESHA256 SHA-256 of a file, streamed so a 2.6 GB kernel does not load.
%
%   digest = fileSha256(fileName) returns the SHA-256 of the bytes of
%   fileName as 64 lowercase hexadecimal characters.
%
%   PACKAGE-PRIVATE, AND THE SINGLE AUTHORITY FOR HASHING A FILE.
%   downloadData checks every kernel with it and readEphemeris carries it
%   in meta.digest, and neither holds a copy of its own: two copies once
%   carried the same defect (see METHOD), and a repair reached only one of
%   them because nothing compared the two. One function is what makes the
%   FIPS test of downloadData cover both callers.
%
% INPUT ARGUMENTS
%   Name       Size   Type            Units  Description
%   ----       ----   ----            -----  -----------
%   fileName   1x1    string or char  -      An existing, readable file. The
%                                            caller has checked that it
%                                            exists.
%
% OUTPUT ARGUMENTS
%   Name       Size   Type    Units  Description
%   ----       ----   ----    -----  -----------
%   digest     1x1    string  -      SHA-256, 64 lowercase hex characters.
%
% METHOD
%   READ BY MATLAB, HASHED BY JAVA. The earlier copies passed a MATLAB buffer
%   to java.io.FileInputStream.read, which fills a COPY of it: the buffer
%   stayed zero, and every digest was the SHA-256 of that many zero bytes
%   (MEASURED 2026-11-28 in downloadKernels and 2026-11-30 in readEphemeris:
%   a file holding "abc" hashed to 709e80c8..., the digest of three zeros).
%   fread hands the bytes over and MessageDigest.update takes them by value,
%   in blocks of 1 MiB so the memory does not grow with the file.
%
% ACCURACY
%   Not applicable: a digest is exact or wrong. It is pinned to FIPS 180-2
%   Appendix B.1, SHA-256("abc"), by the downloadData test in TestEphemeris.
%
% ERRORS
%   (none raised here; fopen of a missing file returns -1 and fread then
%   raises MATLAB's own error, which callers prevent by checking first)
%
% REFERENCES
%   FIPS PUB 180-2, Secure Hash Standard, Appendix B.1.
%   Handover revision log, where the defect and its repair are recorded.
%
% EXAMPLE
%   % Package-private: runs only from a function inside +referenceSystem.
%   name = tempname(); id = fopen(name, 'w'); fwrite(id, 'abc'); fclose(id);
%   assert(fileSha256(name) == ...
%       "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
%   delete(name);
%
% KEYWORDS
%   SHA-256, digest, hash, provenance, kernel, file
%
% See also DOWNLOADDATA, READEPHEMERIS.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-11-30 18:58 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    digester = java.security.MessageDigest.getInstance('SHA-256');
    fileId = fopen(fileName, 'r');
    cleanup = onCleanup(@() fclose(fileId));
    while true
        block = fread(fileId, 1048576, '*uint8');
        if isempty(block)
            break
        end
        digester.update(typecast(block, 'int8'));
    end
    digest = string(lower(reshape(dec2hex(typecast( ...
        digester.digest(), 'uint8')).', 1, [])));
end
