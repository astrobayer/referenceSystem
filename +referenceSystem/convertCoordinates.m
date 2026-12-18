function [y, info] = convertCoordinates(x, varargin)
%CONVERTCOORDINATES Convert coordinates between frames and representations by routing.
%
%   y = convertCoordinates(x, fromFrame, toFrame) routes the Nx3 coordinates
%   through the shortest chain of the toolbox's coordinate and realization
%   functions (geodeticToCartesian, cartesianToEnu, convertItrf and the rest)
%   that carries them from one frame or representation to the other.
%
%   y = convertCoordinates(x, "ITRF2014", "ITRF2020", 'DecimalYear', 2020.0)
%   changes the terrestrial realization; a decimal year is REQUIRED for such a
%   path and REFUSED for one that has no notion of time.
%
%   adjacency = convertCoordinates('graph') returns the whole graph, each edge
%   carrying the time semantics it declares, for documentation and for testing.
%
%   [y, info] = convertCoordinates(...) also returns the path that was chosen,
%   never printing it: library code does not print.
%
%   FRAMES AND REPRESENTATIONS (upper-cased before matching):
%     Geometry   ITRS (earth-fixed Cartesian, m), GEODETIC [lat lon h],
%                SPHERICAL, ENU, NED, AZIMUTHELEVATION, UTM [easting northing]
%     Realizations  ITRF2020, ITRF2014, ITRF2008, ITRF2005, ITRF2000, ITRF97,
%                ITRF96, ITRF94, ITRF93, ITRF92, ITRF91, ITRF90, ITRF89, ITRF88
%     Aliases    ECEF and CARTESIAN for ITRS; IGS20, IGS14, IGB14, IGS08,
%                IGB08, IGS05, IGS00 and IGB00 for their ITRF realization
%   The two groups are not connected (see METHOD). GCRS, ECI, CIRS, TIRS,
%   ICRS, BCRS and the orbit frames RSW, RTN, LVLH and NTW are refused with
%   the function to use instead.
%
% INPUT ARGUMENTS
%   Name        Size   Type     Units      Description
%   ----        ----   ----     -----      -----------
%   x           Nx3    double   see below  Coordinates, one point per ROW, in
%                                          whatever fromFrame means; Nx2 for
%                                          UTM. Or the literal "graph" as the
%                                          only argument, for the graph form.
%   fromFrame   1x1    string   -          Source frame or representation
%                                          (see FRAMES above).
%   toFrame     1x1    string   -          Target frame or representation.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name                 Size          Type            Default      Description
%   ----                 ----          ----            -------      -----------
%   DecimalYear          1x1 or Nx1    double          []           Decimal
%                                                                   year, NOT an
%                                                                   epoch struct
%                                                                   (see METHOD).
%                                                                   Required by,
%                                                                   and only by,
%                                                                   a path with a
%                                                                   realization
%                                                                   edge.
%   Origin               1x3 or Nx3    double          []           Local frame
%                                                                   origin
%                                                                   [lat lon h]
%                                                                   on Ellipsoid,
%                                                                   lat and lon
%                                                                   in AngleUnit,
%                                                                   h in m;
%                                                                   required by a
%                                                                   path through
%                                                                   ENU, NED or
%                                                                   AZIMUTHELEVATION.
%   Zone                 1x1 or Nx1    double          []           UTM zone,
%                                                                   required
%                                                                   leaving UTM.
%                                                                   Refused on a
%                                                                   path INTO
%                                                                   UTM: call
%                                                                   geodeticToUtm
%                                                                   to force one.
%   Hemisphere           1x1 or Nx1    double          []           +1 or -1,
%                                                                   required
%                                                                   leaving UTM.
%   Ellipsoid            1x1           string|struct   "GRS80"      Name or
%                                                                   struct. Used
%                                                                   by GEODETIC,
%                                                                   ENU and UTM
%                                                                   legs.
%   AngleUnit            1x1           string          "rad"        Unit of every
%                                                                   angular
%                                                                   quantity in
%                                                                   and out.
%   Velocity             Nx3           double          zeros(0,3)   m/year,
%                                                                   earth-fixed:
%                                                                   station
%                                                                   velocities,
%                                                                   carried
%                                                                   through a
%                                                                   realization
%                                                                   edge. Refused
%                                                                   on a path
%                                                                   without one
%                                                                   (velocityNotCarried).
%   IncludeEdgeRecords   1x1           logical         false        Add the
%                                                                   per-edge
%                                                                   record to
%                                                                   info.edge.
%   DecimalYear, Origin, Zone, Hemisphere and Ellipsoid are REFUSED
%   (unusedOption) on a path none of whose legs reads them: accepting and
%   ignoring a supplied option would hide a wrong request.
%
% OUTPUT ARGUMENTS
%   Name             Size   Type     Units      Description
%   ----             ----   ----     -----      -----------
%   y                Nx3    double   see below  Coordinates in toFrame; Nx2 for
%                                               a UTM target.
%   y (graph form)   1x1    struct   -          The graph, for documentation
%                                               and testing:
%   .node            1xK    string   -          Canonical node names.
%   .edge            1xE    struct   -          One record per directed edge:
%                                               .from, .to (node names),
%                                               .functionName (the function
%                                               the leg calls), .timeKind,
%                                               .requires (options the leg
%                                               cannot run without) and .uses
%                                               (every option it reads).
%   .aliasName       1xA    string   -          Accepted aliases, e.g. "ECEF".
%   .aliasTarget     1xA    string   -          Node each alias resolves to.
%   .realization     1x14   string   -          The ITRF realization nodes.
%   info             1x1    struct   -          What the router did. The
%                                               'graph' form returns .path
%                                               ("graph"), .timeKind and
%                                               .edgeFunction (both empty)
%                                               only; every other call returns
%                                               the seven fields below up to
%                                               .velocity, and .edge only with
%                                               'IncludeEdgeRecords'.
%   .path            1xM    string   -          Canonical node names traversed.
%   .timeKind        1xM-1  string   -          Per-edge time semantics: "none"
%                                               for a geometry edge,
%                                               "decimalYear" for a
%                                               realization edge.
%   .edgeFunction    1xM-1  string   -          The function each leg called.
%   .zone            Nx1    double   -          UTM zone, when the target is UTM.
%   .hemisphere      Nx1    double   -          +1 north, -1 south, likewise.
%   .latitudeBand    Nx1    string   -          MGRS band, likewise.
%   .velocity        Nx3    double   m/year     Velocity, when one was carried.
%   .edge            1xM-1  struct   -          Full edge records, with
%                                               'IncludeEdgeRecords' only.
%
% METHOD
%   ITRS IS THE EARTH-FIXED FRAME USUALLY CALLED ECEF, AND GCRS THE INERTIAL
%   FRAME USUALLY CALLED ECI. Only the earth-fixed side is routed here; the
%   ITRS <-> GCRS rotation is refused below.
%
%   THIS FUNCTION CONTAINS NO TRANSFORMATION MATHEMATICS. It holds an adjacency,
%   finds a shortest path by breadth-first search, checks that the supplied
%   arguments match what the WHOLE path needs, and only then calls the
%   coordinate and realization functions in turn. A layering test checks the
%   claim mechanically rather than by review, and the edge functions are called
%   by explicit qualified name rather than through str2func precisely so that
%   the layering scan can see the dependencies: both source scanners blank
%   string literals, so a dynamically dispatched toolbox would look
%   dependency-free to the one test that guards this rule.
%
%   EVERY EDGE DECLARES ITS TIME SEMANTICS. The graph mixes two kinds of edge:
%   pure geometry, which has no notion of time at all, and the similarity
%   transforms between terrestrial realizations, which are parameterised by a
%   decimal year. A router that walked both without distinguishing them would
%   eventually apply an epoch to a leg that has none, or omit it from a leg that
%   needs one, and both legs would "succeed". The timeKind of every edge on the
%   chosen path is therefore collected BEFORE any of them executes, and a
%   mismatch is an error. Nothing is coerced, no missing epoch is defaulted, no
%   supplied one is ignored.
%
%   THE EPOCH OF A REALIZATION EDGE IS A DECIMAL YEAR, NOT AN EPOCH STRUCT,
%   because the ITRF parameters are published per decimal year and are linear
%   in it; the time scale does not matter at this level (see convertItrf and
%   itrfParameters).
%
%   EVERY EDGE ALSO DECLARES THE OPTIONS IT READS (.uses), and the same rule
%   extends to them: an Origin, Zone, Hemisphere, DecimalYear or Ellipsoid
%   that no leg on the path reads is refused with :unusedOption before any leg
%   runs. The ellipsoid is resolved once, here, under this function's name,
%   and the resolved struct is what every leg receives.
%
%   THE GRAPH IS TWO DELIBERATELY DISCONNECTED COMPONENTS, and this is the least
%   obvious decision in the file. The geometry nodes hang off the generic
%   earth-fixed Cartesian node ITRS; the realization nodes connect only to each
%   other. They are not joined, because joining them creates the path ITRF2014
%   -> GEODETIC -> ITRF2020, which costs no epoch, raises no error and silently
%   reinterprets a coordinate as belonging to a realization it does not - the
%   failure mode of the time check above, arriving through the back door, past
%   the very check written to stop it. Shortest-path search would usually prefer
%   the direct realization edge, but "usually" is not a guarantee, and a
%   guarantee is available for free by not building the bridge. Requesting a
%   path across the two therefore raises :noPath, and the message names the
%   two-call recipe, which is what the user wanted anyway:
%
%       x2 = convertCoordinates(x1, "ITRF2014", "ITRF2020", ...
%           'DecimalYear', 2020.0);
%       g  = convertCoordinates(x2, "ITRS", "GEODETIC");
%
%   ITRS <-> GCRS IS NOT AN EDGE. It is the one transformation needing an
%   epoch struct rather than a decimal year and an EOP table read from disk -
%   a file dependency inside a pure dispatcher, which would break the rule
%   that this function only calls functions below it - and it produces a rate
%   the caller almost always needs and this interface cannot return. Asking
%   for GCRS or ECI raises :useRotationFunction naming rotationItrsToGcrs and
%   applyRotation.
%
%   RSW IS NOT AN EDGE EITHER. An orbit frame is defined by a satellite STATE
%   rather than by a frame parameter, and its only edge would run from GCRS,
%   which is excluded above - so as a node it would be permanently unreachable
%   and every request for it would return :noPath, which says nothing useful. It
%   raises :useRotationFunction naming rotationGcrsToOrbitFrame instead. A good
%   error beats a dead node.
%
%   UTM IS LOSSY AND SAYS SO. The projection carries no height, so
%   utmToGeodetic returns two columns and a path leaving UTM cannot continue to
%   a three-column representation; the leg function raises its own
%   wrongPointSize, which names itself and is clearer than anything this
%   function could add. Leaving UTM also needs the zone and the hemisphere,
%   which cannot be recovered from a northing because the false northing makes
%   the hemispheres overlap.
%
% ACCURACY
%   The router introduces no error of its own: it neither computes nor rounds
%   anything, and each leg is executed exactly once with the caller's data. The
%   accuracy of a result is the composition of the ACCURACY blocks of the
%   functions named in info.edgeFunction, and a path of M legs accumulates M of
%   them.
%
%   The one thing worth stating quantitatively is that a chain is not free: the
%   round trip ITRS -> GEODETIC -> ITRS closes to 1.4e-09 m, which is
%   cartesianToGeodetic's own closure and not an addition by this function, and
%   a path through UTM closes only to the 7.4e-04 m of the Krueger series.
%   Shortest-path routing therefore also minimises accumulated error, which is
%   a consequence of the unweighted search rather than a design goal, and would
%   stop being true if any edge were ever weighted by anything but hop count.
%
% ERRORS
%   referenceSystem:convertCoordinates:unknownFrame
%   referenceSystem:convertCoordinates:noPath
%   referenceSystem:convertCoordinates:missingOption
%   referenceSystem:convertCoordinates:unusedOption
%       DecimalYear, Origin, Zone, Hemisphere or Ellipsoid was supplied on a
%       path none of whose legs reads it.
%   referenceSystem:convertCoordinates:invalidEllipsoid
%       Raised by the shared ellipsoid check: the Ellipsoid struct lacks a
%       field this function reads (a, e2, n), a shape field is not a finite
%       real scalar in range (a, b > 0; f, e2, n in [0, 1); ep2 >= 0), or
%       the value is neither a name nor a struct.
%   MATLAB:validators:mustBeMember
%       Raised on this function's behalf by ellipsoidParameters for an
%       ellipsoid name it does not support.
%   referenceSystem:convertCoordinates:timeKindMismatch
%   referenceSystem:convertCoordinates:useRotationFunction
%   referenceSystem:convertCoordinates:unroutableEdge
%   referenceSystem:convertCoordinates:velocityNotCarried
%       Velocity was supplied on a path with no realization edge. Only
%       convertItrf carries a velocity; a geometry leg would hand it back
%       untransformed in info.velocity, as if it had been converted.
%   Any error of a leg function named in info.edgeFunction, under that
%   function's own identifier (for example
%   referenceSystem:utmToGeodetic:wrongPointSize), raised on this function's
%   behalf; see the ERRORS block of that function.
%
% REFERENCES
%   IERS Conventions (2010), IERS Technical Note 36, Ch. 4 for the terrestrial
%   frames and Ch. 5 for the transformation excluded here.
%   Z. Altamimi et al. (2023), ITRF2020, Journal of Geodesy 97(47).
%
% EXAMPLE
%   x  = [4027894.006 307045.600 4919474.910];        % ITRS, m, one row
%   g  = referenceSystem.convertCoordinates(x, "ITRS", "GEODETIC");
%   x2 = referenceSystem.convertCoordinates(x, "ITRF2014", "ITRF2020", ...
%       'DecimalYear', 2020.0);
%   adjacency = referenceSystem.convertCoordinates('graph');
%
% KEYWORDS
%   dispatch, frame, ECEF, ITRS, ECI, GCRS, geodetic, ENU, NED, UTM, spherical,
%   ITRF, realization, conversion, graph
%
% See also CARTESIANTOGEODETIC, CONVERTITRF, ROTATIONITRSTOGCRS, APPLYROTATION.
%
% -------------------------------------------------------------------------
% referenceSystem v10.0
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 22:55 (CEST, UTC+02:00)
% -------------------------------------------------------------------------

    arguments
        x
        % "" stands for "not supplied", so that a supplied ellipsoid can be
        % told apart and refused on a path that reads none; it means GRS80.
    end
    arguments (Repeating)
        varargin
    end
    [options, dataPairs, leading] = referenceSystem.internal.optionsEntry( ...
        "convertCoordinates", ["Ellipsoid"], varargin, 2);
    [fromFrame, toFrame] = leadingArguments(leading{:});
    data = dataArguments(dataPairs{:});
    for name = string(fieldnames(data))'
        options.(name) = data.(name);
    end
    adjacency = buildGraph();

    if (isstring(x) || ischar(x)) && strcmp(string(x), "graph")
        y = adjacency;
        info = struct('path', "graph", 'timeKind', string.empty(1, 0), ...
            'edgeFunction', string.empty(1, 0));
        return
    end

    % RESOLVED ONCE, under this function's name, for every field any leg
    % reads; the legs receive the struct and resolve nothing further.
    ellipsoidSupplied = ~(isstring(options.Ellipsoid) && ...
        isscalar(options.Ellipsoid) && strcmp(options.Ellipsoid, ""));
    if ellipsoidSupplied
        options.Ellipsoid = resolveEllipsoid(options.Ellipsoid, ...
            {'a', 'e2', 'n'}, "convertCoordinates");
    else
        options.Ellipsoid = resolveEllipsoid("GRS80", {'a', 'e2', 'n'}, ...
            "convertCoordinates");
    end

    source = canonicalNode(fromFrame, adjacency);
    target = canonicalNode(toFrame, adjacency);

    [nodePath, edgeIndex] = shortestPath(adjacency, source, target);
    % Written as a loop rather than arrayfun: a uniform-output arrayfun over a
    % string-valued function is a MATLAB semantic this file would be asserting
    % rather than measuring, and the loop is shorter than the check would be.
    timeKind = strings(1, numel(edgeIndex));
    edgeFunction = strings(1, numel(edgeIndex));
    for k = 1:numel(edgeIndex)
        timeKind(k) = adjacency.edge(edgeIndex(k)).timeKind;
        edgeFunction(k) = adjacency.edge(edgeIndex(k)).functionName;
    end

    % THE WHOLE PATH IS VALIDATED BEFORE ANY LEG RUNS. Checking
    % leg by leg as it executes would leave the caller with a partially
    % transformed array and an error naming a function they never called.
    requiresEpoch = any(strcmp(timeKind, "decimalYear"));
    if requiresEpoch && isempty(options.DecimalYear)
        error('referenceSystem:convertCoordinates:timeKindMismatch', ...
            ['The path %s crosses %d realization edge(s), each of which is a ', ...
            'similarity transformation parameterised by a decimal year, and ', ...
            'no DecimalYear was supplied. There is no default: the ', ...
            'parameters are linear in time and an assumed epoch is a silent ', ...
            'metre.'], ...
            strjoin(nodePath, " -> "), sum(strcmp(timeKind, "decimalYear")));
    end
    refuseUnusedOptions(adjacency, edgeIndex, options, ellipsoidSupplied, ...
        nodePath);
    if ~requiresEpoch && ~isempty(options.Velocity)
        error('referenceSystem:convertCoordinates:velocityNotCarried', ...
            ['A Velocity was supplied but the path %s has no realization ', ...
            'edge, and only convertItrf carries a velocity. It would come ', ...
            'back untransformed in info.velocity. Leave Velocity out, or ', ...
            'convert the velocity with the leg functions themselves.'], ...
            strjoin(nodePath, " -> "));
    end
    requireOptions(adjacency, edgeIndex, options, nodePath);

    y = x;
    carriedVelocity = options.Velocity;
    zone = zeros(0, 1);
    hemisphere = zeros(0, 1);
    latitudeBand = string.empty(0, 1);

    for k = 1:numel(edgeIndex)
        edge = adjacency.edge(edgeIndex(k));
        [y, carriedVelocity, zone, hemisphere, latitudeBand] = applyEdge( ...
            edge, y, carriedVelocity, options, zone, hemisphere, latitudeBand);
    end

    if nargout < 2
        return
    end
    info = struct( ...
        'path', nodePath, ...
        'timeKind', timeKind, ...
        'edgeFunction', edgeFunction, ...
        'zone', zone, ...
        'hemisphere', hemisphere, ...
        'latitudeBand', latitudeBand, ...
        'velocity', carriedVelocity);
    if options.IncludeEdgeRecords
        info.edge = adjacency.edge(edgeIndex);
    end
