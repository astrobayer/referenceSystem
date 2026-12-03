function undulation = geoidUndulation(geodetic, geoidGrid, options)
%GEOIDUNDULATION Interpolate the geoid undulation from a regular grid.
%
%   undulation = geoidUndulation(geodetic, geoidGrid) interpolates the geoid
%   undulation N at the Nx2 or Nx3 query points from a regular latitude and
%   longitude grid.
%
%   undulation = geoidUndulation(geodetic, geoidGrid, 'Method', "spline")
%
% INPUT ARGUMENTS
%   Name          Size   Type     Units    Description
%   ----          ----   ----     -----    -----------
%   geodetic      Nx2    double   rad|deg  Query points, column 1 latitude,
%                                          column 2 longitude, one per ROW. An
%                                          Nx3 array is accepted and its third
%                                          column ignored.
%   geoidGrid     1x1    struct   -        The grid; see below.
%   .latitude     1xM    double   deg      Grid latitudes, strictly monotonic,
%                                          ascending or descending.
%   .longitude    1xK    double   deg      Grid longitudes, strictly ascending.
%                                          Either convention, -180 to 180 or
%                                          0 to 360; queries are wrapped into it.
%                                          A global grid may stop one spacing
%                                          short of closing the circle.
%   .undulation   MxK    double   m        N on the grid, rows latitude, columns
%                                          longitude, positive where the geoid is
%                                          above the ellipsoid. For a
%                                          quasigeoid model this is the height
%                                          anomaly instead; see METHOD.
%
% OPTIONAL NAME-VALUE ARGUMENTS
%   Name        Size   Type     Default    Description
%   ----        ----   ----     -------    -----------
%   Method      1x1    string   "linear"   "linear", "spline" or "cubic", passed
%                                          to interp2.
%   AngleUnit   1x1    string   "rad"      Unit of the query angles. THE GRID IS
%                                          ALWAYS IN DEGREES.
%
% OUTPUT ARGUMENTS
%   Name         Size   Type     Units  Description
%   ----         ----   ----     -----  -----------
%   undulation   Nx1    double   m      N at each query point.
%
% METHOD
%   Bilinear interpolation of the grid by default, with the query longitudes
%   wrapped into the grid's own range so that a grid on 0 to 360 and a query at
%   -10 degrees meet correctly. A GLOBAL grid that stops one spacing short of
%   360 degrees, such as 0:0.25:359.75, is closed across the seam: a query
%   between its last longitude and 360 degrees is interpolated between the
%   last column and the first. A grid is treated as global when the gap from
%   its last longitude round to its first is at most its largest spacing.
%
%   The grid is not bundled with this toolbox and never will be: EGM96 is about
%   2 MB and EGM2008 at 1 arcminute is about 2.6 GB, and a geoid model is a
%   choice the user makes, not a constant.
%
%   LOADING A GRID. Any source works as long as it becomes the struct above.
%   For the NGA distributions the 15 arcminute EGM96 file and the 1 or
%   2.5 arcminute EGM2008 files are plain binary grids of single precision
%   values, row major from north to south and from 0 degrees east; read them
%   with fread, reshape, and build the two coordinate vectors from the stated
%   spacing. A GeoTIFF or NetCDF distribution can be read with readgeoraster or
%   ncread and needs the same three fields.
%
%   A POINT OUTSIDE THE GRID IS AN ERROR, not a NaN. A regional grid is a common
%   input and a query outside it is a mistake in the data or in the region, not
%   an undefined geometry: returning NaN would put it into a height that looks
%   like a number until it is differenced. On a global grid only the latitude
%   range can be violated; on a regional grid the longitude range can too, and
%   both are refused. This differs from the undefined-but-valid NaN of
%   enuToAzimuthElevation, where the point itself is legitimate.
%
%   A QUASIGEOID GIVES NORMAL HEIGHTS. Many modern regional models (GCG2016,
%   for example) are quasigeoids: their grid holds the height anomaly zeta,
%   not the undulation N, and h - zeta is the normal height H*, not the
%   orthometric height H. The interpolation is the same; the name of the
%   result is not.
%
%   THE NAME IS geoidUndulation AND NOT geoidheight. N is the undulation, the
%   separation between the geoid and the ellipsoid; "geoid height" is ambiguous
%   with the orthometric height H, which is the height OF A POINT above the
%   geoid. The name is chosen on terminological merit, not only to avoid the
%   Aerospace Toolbox function geoidheight.
%
% ACCURACY
%   The interpolation error, not the geoid model error. Bilinear interpolation
%   of a smooth field on a grid of spacing d carries an error of about
%   d^2/8 times the second derivative of N. For EGM2008 on a 1 arcminute grid
%   this is below 1 mm in mountainous terrain and far less elsewhere; on the
%   15 arcminute EGM96 grid it reaches a few centimetres in areas of strong
%   gradient. "spline" reduces the interpolation error by roughly an order of
%   magnitude on a smooth grid and is worth using on the coarser ones.
%
%   The model error dominates in every case: about 0.1 m globally for EGM2008,
%   better than 0.05 m over well surveyed regions, and 0.01 m for a modern
%   regional quasigeoid (whose values are height anomalies; see METHOD). No
%   interpolation method improves on that.
%
% ERRORS
%   referenceSystem:geoidUndulation:wrongPointSize
%   referenceSystem:geoidUndulation:malformedGrid
%   referenceSystem:geoidUndulation:gridNotMonotonic
%   referenceSystem:geoidUndulation:outsideGrid
%
% REFERENCES
%   N. K. Pavlis, S. A. Holmes, S. C. Kenyon, J. K. Factor (2012), The
%   development and evaluation of the Earth Gravitational Model 2008 (EGM2008),
%   Journal of Geophysical Research 117, B04406.
%   W. Torge and J. Mueller (2012), Geodesy, 4th ed., de Gruyter, Sect. 6.
%
% EXAMPLE
%   undulationGrid = 47 + zeros(721, 1440);      % stand-in for a loaded model
%   geoidGrid = struct('latitude', -90:0.25:90, 'longitude', 0:0.25:359.75, ...
%       'undulation', undulationGrid);
%   N = referenceSystem.geoidUndulation([49.14 12.88], geoidGrid, ...
%       'AngleUnit', "deg");
%
% KEYWORDS
%   geoid, undulation, EGM96, EGM2008, quasigeoid, interpolation, grid,
%   orthometric height
%
% See also ELLIPSOIDALTOORTHOMETRIC, ORTHOMETRICTOELLIPSOIDAL, CARTESIANTOGEODETIC.
%
% -------------------------------------------------------------------------
% referenceSystem v7.2
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-07-26 07:40 (CEST, UTC+02:00) - session S4, prompt P13
% -------------------------------------------------------------------------

    arguments
        geodetic double {mustBeReal, mustBeFinite}
        geoidGrid (1,1) struct
        options.Method (1,1) string {mustBeMember(options.Method, ...
            ["linear", "spline", "cubic"])} = "linear"
        options.AngleUnit (1,1) string {mustBeMember(options.AngleUnit, ...
            ["rad", "deg"])} = "rad"
    end

    if ~ismatrix(geodetic) || (size(geodetic, 2) ~= 2 && size(geodetic, 2) ~= 3)
        error('referenceSystem:geoidUndulation:wrongPointSize', ...
            ['geodetic must be Nx2 or Nx3, one point per row as [lat lon]; ', ...
            'it is %s.'], mat2str(size(geodetic)));
    end
    for field = ["latitude", "longitude", "undulation"]
        if ~isfield(geoidGrid, field)
            error('referenceSystem:geoidUndulation:malformedGrid', ...
                ['geoidGrid has no field "%s". It needs .latitude (1xM deg), ', ...
                '.longitude (1xK deg) and .undulation (MxK m).'], field);
        end
    end

    gridLatitude = double(geoidGrid.latitude(:)).';
    gridLongitude = double(geoidGrid.longitude(:)).';
    gridUndulation = double(geoidGrid.undulation);

    if ~isequal(size(gridUndulation), [numel(gridLatitude), numel(gridLongitude)])
        error('referenceSystem:geoidUndulation:malformedGrid', ...
            ['undulation is %s but the grid is %dx%d; rows must be latitude ', ...
            'and columns longitude.'], mat2str(size(gridUndulation)), ...
            numel(gridLatitude), numel(gridLongitude));
    end
    if any(diff(gridLongitude) <= 0) || any(diff(gridLatitude) == 0) || ...
            (any(diff(gridLatitude) > 0) && any(diff(gridLatitude) < 0))
        error('referenceSystem:geoidUndulation:gridNotMonotonic', ...
            ['Grid longitudes must be strictly ascending and grid latitudes ', ...
            'strictly monotonic.']);
    end

    queryLatitude = geodetic(:, 1);
    queryLongitude = geodetic(:, 2);
    if strcmp(options.AngleUnit, "rad")
        queryLatitude = rad2deg(queryLatitude);
        queryLongitude = rad2deg(queryLongitude);
    end

    % A query within rounding of a grid edge is ON the edge (R-015, fixed in
    % 7.2.0): rad2deg(deg2rad(48)) is 48.000000000000007, and a radian query
    % on the edge of a regional grid was refused as outside. The tolerance,
    % four ulp of 360 degrees (2.5 um on the ground), is far below any grid
    % spacing and only absorbs the unit conversion.
    snapTolerance = 4*eps(360);
    edge = [gridLatitude(1), gridLatitude(end)];
    for k = 1:2
        near = abs(queryLatitude - edge(k)) <= snapTolerance;
        queryLatitude(near) = edge(k);
    end
    edge = [gridLongitude(1), gridLongitude(end)];
    for k = 1:2
        near = abs(queryLongitude - edge(k)) <= snapTolerance;
        queryLongitude(near) = edge(k);
    end

    % Wrap the query longitude into the grid's own convention, whichever it is.
    queryLongitude = mod(queryLongitude - gridLongitude(1), 360) + ...
        gridLongitude(1);

    latitudeLimit = sort([gridLatitude(1), gridLatitude(end)]);
    outside = queryLatitude < latitudeLimit(1) | queryLatitude > latitudeLimit(2);
    if any(outside)
        bad = find(outside, 1);
        error('referenceSystem:geoidUndulation:outsideGrid', ...
            ['Point %d is at latitude %.6g deg, outside the grid range ', ...
            '%.6g to %.6g deg. A query outside a regional grid is a mistake ', ...
            'in the data, not an undefined value, so it is refused rather ', ...
            'than returned as NaN.'], bad, queryLatitude(bad), ...
            latitudeLimit(1), latitudeLimit(2));
    end

    % After the wrap a query can lie only beyond the last grid longitude. On a
    % global grid that is the seam and is interpolated across it below; on a
    % regional grid it is outside the grid and refused, as the latitude is.
    inSeam = queryLongitude > gridLongitude(end);
    if any(inSeam) && ~isGlobalGrid(gridLongitude)
        bad = find(inSeam, 1);
        error('referenceSystem:geoidUndulation:outsideGrid', ...
            ['Point %d is at longitude %.6g deg (wrapped into the grid''s ', ...
            'convention), outside the grid range %.6g to %.6g deg. A query ', ...
            'outside a regional grid is a mistake ', ...
            'in the data, not an undefined value, so it is refused rather ', ...
            'than returned as NaN.'], bad, queryLongitude(bad), ...
            gridLongitude(1), gridLongitude(end));
    end

    undulation = interp2(gridLongitude, gridLatitude, gridUndulation, ...
        queryLongitude, queryLatitude, char(options.Method));

    if any(inSeam)
        % Close the circle with the first column repeated at +360 degrees,
        % only for the seam queries, so every other result is unchanged.
        undulation(inSeam) = interp2( ...
            [gridLongitude, gridLongitude(1) + 360], gridLatitude, ...
            [gridUndulation, gridUndulation(:, 1)], ...
            queryLongitude(inSeam), queryLatitude(inSeam), char(options.Method));
    end
end

% -------------------------------------------------------------------------

function isGlobal = isGlobalGrid(gridLongitude)
%ISGLOBALGRID True when the grid stops at most one spacing short of 360 deg.
%   The relative 1e-9 absorbs the rounding of a spacing such as 1/60 degree
%   accumulated over a full circle of grid longitudes.

    if numel(gridLongitude) < 2
        isGlobal = false;
        return
    end
    seamGap = gridLongitude(1) + 360 - gridLongitude(end);
    isGlobal = seamGap <= max(diff(gridLongitude))*(1 + 1e-9);
end
