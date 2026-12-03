function catalogue = dataCatalogue()
%DATACATALOGUE The data products this toolbox reads: source, files, pool folder.
%
%   catalogue = dataCatalogue()
%
%   Returns ONE ROW PER FILE of every product referenceSystem documents: the
%   IERS Earth orientation series and the NAIF/JPL SPICE kernels. It says where
%   each file comes from, what it is called, which folder below the data pool
%   it belongs in, how large it is and, for the kernels, its SHA-256. It
%   downloads nothing and needs no data pool.
%
%   This table is the SINGLE AUTHORITY for those facts (decision D135, the
%   organisation's plan D3 of 2026-11-29). setupReferenceSystem prints it with
%   [ok]/[missing] per file, referenceSystem.downloadData acts on it, and
%   section 6 of docs/DATA_POOL.md is the same table, kept in step by a test.
%
% INPUT ARGUMENTS
%   (none)
%
% OUTPUT ARGUMENTS
%   Name               Size   Type      Units  Description
%   ----               ----   ----      -----  -----------
%   catalogue          Nx12   table     -      One row per file.
%   .Product           Nx1    string    -      Pool folder, and the field of
%                                              referenceSystem.dataFolder's
%                                              location: "EOP" or "SPICE".
%   .Series            Nx1    string    -      EOP series name as readEop
%                                              knows it; "" for a kernel.
%   .File              Nx1    string    -      File name in the folder:
%                                              the last path element of
%                                              Url, as published (D137).
%   .Url               Nx1    string    -      Where the file is published.
%   .Set               Nx1    string    -      Kernel content group:
%                                              "minimal", "orientation",
%                                              "smallBodies" or "legacy";
%                                              "" for an EOP series.
%   .Span              Nx1    string    -      Kernel issue: "short", "full"
%                                              or "any"; "any" for EOP.
%   .Default           Nx1    logical   -      Fetched by a bare
%                                              downloadData() and listed by
%                                              setup.
%   .Bytes             Nx1    double    B      Size for planning. MEASURED
%                                              (see METHOD); NaN where no copy
%                                              has been measured.
%   .Sha256            Nx1    string    -      Lower-case SHA-256 of the
%                                              published kernel; "" for an
%                                              EOP series, which the IERS
%                                              rewrites daily.
%   .Licence           Nx1    string    -      Terms of the source.
%   .Purpose           Nx1    string    -      What needs it.
%   .Note              Nx1    string    -      Traps and pairing rules.
%
% METHOD
%   THE SIZES AND DIGESTS ARE MEASURED, NOT TRANSCRIBED. Every kernel row was
%   measured on 2026-11-30 (Python hashlib, read only) on the copies in
%   E:\DATAPOOL\SPICE, which the toolbox downloader (now downloadData) had
%   fetched from the URLs below
%   between 2026-11-08 and 2026-11-30. de440s.bsp and pck00011.tpc agree with
%   the digests test/data/SOURCES.json recorded on 2026-11-28, an
%   independent earlier measurement. The two default EOP series were measured
%   in E:\DATAPOOL\EOP the same day; they grow every day, so their size is a
%   planning figure and carries no digest.
%
%   EVERY FILE KEEPS THE NAME ITS SERVER PUBLISHES (D137, docs/DATA_POOL.md
%   section 2): File is the last path element of Url, so a file fetched by
%   hand and one fetched by downloadData are the same file under the same
%   name, and nothing is renamed after the download. The EOP 20 C04 series is
%   therefore eopc04.1962-now, as the IERS serves it; the names
%   eopc04_20.1962-now, eopc04_14_IAU2000.62-now and
%   eopc04_20_12h_dPsi_dEps.1984-now of 4.0 and 5.0 are no longer read. A
%   test asserts the identity for every row.
%
%   SET ACCUMULATES AND SPAN SELECTS, as the Set and Span options of
%   downloadData define them (D99, D114): Set "minimal" < "orientation" <
%   "all" (= "smallBodies" plus the "legacy" de421.bsp, which no other value
%   reaches); Span "short" takes de440s.bsp, "full" de440.bsp, "both" the two.
%   They are the same integration over two spans, so in the overlap they
%   agree. The columns therefore hold row labels, not option values: the
%   option Set "all" selects the rows labelled "smallBodies" and "legacy" as
%   well, Span "both" selects "short" and "full", and Span "any" marks a row
%   that every Span value keeps.
%
%   NO LEAPSECONDS KERNEL IS CATALOGUED AND NONE MAY BE (D89): leapSecondTable
%   is the one leap-second authority and SPICE does not see its overrides. A
%   test asserts that no .tls row exists.
%
%   THE NAIF MICE TOOLKIT IS SOFTWARE, NOT DATA, and is not catalogued: setup
%   reports whether it is on the path and where to get it.
%
% ACCURACY
%   Not applicable; the function returns a fixed table and computes nothing.
%   Bytes and Sha256 are exact for the kernels as published on the date in
%   METHOD; an EOP size is a planning figure that grows by about 1 kB a day.
%
% ERRORS
%   (none) The function takes no input and reads no file.
%
% REFERENCES
%   IERS EOP Product Centre, https://hpiers.obspm.fr/eoppc/eop/
%   IERS Rapid Service / Prediction Centre, https://maia.usno.navy.mil/
%   NAIF generic kernels, https://naif.jpl.nasa.gov/pub/naif/generic_kernels/
%   JPL SSD small-body ephemerides, https://ssd.jpl.nasa.gov/ftp/eph/
%   Park, R. S. et al., 2021, Astron. J. 161, 105 (DE440 and DE441).
%   docs/DATA_POOL.md section 6; decisions D89, D99, D114, D134, D135, D137.
%
% EXAMPLE
%   catalogue = referenceSystem.dataCatalogue();
%   catalogue(catalogue.Default, ["Product", "File", "Bytes"])
%   sum(catalogue.Bytes(catalogue.Default), "omitnan")/1e6   % MB of a full fetch
%
% KEYWORDS
%   catalogue, data pool, EOP, SPICE, kernel, NAIF, IERS, provenance, SHA-256
%
% See also DOWNLOADDATA, DATAFOLDER, SETUPREFERENCESYSTEM, READEOP, READEPHEMERIS.
%
% -------------------------------------------------------------------------
% referenceSystem v7.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-11-30 20:30 (CET, UTC+01:00)
% -------------------------------------------------------------------------

    iers = "https://hpiers.obspm.fr/iers/eop/";
    naif = "https://naif.jpl.nasa.gov/pub/naif/generic_kernels/";
    ssd = "https://ssd.jpl.nasa.gov/ftp/eph/";
    iersLicence = "IERS data product, its own terms";
    naifLicence = "NAIF/JPL generic kernel, its own terms; not redistributed";

    row = {
    % Product  Series                     File                          Url
    %   Set            Span     Default  Bytes      Sha256
    %   Licence  Purpose  Note
    "EOP", "EOP 20 C04", "eopc04.1962-now", iers + "eopc04/eopc04.1962-now", ...
        "", "any", true, 5186430, "", iersLicence, ...
        "The final smoothed IERS series of record, IAU 2006/2000A, from 1962.", ...
        "Stops some weeks short of today; finals2000A covers the gap."
    "EOP", "finals2000A", "finals2000A.all", ...
        "https://maia.usno.navy.mil/ser7/finals2000A.all", ...
        "", "any", true, 3780492, "", iersLicence, ...
        "IERS Rapid Service values and predictions up to a year ahead.", ...
        "The predicted part degrades with lead time; prefer C04 for reprocessing."
    "EOP", "EOP 14 C04", "eopc04_IAU2000.62-now", ...
        iers + "eopc04_14/eopc04_IAU2000.62-now", ...
        "", "any", false, NaN, "", iersLicence, ...
        "The superseded C04 series aligned to ITRF2014.", ...
        "Only on request (Series); size not measured."
    "EOP", "EOP 20 C04 dPsiDEpsilon", "eopc04_12h_dPsi_dEps.1984-now", ...
        iers + "eopc04/eopc04_12h_dPsi_dEps.1984-now", ...
        "", "any", false, NaN, "", iersLicence, ...
        "EOP 20 C04 at 12 h with the celestial pole offsets as dPsi, dEpsilon.", ...
        "Only on request (Series); size not measured."
    "SPICE", "", "de440s.bsp", naif + "spk/planets/de440s.bsp", ...
        "minimal", "short", true, 32726016, ...
        "c1c7feeab882263fc493a9d5a5b2ddd71b54826cdf65d8d17a76126b260a49f2", naifLicence, ...
        "Planetary and lunar ephemeris DE440, 1849-12-26 to 2150-01-22.", ...
        "The same integration as de440.bsp over a shorter span."
    "SPICE", "", "pck00011.tpc", naif + "pck/pck00011.tpc", ...
        "orientation", "any", true, 131226, ...
        "3dff7b1dbeceaa01f25467767d3fa25816051c85d162d1edf04acb310ee28bb1", naifLicence, ...
        "Generic text PCK: the machine-readable WGCCRE encoding (P23).", ...
        "Needs SPICE Toolkit N0067 or newer for the Mars system orientation."
    "SPICE", "", "pck00011_n0066.tpc", naif + "pck/pck00011_n0066.tpc", ...
        "orientation", "any", true, 132183, ...
        "943e91ca95385bf8c40fbfc3a3cba5ef7452b951ca1da56c2e6207f8af7c719e", naifLicence, ...
        "The same data for SPICE toolkits older than N0067.", ...
        "Identical to pck00011.tpc but for one Phobos phase angle."
    "SPICE", "", "moon_pa_de440_200625.bpc", naif + "pck/moon_pa_de440_200625.bpc", ...
        "orientation", "any", true, 12863488, ...
        "60cd55aa401ea2ea97360636f567554bfe4e37bb829f901b4460a455dfaf783f", naifLicence, ...
        "Binary lunar orientation, the DE440 libration (D14).", ...
        "Pairs with the lunar frame kernel moon_de440_250416.tf."
    "SPICE", "", "moon_de440_250416.tf", naif + "fk/satellites/moon_de440_250416.tf", ...
        "orientation", "any", true, 19478, ...
        "a47c71e9c9f33796bdafb2c9d69a7ee447b6016ecad80f71cd6f3e479f9cf768", naifLicence, ...
        "Frame kernel defining the lunar PA and ME frames (D14).", ...
        "Supersedes moon_de440_220930.tf; pairs with moon_pa_de440_200625.bpc."
    "SPICE", "", "sb441-n16.bsp", ssd + "small_bodies/asteroids_de441/sb441-n16.bsp", ...
        "smallBodies", "any", true, 645727232, ...
        "919d612ce3c72a78fc7158f9120156542d0f21e6b8b052e4c1339c759747fd90", ...
        "JPL SSD small-body ephemeris, its own terms; not redistributed", ...
        "The sixteen perturbing asteroids DE440/441 was integrated with.", ...
        "JPL SSD, not a NAIF generic kernel. Never substitute the DE405-era " + ...
        "codes_300ast_20100725.bsp (the D15 generation error)."
    "SPICE", "", "de440.bsp", naif + "spk/planets/de440.bsp", ...
        "minimal", "full", true, 119799808, ...
        "a4ce9bf9b3282becc9f4b2ac3cebe03a2ae7599981aabd7265fd8482fff7c4b5", naifLicence, ...
        "Full DE440, 1550 to 2650. Only for epochs outside the short file.", ...
        "The same integration as de440s.bsp; take either, or both (D114)."
    "SPICE", "", "gm_de440.tpc", naif + "pck/gm_de440.tpc", ...
        "minimal", "any", true, 12406, ...
        "924ddf4fb9ead9fe8a1aa55780bcabde40b09d00065d58226e24b68d8092f140", naifLicence, ...
        "GM of the Sun, planets and DE440's asteroids, consistent with DE440.", ...
        "orbitintegration's need. Pairs with de440s.bsp or de440.bsp (D15)."
    "SPICE", "", "de421.bsp", naif + "spk/planets/a_old_versions/de421.bsp", ...
        "legacy", "any", true, 16790528, ...
        "08b20db2ae22488650641c5a9033e5bfda4b1c4b440cfeaf20f621cfa18ecdb3", naifLicence, ...
        "DE421, the older planetary ephemeris some reference results use.", ...
        "orbitintegration's need, Set ""all"" only. A different generation: " + ...
        "never furnish it beside DE440 (D15, D110)."
    };

    column = @(k) [row{:, k}].';
    catalogue = table(column(1), column(2), column(3), column(4), column(5), ...
        column(6), column(7), column(8), column(9), column(10), column(11), ...
        column(12), 'VariableNames', ["Product", "Series", "File", "Url", "Set", ...
        "Span", "Default", "Bytes", "Sha256", "Licence", "Purpose", "Note"]);
end