end

% -------------------------------------------------------------------------

function adjacency = buildGraph()
%BUILDGRAPH The whole graph, in one place, as data.
%   Edges are DATA and applyEdge is the only code that knows how to call them,
%   so the set of edges has exactly one authority. A contract test executes
%   every edge published here, which is what keeps the two in step.
%
%   BUILT ONCE PER SESSION AND CACHED. The graph is a pure function of this
%   file - fourteen realizations, twelve geometry edges, no input - so there
%   is nothing for a cache to go stale against, and MATLAB clears a persistent
%   when its own file is edited, which is the only way the answer could change.
%
%   WHY CACHED: building costs a FIXED 2 to 39 ms per call, independent of N
%   (194 struct constructions with string fields and a unique() over 388
%   strings), which is the whole cost of a single-point conversion. The
%   measurement is recorded in the handover revision log.

    persistent cached
    if ~isempty(cached)
        adjacency = cached;
        return
    end

    realization = ["ITRF2020", "ITRF2014", "ITRF2008", "ITRF2005", ...
        "ITRF2000", "ITRF97", "ITRF96", "ITRF94", "ITRF93", "ITRF92", ...
        "ITRF91", "ITRF90", "ITRF89", "ITRF88"];

    % .requires lists the options a leg cannot run without; .uses lists every
    % option applyEdge forwards to it (AngleUnit and Velocity aside, which
    % have their own rules), so an option no leg uses can be refused.
    noOption = string.empty(1, 0);
    edge = geometryEdge("ITRS", "GEODETIC", "cartesianToGeodetic", noOption, ...
        "Ellipsoid");
    edge(end+1) = geometryEdge("GEODETIC", "ITRS", "geodeticToCartesian", ...
        noOption, "Ellipsoid");
    edge(end+1) = geometryEdge("ITRS", "SPHERICAL", "cartesianToSpherical", ...
        noOption, noOption);
    edge(end+1) = geometryEdge("SPHERICAL", "ITRS", "sphericalToCartesian", ...
        noOption, noOption);
    edge(end+1) = geometryEdge("ITRS", "ENU", "cartesianToEnu", "Origin", ...
        ["Origin", "Ellipsoid"]);
    edge(end+1) = geometryEdge("ENU", "ITRS", "enuToCartesian", "Origin", ...
        ["Origin", "Ellipsoid"]);
    edge(end+1) = geometryEdge("ENU", "NED", "enuToNed", noOption, noOption);
    edge(end+1) = geometryEdge("NED", "ENU", "nedToEnu", noOption, noOption);
    edge(end+1) = geometryEdge("ENU", "AZIMUTHELEVATION", ...
        "enuToAzimuthElevation", noOption, noOption);
    edge(end+1) = geometryEdge("AZIMUTHELEVATION", "ENU", ...
        "azimuthElevationToEnu", noOption, noOption);
    edge(end+1) = geometryEdge("GEODETIC", "UTM", "geodeticToUtm", noOption, ...
        "Ellipsoid");
    edge(end+1) = geometryEdge("UTM", "GEODETIC", "utmToGeodetic", ...
        ["Zone", "Hemisphere"], ["Zone", "Hemisphere", "Ellipsoid"]);

    % Every realization connects directly to every other, because convertItrf
    % already routes through ITRF2020 internally: a chain of realization hops
    % would apply its rounding twice. Preallocated rather than grown, since
    % fourteen realizations make 182 edges (arrays are preallocated, never
    % grown in a loop).
    geometryCount = numel(edge);
    edge = [edge, repmat(edge(1), 1, numel(realization)*(numel(realization)-1))];
    written = geometryCount;
    for source = realization
        for target = realization
            if strcmp(source, target)
                continue
            end
            written = written + 1;
            edge(written) = struct('from', source, 'to', target, ...
                'functionName', "convertItrf", 'timeKind', "decimalYear", ...
                'requires', string.empty(1, 0), 'uses', "DecimalYear");
        end
    end

    node = unique([string({edge.from}), string({edge.to})], 'stable');

    % RSW, RTN, GCRS and the rest are NOT aliases here: canonicalNode refuses
    % them by name before it reads this table, so listing them would be a dead
    % entry that a later reader would take for a supported route.
    aliasName = ["ECEF", "CARTESIAN", "IGS20", "IGS14", "IGB14", "IGS08", ...
        "IGB08", "IGS05", "IGS00", "IGB00"];
    aliasTarget = ["ITRS", "ITRS", "ITRF2020", "ITRF2014", "ITRF2014", ...
        "ITRF2008", "ITRF2008", "ITRF2005", "ITRF2000", "ITRF2000"];

    % Assigned field by field rather than through struct(): a struct ARRAY
    % passed as a value to struct() is a construction rule this file would be
    % assuming, and the assignment form has no such question.
    adjacency.node = node;
    adjacency.edge = edge;
    adjacency.aliasName = aliasName;
    adjacency.aliasTarget = aliasTarget;
    adjacency.realization = realization;

    % Stored last, so a failure part way through leaves nothing cached and the
    % next call rebuilds rather than serving a half-built graph.
    cached = adjacency;
