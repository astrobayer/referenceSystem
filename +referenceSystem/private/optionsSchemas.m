function registry = optionsSchemas()
%OPTIONSSCHEMAS  The options targets of the toolbox and the schema of each.
%
%   registry = optionsSchemas()
%
%   The ONE authority for the options of the functions of referenceSystem: name,
%   default, class, size, range and admitted values (options standard R3). Read
%   by referenceSystem.optionSet through the common options engine. A target has the
%   name of its function (a class method: Class_method). The rows were
%   generated from the arguments blocks of main by convertToEngine.py, so they
%   state what the blocks stated; a validator the engine does not state itself
%   is run as it is (iRunValidators).
%
%   SYNTAX
%     registry = optionsSchemas()
%
%   INPUTS
%     none
%
%   OUTPUTS
%     registry  (1,1) struct   one field per target, each a (1,1)
%                              function_handle returning the target's
%                              schema: .name, .version, .fields (n,6) cell
%                              {Name, Default, Class, Size, Description,
%                              Extras}, .rules (m,3) cell
%
%   ERRORS
%     none; the engine checks a schema when it reads it
%     (referenceSystem:options:badSchema)
%
%   ALGORITHM
%     A table of rows; nothing is computed here but derived defaults,
%     which the engine evaluates.
%
%   EXAMPLE
%     r = optionsSchemas(); S = r.("<target>")();   % from referenceSystem.optionSet
%
%   See also referenceSystem.optionSet.
%
%   Generated 2026-12-18 21:48 UTC by Claude Opus 5.5 (Anthropic); convertToEngine.py.
registry = struct();
    registry.angularVelocityFromRotationRate = @iTarget_angularVelocityFromRotationRate;
    registry.applyHelmert7 = @iTarget_applyHelmert7;
    registry.applyMolodensky = @iTarget_applyMolodensky;
    registry.applyRotation = @iTarget_applyRotation;
    registry.axisAngleFromRotation = @iTarget_axisAngleFromRotation;
    registry.azimuthElevationToEnu = @iTarget_azimuthElevationToEnu;
    registry.barycentricBodyState = @iTarget_barycentricBodyState;
    registry.bcrsToGcrs = @iTarget_bcrsToGcrs;
    registry.bodyRotationElements = @iTarget_bodyRotationElements;
    registry.buildDocumentation = @iTarget_buildDocumentation;
    registry.buildMex = @iTarget_buildMex;
    registry.cartesianToEnu = @iTarget_cartesianToEnu;
    registry.cartesianToGeodetic = @iTarget_cartesianToGeodetic;
    registry.cartesianToSpherical = @iTarget_cartesianToSpherical;
    registry.cipCoordinates = @iTarget_cipCoordinates;
    registry.convertCoordinates = @iTarget_convertCoordinates;
    registry.convertItrf = @iTarget_convertItrf;
    registry.convertTimeScale = @iTarget_convertTimeScale;
    registry.dataPool = @iTarget_dataPool;
    registry.downloadData = @iTarget_downloadData;
    registry.earthOrientationInterpolant = @iTarget_earthOrientationInterpolant;
    registry.earthRotationAngle = @iTarget_earthRotationAngle;
    registry.enuToAzimuthElevation = @iTarget_enuToAzimuthElevation;
    registry.enuToCartesian = @iTarget_enuToCartesian;
    registry.eopPartialsConstantAxis = @iTarget_eopPartialsConstantAxis;
    registry.ephemerisBodies = @iTarget_ephemerisBodies;
    registry.eulerSequenceFromQuaternion = @iTarget_eulerSequenceFromQuaternion;
    registry.eulerSequenceFromRotation = @iTarget_eulerSequenceFromRotation;
    registry.fundamentalArguments = @iTarget_fundamentalArguments;
    registry.gcrsToBcrs = @iTarget_gcrsToBcrs;
    registry.geocentricBodyState = @iTarget_geocentricBodyState;
    registry.geodeticToCartesian = @iTarget_geodeticToCartesian;
    registry.geodeticToUtm = @iTarget_geodeticToUtm;
    registry.geoidUndulation = @iTarget_geoidUndulation;
    registry.graceFoImuIncrements = @iTarget_graceFoImuIncrements;
    registry.greenwichSiderealTime = @iTarget_greenwichSiderealTime;
    registry.integrateAttitude = @iTarget_integrateAttitude;
    registry.integrateAttitudeIncrements = @iTarget_integrateAttitudeIncrements;
    registry.interpolateEop = @iTarget_interpolateEop;
    registry.interpolateQuaternions = @iTarget_interpolateQuaternions;
    registry.invertQuaternion = @iTarget_invertQuaternion;
    registry.invertRotation = @iTarget_invertRotation;
    registry.multiplyQuaternions = @iTarget_multiplyQuaternions;
    registry.normalizeQuaternion = @iTarget_normalizeQuaternion;
    registry.orbitSunGeometry = @iTarget_orbitSunGeometry;
    registry.quaternionFromEulerSequence = @iTarget_quaternionFromEulerSequence;
    registry.quaternionFromRotation = @iTarget_quaternionFromRotation;
    registry.readEop = @iTarget_readEop;
    registry.readEphemeris = @iTarget_readEphemeris;
    registry.rollPitchYawFromRotation = @iTarget_rollPitchYawFromRotation;
    registry.rotationFromAxisAngle = @iTarget_rotationFromAxisAngle;
    registry.rotationFromEulerSequence = @iTarget_rotationFromEulerSequence;
    registry.rotationFromQuaternion = @iTarget_rotationFromQuaternion;
    registry.rotationFromRollPitchYaw = @iTarget_rotationFromRollPitchYaw;
    registry.rotationGcrsToOrbitFrame = @iTarget_rotationGcrsToOrbitFrame;
    registry.rotationIcrfToBodyFixed = @iTarget_rotationIcrfToBodyFixed;
    registry.rotationItrsToEnu = @iTarget_rotationItrsToEnu;
    registry.rotationItrsToGcrs = @iTarget_rotationItrsToGcrs;
    registry.rotationItrsToGcrsPartials = @iTarget_rotationItrsToGcrsPartials;
    registry.rotationItrsToNed = @iTarget_rotationItrsToNed;
    registry.rotationNavigationToBody = @iTarget_rotationNavigationToBody;
    registry.rotationRateFromAngularVelocity = @iTarget_rotationRateFromAngularVelocity;
    registry.rotationX = @iTarget_rotationX;
    registry.rotationY = @iTarget_rotationY;
    registry.rotationZ = @iTarget_rotationZ;
    registry.runTestSuite = @iTarget_runTestSuite;
    registry.sphericalToCartesian = @iTarget_sphericalToCartesian;
    registry.teardownReferenceSystem = @iTarget_teardownReferenceSystem;
    registry.utmToGeodetic = @iTarget_utmToGeodetic;
    registry.wanderAzimuthRotation = @iTarget_wanderAzimuthRotation;
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_angularVelocityFromRotationRate()
% The options of referenceSystem.angularVelocityFromRotationRate,
% generated from its arguments block by convertToEngine.py.
S.name = "angularVelocityFromRotationRate";
S.version = 1;
S.fields = {
    "Resolution", "body", "string", [1 1], ...
        "see the help of referenceSystem.angularVelocityFromRotationRate", ...
        {"Allowed", ["body", "navigation"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.angularVelocityFromRotationRate", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_applyHelmert7()
% The options of referenceSystem.applyHelmert7,
% generated from its arguments block by convertToEngine.py.
S.name = "applyHelmert7";
S.version = 1;
S.fields = {
    "HelmertConvention", "", "string", [1 1], ...
        "see the help of referenceSystem.applyHelmert7", ...
        {"Allowed", ["positionVector", "coordinateFrame", ""]}
    "ParameterUnits", "", "string", [1 1], ...
        "see the help of referenceSystem.applyHelmert7", ...
        {"Allowed", ["si", "itrf", "datum", ""]}
    "Inverse", false, "logical", [1 1], ...
        "see the help of referenceSystem.applyHelmert7", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_applyMolodensky()
% The options of referenceSystem.applyMolodensky,
% generated from its arguments block by convertToEngine.py.
S.name = "applyMolodensky";
S.version = 1;
S.fields = {
    "SourceEllipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.applyMolodensky", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.applyMolodensky", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_applyRotation()
% The options of referenceSystem.applyRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "applyRotation";
S.version = 1;
S.fields = {
    "Inverse", false, "logical", [1 1], ...
        "see the help of referenceSystem.applyRotation", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_axisAngleFromRotation()
% The options of referenceSystem.axisAngleFromRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "axisAngleFromRotation";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.axisAngleFromRotation", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.axisAngleFromRotation", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_azimuthElevationToEnu()
% The options of referenceSystem.azimuthElevationToEnu,
% generated from its arguments block by convertToEngine.py.
S.name = "azimuthElevationToEnu";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.azimuthElevationToEnu", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_barycentricBodyState()
% The options of referenceSystem.barycentricBodyState,
% generated from its arguments block by convertToEngine.py.
S.name = "barycentricBodyState";
S.version = 1;
S.fields = cell(0, 6);
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_bcrsToGcrs()
% The options of referenceSystem.bcrsToGcrs,
% generated from its arguments block by convertToEngine.py.
S.name = "bcrsToGcrs";
S.version = 1;
S.fields = {
    "CoordinateScale", "", "string", [1 1], ...
        "see the help of referenceSystem.bcrsToGcrs", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_bodyRotationElements()
% The options of referenceSystem.bodyRotationElements,
% generated from its arguments block by convertToEngine.py.
S.name = "bodyRotationElements";
S.version = 1;
S.fields = {
    "SpiceFrame", "", "string", [1 1], ...
        "see the help of referenceSystem.bodyRotationElements", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_buildDocumentation()
% The options of referenceSystem.buildDocumentation,
% generated from its arguments block by convertToEngine.py.
S.name = "buildDocumentation";
S.version = 1;
S.fields = {
    "ToolboxRoot", "", "string", [1 1], ...
        "see the help of referenceSystem.buildDocumentation", ...
        {}
    "Output", "", "string", [1 1], ...
        "see the help of referenceSystem.buildDocumentation", ...
        {}
    "Steps", ["reference", "search"], "string", [1 NaN], ...
        "see the help of referenceSystem.buildDocumentation", ...
        {"Allowed", ["reference", "search"]}
    "Force", false, "logical", [1 1], ...
        "see the help of referenceSystem.buildDocumentation", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_buildMex()
% The options of referenceSystem.buildMex,
% generated from its arguments block by convertToEngine.py.
S.name = "buildMex";
S.version = 1;
S.fields = {
    "OpenMp", true, "logical", [1 1], ...
        "see the help of referenceSystem.buildMex", ...
        {}
    "Debug", false, "logical", [1 1], ...
        "see the help of referenceSystem.buildMex", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_cartesianToEnu()
% The options of referenceSystem.cartesianToEnu,
% generated from its arguments block by convertToEngine.py.
S.name = "cartesianToEnu";
S.version = 1;
S.fields = {
    "OriginFormat", "geodetic", "string", [1 1], ...
        "see the help of referenceSystem.cartesianToEnu", ...
        {"Allowed", ["geodetic", "cartesian"]}
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.cartesianToEnu", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.cartesianToEnu", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_cartesianToGeodetic()
% The options of referenceSystem.cartesianToGeodetic,
% generated from its arguments block by convertToEngine.py.
S.name = "cartesianToGeodetic";
S.version = 1;
S.fields = {
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.cartesianToGeodetic", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.cartesianToGeodetic", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_cartesianToSpherical()
% The options of referenceSystem.cartesianToSpherical,
% generated from its arguments block by convertToEngine.py.
S.name = "cartesianToSpherical";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.cartesianToSpherical", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_cipCoordinates()
% The options of referenceSystem.cipCoordinates,
% generated from its arguments block by convertToEngine.py.
S.name = "cipCoordinates";
S.version = 1;
S.fields = {
    "DX", 0, "double", [NaN 1], ...
        "see the help of referenceSystem.cipCoordinates", ...
        {"AllowNaN", true}
    "DY", 0, "double", [NaN 1], ...
        "see the help of referenceSystem.cipCoordinates", ...
        {"AllowNaN", true}
    "CipModel", "auto", "string", [1 1], ...
        "see the help of referenceSystem.cipCoordinates", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_convertCoordinates()
% The options of referenceSystem.convertCoordinates,
% generated from its arguments block by convertToEngine.py.
S.name = "convertCoordinates";
S.version = 1;
S.fields = {
    "DecimalYear", [], "double", [NaN NaN], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"AllowEmpty", true, "AllowNaN", true}
    "Origin", [], "double", [NaN NaN], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"AllowEmpty", true, "AllowNaN", true}
    "Zone", [], "double", [NaN NaN], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"AllowEmpty", true, "AllowNaN", true}
    "Hemisphere", [], "double", [NaN NaN], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"AllowEmpty", true, "AllowNaN", true}
    "Ellipsoid", "", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"AllowEmpty", true}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"Allowed", ["rad", "deg"]}
    "Velocity", zeros(0, 3), "double", [NaN NaN], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {"AllowNaN", true}
    "IncludeEdgeRecords", false, "logical", [1 1], ...
        "see the help of referenceSystem.convertCoordinates", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_convertItrf()
% The options of referenceSystem.convertItrf,
% generated from its arguments block by convertToEngine.py.
S.name = "convertItrf";
S.version = 1;
S.fields = {
    "Velocity", zeros(0, 3), "double", [NaN NaN], ...
        "see the help of referenceSystem.convertItrf", ...
        {"AllowNaN", true}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_convertTimeScale()
% The options of referenceSystem.convertTimeScale,
% generated from its arguments block by convertToEngine.py.
S.name = "convertTimeScale";
S.version = 1;
S.fields = {
    "Dut1", zeros(0, 1), "double", [NaN 1], ...
        "see the help of referenceSystem.convertTimeScale", ...
        {"Min", -realmax, "Max", realmax}
    "Observer", [0; 0; 0], "double", [3 NaN], ...
        "see the help of referenceSystem.convertTimeScale", ...
        {"Min", -realmax, "Max", realmax}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_dataPool()
% The options of referenceSystem.dataPool,
% generated from its arguments block by convertToEngine.py.
S.name = "dataPool";
S.version = 1;
S.fields = {
    "DataPool", "", "string", [1 1], ...
        "see the help of referenceSystem.dataPool", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_downloadData()
% The options of referenceSystem.downloadData,
% generated from its arguments block by convertToEngine.py.
S.name = "downloadData";
S.version = 1;
S.fields = {
    "Set", "all", "string", [1 1], ...
        "see the help of referenceSystem.downloadData", ...
        {}
    "Span", "both", "string", [1 1], ...
        "see the help of referenceSystem.downloadData", ...
        {}
    "Series", strings(1, 0), "string", [1 NaN], ...
        "see the help of referenceSystem.downloadData", ...
        {}
    "DataPool", "", "string", [1 1], ...
        "see the help of referenceSystem.downloadData", ...
        {}
    "Overwrite", false, "logical", [1 1], ...
        "see the help of referenceSystem.downloadData", ...
        {}
    "Timeout", 900, "double", [1 1], ...
        "see the help of referenceSystem.downloadData", ...
        {"Min", 0, "MinExclusive", true}
    "Verbose", true, "logical", [1 1], ...
        "see the help of referenceSystem.downloadData", ...
        {}
    "FileID", -1, "double", [1 1], ...
        "File identifier from fopen the messages also go to (-1: none)", ...
        {"Integer", true}
    "ShowOnScreen", true, "logical", [1 1], ...
        "Print the messages on screen", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_earthOrientationInterpolant()
% The options of referenceSystem.earthOrientationInterpolant,
% generated from its arguments block by convertToEngine.py.
S.name = "earthOrientationInterpolant";
S.version = 1;
S.fields = {
    "Degree", 20, "double", [1 1], ...
        "see the help of referenceSystem.earthOrientationInterpolant", ...
        {"Integer", true, "Min", 0, "MinExclusive", true}
    "PanelSpan", 1, "double", [1 1], ...
        "see the help of referenceSystem.earthOrientationInterpolant", ...
        {"Min", 0, "MinExclusive", true, "Max", realmax}
    "Tolerance", 0.5, "double", [1 1], ...
        "see the help of referenceSystem.earthOrientationInterpolant", ...
        {"Min", 0, "MinExclusive", true, "Max", realmax}
    "ApplySubdailyCorrection", true, "logical", [1 1], ...
        "see the help of referenceSystem.earthOrientationInterpolant", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_earthRotationAngle()
% The options of referenceSystem.earthRotationAngle,
% generated from its arguments block by convertToEngine.py.
S.name = "earthRotationAngle";
S.version = 1;
S.fields = {
    "Lod", 0, "double", [NaN 1], ...
        "see the help of referenceSystem.earthRotationAngle", ...
        {"AllowNaN", true}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_enuToAzimuthElevation()
% The options of referenceSystem.enuToAzimuthElevation,
% generated from its arguments block by convertToEngine.py.
S.name = "enuToAzimuthElevation";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.enuToAzimuthElevation", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_enuToCartesian()
% The options of referenceSystem.enuToCartesian,
% generated from its arguments block by convertToEngine.py.
S.name = "enuToCartesian";
S.version = 1;
S.fields = {
    "OriginFormat", "geodetic", "string", [1 1], ...
        "see the help of referenceSystem.enuToCartesian", ...
        {"Allowed", ["geodetic", "cartesian"]}
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.enuToCartesian", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.enuToCartesian", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_eopPartialsConstantAxis()
% The options of referenceSystem.eopPartialsConstantAxis,
% generated from its arguments block by convertToEngine.py.
S.name = "eopPartialsConstantAxis";
S.version = 1;
S.fields = {
    "ApplySubdailyCorrection", true, "logical", [1 1], ...
        "see the help of referenceSystem.eopPartialsConstantAxis", ...
        {}
    "CipModel", "auto", "string", [1 1], ...
        "see the help of referenceSystem.eopPartialsConstantAxis", ...
        {}
    "Rotation", [], "double", [NaN NaN], ...
        "see the help of referenceSystem.eopPartialsConstantAxis", ...
        {"AllowEmpty", true, "AllowNaN", true}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_ephemerisBodies()
% The options of referenceSystem.ephemerisBodies,
% generated from its arguments block by convertToEngine.py.
S.name = "ephemerisBodies";
S.version = 1;
S.fields = cell(0, 6);
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_eulerSequenceFromQuaternion()
% The options of referenceSystem.eulerSequenceFromQuaternion,
% generated from its arguments block by convertToEngine.py.
S.name = "eulerSequenceFromQuaternion";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.eulerSequenceFromQuaternion", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.eulerSequenceFromQuaternion", ...
        {}
    "LockTolerance", 1e-7, "double", [1 1], ...
        "see the help of referenceSystem.eulerSequenceFromQuaternion", ...
        {"Min", 0, "MinExclusive", true, "Max", realmax}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_eulerSequenceFromRotation()
% The options of referenceSystem.eulerSequenceFromRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "eulerSequenceFromRotation";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.eulerSequenceFromRotation", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.eulerSequenceFromRotation", ...
        {}
    "LockTolerance", 1e-7, "double", [1 1], ...
        "see the help of referenceSystem.eulerSequenceFromRotation", ...
        {"Min", 0, "MinExclusive", true, "Max", realmax}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_fundamentalArguments()
% The options of referenceSystem.fundamentalArguments,
% generated from its arguments block by convertToEngine.py.
S.name = "fundamentalArguments";
S.version = 1;
S.fields = cell(0, 6);
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_gcrsToBcrs()
% The options of referenceSystem.gcrsToBcrs,
% generated from its arguments block by convertToEngine.py.
S.name = "gcrsToBcrs";
S.version = 1;
S.fields = {
    "CoordinateScale", "", "string", [1 1], ...
        "see the help of referenceSystem.gcrsToBcrs", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_geocentricBodyState()
% The options of referenceSystem.geocentricBodyState,
% generated from its arguments block by convertToEngine.py.
S.name = "geocentricBodyState";
S.version = 1;
S.fields = cell(0, 6);
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_geodeticToCartesian()
% The options of referenceSystem.geodeticToCartesian,
% generated from its arguments block by convertToEngine.py.
S.name = "geodeticToCartesian";
S.version = 1;
S.fields = {
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.geodeticToCartesian", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.geodeticToCartesian", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_geodeticToUtm()
% The options of referenceSystem.geodeticToUtm,
% generated from its arguments block by convertToEngine.py.
S.name = "geodeticToUtm";
S.version = 1;
S.fields = {
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.geodeticToUtm", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.geodeticToUtm", ...
        {"Allowed", ["rad", "deg"]}
    "Zone", [], "double", [NaN NaN], ...
        "see the help of referenceSystem.geodeticToUtm", ...
        {"AllowEmpty", true, "AllowNaN", true}
    "ZoneException", "none", "string", [1 1], ...
        "see the help of referenceSystem.geodeticToUtm", ...
        {"Allowed", ["none", "norway"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_geoidUndulation()
% The options of referenceSystem.geoidUndulation,
% generated from its arguments block by convertToEngine.py.
S.name = "geoidUndulation";
S.version = 1;
S.fields = {
    "Method", "linear", "string", [1 1], ...
        "see the help of referenceSystem.geoidUndulation", ...
        {"Allowed", ["linear", "spline", "cubic"]}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.geoidUndulation", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_graceFoImuIncrements()
% The options of referenceSystem.graceFoImuIncrements,
% generated from its arguments block by convertToEngine.py.
S.name = "graceFoImuIncrements";
S.version = 1;
S.fields = {
    "Method", "pchip", "string", [1 1], ...
        "see the help of referenceSystem.graceFoImuIncrements", ...
        {"Allowed", ["pchip", "spline", "linear"]}
    "WrapThresholdDegrees", 180, "double", [1 1], ...
        "see the help of referenceSystem.graceFoImuIncrements", ...
        {"Min", 0, "MinExclusive", true}
    "MaximumGap", 1, "double", [1 1], ...
        "see the help of referenceSystem.graceFoImuIncrements", ...
        {"Min", 0, "MinExclusive", true}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_greenwichSiderealTime()
% The options of referenceSystem.greenwichSiderealTime,
% generated from its arguments block by convertToEngine.py.
S.name = "greenwichSiderealTime";
S.version = 1;
S.fields = {
    "Type", "mean", "string", [1 1], ...
        "see the help of referenceSystem.greenwichSiderealTime", ...
        {"Allowed", ["mean", "apparent"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_integrateAttitude()
% The options of referenceSystem.integrateAttitude,
% generated from its arguments block by convertToEngine.py.
S.name = "integrateAttitude";
S.version = 1;
S.fields = {
    "Method", "rotationVector", "string", [1 1], ...
        "see the help of referenceSystem.integrateAttitude", ...
        {"Allowed", ["rotationVector", "rungeKutta4"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.integrateAttitude", ...
        {}
    "ConingCorrection", true, "logical", [1 1], ...
        "see the help of referenceSystem.integrateAttitude", ...
        {}
    "RenormalizeEvery", 1, "double", [1 1], ...
        "see the help of referenceSystem.integrateAttitude", ...
        {"Integer", true, "Min", 1}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_integrateAttitudeIncrements()
% The options of referenceSystem.integrateAttitudeIncrements,
% generated from its arguments block by convertToEngine.py.
S.name = "integrateAttitudeIncrements";
S.version = 1;
S.fields = {
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.integrateAttitudeIncrements", ...
        {}
    "ConingCorrection", true, "logical", [1 1], ...
        "see the help of referenceSystem.integrateAttitudeIncrements", ...
        {}
    "RenormalizeEvery", 1, "double", [1 1], ...
        "see the help of referenceSystem.integrateAttitudeIncrements", ...
        {"Integer", true, "Min", 1}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_interpolateEop()
% The options of referenceSystem.interpolateEop,
% generated from its arguments block by convertToEngine.py.
S.name = "interpolateEop";
S.version = 1;
S.fields = {
    "InterpolationMethod", "lagrange", "string", [1 1], ...
        "see the help of referenceSystem.interpolateEop", ...
        {"Allowed", ["lagrange", "linear", "spline"]}
    "ZonalTides", "restore", "string", [1 1], ...
        "see the help of referenceSystem.interpolateEop", ...
        {"Allowed", ["restore", "interpolate"]}
    "ExtrapolationPolicy", "error", "string", [1 1], ...
        "see the help of referenceSystem.interpolateEop", ...
        {"Allowed", ["error", "hold", "nan"]}
    "Sigma", false, "logical", [1 1], ...
        "see the help of referenceSystem.interpolateEop", ...
        {}
    "Regularize", false, "logical", [1 1], ...
        "see the help of referenceSystem.interpolateEop", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_interpolateQuaternions()
% The options of referenceSystem.interpolateQuaternions,
% generated from its arguments block by convertToEngine.py.
S.name = "interpolateQuaternions";
S.version = 1;
S.fields = {
    "Method", "slerp", "string", [1 1], ...
        "see the help of referenceSystem.interpolateQuaternions", ...
        {"Allowed", ["slerp", "squad"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.interpolateQuaternions", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_invertQuaternion()
% The options of referenceSystem.invertQuaternion,
% generated from its arguments block by convertToEngine.py.
S.name = "invertQuaternion";
S.version = 1;
S.fields = {
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.invertQuaternion", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_invertRotation()
% The options of referenceSystem.invertRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "invertRotation";
S.version = 1;
S.fields = {
    "Verify", false, "logical", [1 1], ...
        "see the help of referenceSystem.invertRotation", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_multiplyQuaternions()
% The options of referenceSystem.multiplyQuaternions,
% generated from its arguments block by convertToEngine.py.
S.name = "multiplyQuaternions";
S.version = 1;
S.fields = {
    "Convention", string.empty, ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.multiplyQuaternions", ...
        {"AllowEmpty", true}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_normalizeQuaternion()
% The options of referenceSystem.normalizeQuaternion,
% generated from its arguments block by convertToEngine.py.
S.name = "normalizeQuaternion";
S.version = 1;
S.fields = {
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.normalizeQuaternion", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_orbitSunGeometry()
% The options of referenceSystem.orbitSunGeometry,
% generated from its arguments block by convertToEngine.py.
S.name = "orbitSunGeometry";
S.version = 1;
S.fields = {
    "Equator", "cip", "string", [1 1], ...
        "see the help of referenceSystem.orbitSunGeometry", ...
        {"Allowed", ["cip", "gcrs"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_quaternionFromEulerSequence()
% The options of referenceSystem.quaternionFromEulerSequence,
% generated from its arguments block by convertToEngine.py.
S.name = "quaternionFromEulerSequence";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.quaternionFromEulerSequence", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.quaternionFromEulerSequence", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_quaternionFromRotation()
% The options of referenceSystem.quaternionFromRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "quaternionFromRotation";
S.version = 1;
S.fields = {
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.quaternionFromRotation", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_readEop()
% The options of referenceSystem.readEop,
% generated from its arguments block by convertToEngine.py.
S.name = "readEop";
S.version = 1;
S.fields = {
    "Format", "auto", "string", [1 1], ...
        "see the help of referenceSystem.readEop", ...
        {"Allowed", ["auto", "EOP 14 C04", "EOP 20 C04", "EOP 20 C04 dPsiDEpsilon",  "finals2000A"]}
    "CipModel", "auto", "string", [1 1], ...
        "see the help of referenceSystem.readEop", ...
        {"Allowed", ["auto", "IAU2006/2000A", "IAU2000A"]}
    "Bulletin", "A", "string", [1 1], ...
        "see the help of referenceSystem.readEop", ...
        {"Allowed", ["A", "B"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_readEphemeris()
% The options of referenceSystem.readEphemeris,
% generated from its arguments block by convertToEngine.py.
S.name = "readEphemeris";
S.version = 1;
S.fields = {
    "ExpectedEphemeris", "", "string", [1 1], ...
        "see the help of referenceSystem.readEphemeris", ...
        {}
    "AllowGenerations", string.empty, "string", [1 NaN], ...
        "see the help of referenceSystem.readEphemeris", ...
        {}
    "Digest", true, "logical", [1 1], ...
        "see the help of referenceSystem.readEphemeris", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rollPitchYawFromRotation()
% The options of referenceSystem.rollPitchYawFromRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "rollPitchYawFromRotation";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rollPitchYawFromRotation", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rollPitchYawFromRotation", ...
        {}
    "LockTolerance", 1e-7, "double", [1 1], ...
        "see the help of referenceSystem.rollPitchYawFromRotation", ...
        {"Min", 0, "MinExclusive", true, "Max", realmax}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationFromAxisAngle()
% The options of referenceSystem.rotationFromAxisAngle,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationFromAxisAngle";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationFromAxisAngle", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationFromAxisAngle", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationFromEulerSequence()
% The options of referenceSystem.rotationFromEulerSequence,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationFromEulerSequence";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationFromEulerSequence", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationFromEulerSequence", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationFromQuaternion()
% The options of referenceSystem.rotationFromQuaternion,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationFromQuaternion";
S.version = 1;
S.fields = {
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationFromQuaternion", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationFromRollPitchYaw()
% The options of referenceSystem.rotationFromRollPitchYaw,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationFromRollPitchYaw";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationFromRollPitchYaw", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationFromRollPitchYaw", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationGcrsToOrbitFrame()
% The options of referenceSystem.rotationGcrsToOrbitFrame,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationGcrsToOrbitFrame";
S.version = 1;
S.fields = {
    "Frame", "", "string", [1 1], ...
        "see the help of referenceSystem.rotationGcrsToOrbitFrame", ...
        {"Allowed", ["RSW", "LVLH", "NTW", ""]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationIcrfToBodyFixed()
% The options of referenceSystem.rotationIcrfToBodyFixed,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationIcrfToBodyFixed";
S.version = 1;
S.fields = {
    "SpiceFrame", "", "string", [1 1], ...
        "see the help of referenceSystem.rotationIcrfToBodyFixed", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationItrsToEnu()
% The options of referenceSystem.rotationItrsToEnu,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationItrsToEnu";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToEnu", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationItrsToGcrs()
% The options of referenceSystem.rotationItrsToGcrs,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationItrsToGcrs";
S.version = 1;
S.fields = {
    "EopFile", "", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {}
    "EopFormat", "", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {}
    "ApplySubdailyCorrection", true, "logical", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {}
    "CipModel", "auto", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {}
    "Layout", "pages", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {"Allowed", ["pages", "rows"]}
    "Derivatives", [], "double", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {"AllowEmpty", true, "Allowed", [0 1 2], "AllowNaN", true}
    "DifferenceStep", 200, "double", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {"AllowNaN", true}
    "InterpolationMethod", "", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrs", ...
        {"Allowed", ["", "lagrange", "linear", "spline"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationItrsToGcrsPartials()
% The options of referenceSystem.rotationItrsToGcrsPartials,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationItrsToGcrsPartials";
S.version = 1;
S.fields = {
    "CipModel", "auto", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrsPartials", ...
        {}
    "DifferenceStep", 200, "double", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrsPartials", ...
        {"Min", 0, "MinExclusive", true}
    "ApplySubdailyCorrection", true, "logical", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrsPartials", ...
        {}
    "InterpolationMethod", "", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToGcrsPartials", ...
        {"Allowed", ["", "lagrange", "linear", "spline"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationItrsToNed()
% The options of referenceSystem.rotationItrsToNed,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationItrsToNed";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationItrsToNed", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationNavigationToBody()
% The options of referenceSystem.rotationNavigationToBody,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationNavigationToBody";
S.version = 1;
S.fields = {
    "Convention", "", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationNavigationToBody", ...
        {"AllowEmpty", true}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationNavigationToBody", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationRateFromAngularVelocity()
% The options of referenceSystem.rotationRateFromAngularVelocity,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationRateFromAngularVelocity";
S.version = 1;
S.fields = {
    "Resolution", "body", "string", [1 1], ...
        "see the help of referenceSystem.rotationRateFromAngularVelocity", ...
        {"Allowed", ["body", "navigation"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationRateFromAngularVelocity", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationX()
% The options of referenceSystem.rotationX,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationX";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationX", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationX", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationY()
% The options of referenceSystem.rotationY,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationY";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationY", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationY", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_rotationZ()
% The options of referenceSystem.rotationZ,
% generated from its arguments block by convertToEngine.py.
S.name = "rotationZ";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.rotationZ", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.rotationZ", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_runTestSuite()
% The options of referenceSystem.runTestSuite,
% generated from its arguments block by convertToEngine.py.
S.name = "runTestSuite";
S.version = 1;
S.fields = {
    "Tags", "all", "string", [1 NaN], ...
        "see the help of referenceSystem.runTestSuite", ...
        {}
    "ExcludeTags", strings(1, 0), "string", [1 NaN], ...
        "see the help of referenceSystem.runTestSuite", ...
        {}
    "Output", "referenceSystem_testReport.txt", "string", [1 1], ...
        "see the help of referenceSystem.runTestSuite", ...
        {"Validate", @(v) iRunValidators(v, {@(v) mustBeNonzeroLengthText(v)})}
    "Verbose", false, "logical", [1 1], ...
        "see the help of referenceSystem.runTestSuite", ...
        {}
    "Instruments", true, "logical", [1 1], ...
        "see the help of referenceSystem.runTestSuite", ...
        {}
    "ScratchDir", "", "string", [1 1], ...
        "see the help of referenceSystem.runTestSuite", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_sphericalToCartesian()
% The options of referenceSystem.sphericalToCartesian,
% generated from its arguments block by convertToEngine.py.
S.name = "sphericalToCartesian";
S.version = 1;
S.fields = {
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.sphericalToCartesian", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_teardownReferenceSystem()
% The options of referenceSystem.teardownReferenceSystem,
% generated from its arguments block by convertToEngine.py.
S.name = "teardownReferenceSystem";
S.version = 1;
S.fields = {
    "Save", false, "logical", [1 1], ...
        "see the help of referenceSystem.teardownReferenceSystem", ...
        {}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_utmToGeodetic()
% The options of referenceSystem.utmToGeodetic,
% generated from its arguments block by convertToEngine.py.
S.name = "utmToGeodetic";
S.version = 1;
S.fields = {
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.utmToGeodetic", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.utmToGeodetic", ...
        {"Allowed", ["rad", "deg"]}
    };
S.rules = cell(0, 3);
end

% ------------------------------------------------------------------------------------------------
function S = iTarget_wanderAzimuthRotation()
% The options of referenceSystem.wanderAzimuthRotation,
% generated from its arguments block by convertToEngine.py.
S.name = "wanderAzimuthRotation";
S.version = 1;
S.fields = {
    "GroundVelocity", zeros(0, 2), "double", [NaN NaN], ...
        "see the help of referenceSystem.wanderAzimuthRotation", ...
        {"Min", -realmax, "Max", realmax}
    "Ellipsoid", "GRS80", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.wanderAzimuthRotation", ...
        {}
    "AngleUnit", "rad", "string", [1 1], ...
        "see the help of referenceSystem.wanderAzimuthRotation", ...
        {"Allowed", ["rad", "deg"]}
    "Convention", "geodetic", ["string" "struct"], [NaN NaN], ...
        "see the help of referenceSystem.wanderAzimuthRotation", ...
        {}
    };
S.rules = cell(0, 3);
end

% ---------------------------------------------------------------------------------------------
function why = iRunValidators(v, checks)
% The MATLAB validators the engine does not state itself, run in order: "" or the first
% message (the engine raises it as <toolbox>:options:badValue).
why = "";
for k = 1:numel(checks)
    try
        checks{k}(v);
    catch err
        why = string(err.message);
        return
    end
end
end