end

function record = geometryEdge(from, to, functionName, requires, uses)
%GEOMETRYEDGE One pure-geometry edge: no notion of time anywhere on it.

    record = struct('from', from, 'to', to, 'functionName', functionName, ...
        'timeKind', "none", 'requires', requires, 'uses', uses);
end

function canonical = canonicalNode(name, adjacency)
%CANONICALNODE Resolve an alias, refuse the excluded frames by name.

    requested = upper(strtrim(name));
    if strcmp(requested, "")
        error('referenceSystem:convertCoordinates:unknownFrame', ...
            ['No frame was named. Call convertCoordinates(x, from, to) or ', ...
            'convertCoordinates(''graph'') to see the frames.']);
    end

    celestial = ["GCRS", "ECI", "CIRS", "TIRS", "ICRS", "BCRS"];
    if any(strcmp(requested, celestial))
        error('referenceSystem:convertCoordinates:useRotationFunction', ...
            ['"%s" is a celestial frame and is deliberately not in this ', ...
            'graph. The terrestrial-to-celestial transformation is not ', ...
            'geometry: it needs an epoch struct rather than a decimal year, ', ...
            'it needs an Earth orientation table read from disk, and it ', ...
            'produces a rate that you will need and that this interface has ', ...
            'no way to return. Routing it here would silently discard Rdot ', ...
            'to save one line. Use:\n', ...
            '    [R, Rdot] = referenceSystem.rotationItrsToGcrs(t, ''Eop'', eop);\n', ...
            '    [rGcrs, vGcrs] = referenceSystem.applyRotation(R, Rdot, r, v);\n', ...
            'with r and v as 3xN, one point per COLUMN (x.'' for this ', ...
            'function''s rows), and referenceSystem.invertRotation or the ', ...
            '''Inverse'' option of applyRotation for the other direction.'], name);
    end

    orbit = ["RSW", "RTN", "LVLH", "NTW"];
    if any(strcmp(requested, orbit))
        error('referenceSystem:convertCoordinates:useRotationFunction', ...
            ['"%s" is an orbit frame defined by a satellite STATE, not by a ', ...
            'frame parameter, so it cannot be an endpoint of a coordinate ', ...
            'graph: the same point has a different orbit frame for every ', ...
            'satellite that sees it. Its one edge would run from the GCRS, ', ...
            'which is excluded above. Use:\n', ...
            '    R = referenceSystem.rotationGcrsToOrbitFrame(r, v, ''Frame'', "%s");\n', ...
            '    y = referenceSystem.applyRotation(R, x.'').'';\n', ...
            'applyRotation takes one point per COLUMN; this function takes ', ...
            'one per row.'], name, rswFrameName(requested));
    end

    isAlias = strcmp(requested, adjacency.aliasName);
    if any(isAlias)
        requested = adjacency.aliasTarget(isAlias);
    end
    % Both sides upper-cased: frame names match ignoring case (see FRAMES in
    % the help).
    isNode = strcmp(requested, upper(adjacency.node)); %#ok<STCI>
    if ~any(isNode)
        error('referenceSystem:convertCoordinates:unknownFrame', ...
            ['"%s" is not a frame or representation in this graph. ', ...
            'Representations: %s. Realizations: %s. Aliases: %s.'], name, ...
            strjoin(adjacency.node(~startsWith(adjacency.node, "ITRF")), ", "), ...
            strjoin(adjacency.realization, ", "), ...
            strjoin(adjacency.aliasName, ", "));
    end
    canonical = adjacency.node(isNode);
    canonical = canonical(1);
end

function [nodePath, edgeIndex] = shortestPath(adjacency, source, target)
%SHORTESTPATH Breadth-first search over an unweighted graph.
%   Unweighted because every edge is one function call and there is no
%   meaningful cost to prefer between them. Breadth-first therefore returns a
%   path of the fewest legs, which is also the fewest accumulated ACCURACY
%   blocks - a consequence, not a design goal.

    if strcmp(source, target)
        nodePath = source;
        edgeIndex = zeros(1, 0);
        return
    end

    node = adjacency.node;
    fromNode = string({adjacency.edge.from});
    toNode = string({adjacency.edge.to});

    predecessorNode = zeros(1, numel(node));
    predecessorEdge = zeros(1, numel(node));
    visited = false(1, numel(node));
    sourceIndex = find(strcmp(node, source), 1);
    targetIndex = find(strcmp(node, target), 1);
    visited(sourceIndex) = true;
    % A breadth-first queue visits each node at most once, so numel(node) is
    % an exact bound and the queue never grows.
    queue = zeros(1, numel(node));
    queue(1) = sourceIndex;
    head = 1;
    tail = 1;

    while head <= tail
        current = queue(head);
        head = head + 1;
        if current == targetIndex
            break
        end
        outgoing = find(strcmp(fromNode, node(current)));
        for k = outgoing
            next = find(strcmp(node, toNode(k)), 1);
            if visited(next)
                continue
            end
            visited(next) = true;
            predecessorNode(next) = current;
            predecessorEdge(next) = k;
            tail = tail + 1;
            queue(tail) = next;
        end
    end

    if ~visited(targetIndex)
        error('referenceSystem:convertCoordinates:noPath', ...
            ['No path from "%s" to "%s". The graph is two deliberately ', ...
            'disconnected components: the geometric representations hang ', ...
            'off the generic earth-fixed node ITRS, and the terrestrial ', ...
            'realizations connect only to each other. They are NOT joined, ', ...
            'because a join would create paths such as ', ...
            'ITRF2014 -> GEODETIC -> ITRF2020 that need no epoch, raise no ', ...
            'error and silently reinterpret the realization. Do it in two ', ...
            'calls instead, which is explicit about which step needs the ', ...
            'epoch:\n', ...
            '    x2 = convertCoordinates(x1, "ITRF2014", "ITRF2020", ', ...
            '''DecimalYear'', 2020.0);\n', ...
            '    g  = convertCoordinates(x2, "ITRS", "GEODETIC");'], ...
            source, target);
    end

    % A simple path visits at most every node once, so the walk back is
    % preallocated to that bound and trimmed.
    edgeBuffer = zeros(1, numel(node));
    nodeBuffer = strings(1, numel(node)+1);
    nodeBuffer(end) = target;
    walker = targetIndex;
    legCount = 0;
    while walker ~= sourceIndex
        legCount = legCount + 1;
        edgeBuffer(end-legCount+1) = predecessorEdge(walker);
        walker = predecessorNode(walker);
        nodeBuffer(end-legCount) = node(walker);
    end
    edgeIndex = edgeBuffer(end-legCount+1:end);
    nodePath = nodeBuffer(end-legCount:end);
end

function requireOptions(adjacency, edgeIndex, options, nodePath)
%REQUIREOPTIONS Refuse a path whose legs need an option that was not supplied.
%   Collected over the WHOLE path before anything executes, for the same
%   reason as the timeKind check: a half-transformed array is worse than a
%   refusal.

    needed = string.empty(1, 0);
    for k = edgeIndex
        needed = [needed, adjacency.edge(k).requires];  %#ok<AGROW>
    end
    needed = unique(needed, 'stable');

    explanation = struct( ...
        'Origin', ['a local level frame is defined by its origin, and there ' ...
        'is no sensible default for one'], ...
        'Zone', ['a UTM easting and northing mean nothing without the zone ' ...
        'they were computed in'], ...
        'Hemisphere', ['the false northing makes the two hemispheres ' ...
        'overlap, so it cannot be recovered from the northing']);

    for k = 1:numel(needed)
        name = needed(k);
        if ~isempty(options.(name))
            continue
        end
        error('referenceSystem:convertCoordinates:missingOption', ...
            'The path %s needs the ''%s'' option: %s.', ...
            strjoin(nodePath, " -> "), name, explanation.(name));
    end
end

function refuseUnusedOptions(adjacency, edgeIndex, options, ellipsoidSupplied, ...
        nodePath)
%REFUSEUNUSEDOPTIONS Refuse a supplied option that no leg on the path reads.
%   The counterpart of requireOptions, collected over the whole path before
%   anything executes. AngleUnit is not checked: its default cannot be told
%   apart from a supplied "rad". Velocity has its own :velocityNotCarried.

    used = string.empty(1, 0);
    for k = edgeIndex
        used = [used, adjacency.edge(k).uses];  %#ok<AGROW>
    end

    candidate = ["DecimalYear", "Origin", "Zone", "Hemisphere"];
    supplied = false(1, numel(candidate) + 1);
    for k = 1:numel(candidate)
        supplied(k) = ~isempty(options.(candidate(k)));
    end
    candidate = [candidate, "Ellipsoid"];
    supplied(end) = ellipsoidSupplied;

    hint = struct( ...
        'DecimalYear', ['only a realization edge reads a decimal year, and ', ...
        'every edge on this path is pure geometry'], ...
        'Origin', 'only the legs into and out of ENU read a local origin', ...
        'Zone', ['only the leg out of UTM reads a zone; to force the zone ', ...
        'of a projection INTO UTM, call geodeticToUtm with ''Zone'''], ...
        'Hemisphere', 'only the leg out of UTM reads a hemisphere', ...
        'Ellipsoid', ['only the GEODETIC, ENU and UTM legs read an ', ...
        'ellipsoid']);

    for k = 1:numel(candidate)
        name = candidate(k);
        if ~supplied(k) || any(strcmp(used, name))
            continue
        end
        error('referenceSystem:convertCoordinates:unusedOption', ...
            ['The ''%s'' option was supplied but the path %s does not use ', ...
            'it: %s. Accepting and ignoring it would hide a wrong request.'], ...
            name, strjoin(nodePath, " -> "), hint.(name));
    end
end

function [y, velocity, zone, hemisphere, latitudeBand] = applyEdge(edge, x, ...
        velocity, options, zone, hemisphere, latitudeBand)
%APPLYEDGE Call the one coordinate or realization function this edge names.
%   Explicit qualified calls, not str2func: both source scanners blank string
%   literals, so dynamic dispatch would make this file look dependency-free to
%   the layering test that is the whole point of the layering rule.
%   The toolbox rules permit str2func with a qualified name; it is declined
%   here for the stronger property.

    switch edge.functionName
        case "cartesianToGeodetic"
            y = referenceSystem.cartesianToGeodetic(x, ...
                'Ellipsoid', options.Ellipsoid, 'AngleUnit', options.AngleUnit);
        case "geodeticToCartesian"
            y = referenceSystem.geodeticToCartesian(x, ...
                'Ellipsoid', options.Ellipsoid, 'AngleUnit', options.AngleUnit);
        case "cartesianToSpherical"
            y = referenceSystem.cartesianToSpherical(x, ...
                'AngleUnit', options.AngleUnit);
        case "sphericalToCartesian"
            y = referenceSystem.sphericalToCartesian(x, ...
                'AngleUnit', options.AngleUnit);
        case "cartesianToEnu"
            y = referenceSystem.cartesianToEnu(x, options.Origin, ...
                'Ellipsoid', options.Ellipsoid, 'AngleUnit', options.AngleUnit);
        case "enuToCartesian"
            y = referenceSystem.enuToCartesian(x, options.Origin, ...
                'Ellipsoid', options.Ellipsoid, 'AngleUnit', options.AngleUnit);
        case "enuToNed"
            y = referenceSystem.enuToNed(x);
        case "nedToEnu"
            y = referenceSystem.nedToEnu(x);
        case "enuToAzimuthElevation"
            y = referenceSystem.enuToAzimuthElevation(x, ...
                'AngleUnit', options.AngleUnit);
        case "azimuthElevationToEnu"
            y = referenceSystem.azimuthElevationToEnu(x, ...
                'AngleUnit', options.AngleUnit);
        case "geodeticToUtm"
            [y, zone, hemisphere, latitudeBand] = ...
                referenceSystem.geodeticToUtm(x, 'Ellipsoid', ...
                options.Ellipsoid, 'AngleUnit', options.AngleUnit);
        case "utmToGeodetic"
            y = referenceSystem.utmToGeodetic(x, options.Zone, ...
                options.Hemisphere, 'Ellipsoid', options.Ellipsoid, ...
                'AngleUnit', options.AngleUnit);
        case "convertItrf"
            [y, velocity] = referenceSystem.convertItrf(x, edge.from, ...
                edge.to, options.DecimalYear, 'Velocity', velocity);
        otherwise
            error('referenceSystem:convertCoordinates:unroutableEdge', ...
                ['The graph publishes an edge %s -> %s calling "%s", and ', ...
                'this function has no branch for it. That is an internal ', ...
                'inconsistency between the edge table and its execution, ', ...
                'and it is guarded rather than left to fail as an ', ...
                'unassigned output. The contract test that executes every ', ...
                'published edge is what proves it cannot happen.'], ...
                edge.from, edge.to, edge.functionName);
    end
end

function frameName = rswFrameName(requested)
%RSWFRAMENAME The rotationGcrsToOrbitFrame Frame value for a refused orbit frame.
%   RTN is the same frame as RSW under another name, and
%   rotationGcrsToOrbitFrame accepts only RSW, LVLH and NTW, so the recipe must
%   not name RTN.

    frameName = requested;
    if strcmp(requested, "RTN")
        frameName = "RSW";
    end
end

function [fromFrame, toFrame] = leadingArguments(fromFrame, toFrame)
% The optional positional arguments, as the arguments block declared them.
arguments
    fromFrame (1,1) string = ""
    toFrame (1,1) string = ""
end
end

function data = dataArguments(data)
% The data this function takes by name: what is no option (options standard, section 2).
arguments
    data.Ellipsoid = ""
end
end
