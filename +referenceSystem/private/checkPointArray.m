function points = checkPointArray(points, columnCount, argumentName, layout, ...
        functionName, identifierReason)
%CHECKPOINTARRAY Check a one-point-per-row array and turn [] into zero points.
%
%   points = checkPointArray(points, columnCount, argumentName, layout, functionName)
%   points = checkPointArray(..., identifierReason)
%
%   PACKAGE-PRIVATE. Every coordinate function takes its points as an array
%   with one point per row and a fixed number of columns, and every one of
%   them accepts [] as "no points". The check and the conversion were copied
%   into nineteen files; they live here so that the rule cannot drift apart
%   between them. The error is raised under the caller's own name.
%
% INPUT ARGUMENTS
%   Name               Size   Type     Units  Description
%   ----               ----   ----     -----  -----------
%   points             NxC    double   any    The array to check.
%   columnCount        1x1    double   -      Admitted column counts: 3, 2, or
%                      or 1x2                 [2 3] for "Nx2 or Nx3". The
%                                             first entry is the width of the
%                                             empty array returned for [].
%   argumentName       1x1    string   -      Name of the argument, for the
%                                             message, e.g. "geodetic".
%   layout             1x1    string   -      What a row holds, for the
%                                             message, e.g. "one point per
%                                             row as [lat lon h]".
%   functionName       1x1    string   -      Public caller, for the
%                                             identifier.
%   identifierReason   1x1    string   -      Reason part of the identifier.
%                                             Default "wrongPointSize";
%                                             "wrongOriginSize" for an origin.
%
% OUTPUT ARGUMENTS
%   Name     Size   Type     Units  Description
%   ----     ----   ----     -----  -----------
%   points   NxC    double   any    The input unchanged, or zeros(0, C) with
%                                   C = columnCount(1) when it was empty.
%
% METHOD
%   An array that is not a matrix, or a non-empty one whose column count is
%   not admitted, is refused. An empty array of any width means "no points"
%   and is returned as zeros(0, C), because [] (0x0) left as it is fails
%   further in with a MATLAB-internal indexing or size error. A square 3x3
%   array is three points: the layout is fixed by rule, never guessed from
%   the shape.
%
% ACCURACY
%   Not applicable; no arithmetic is performed.
%
% ERRORS
%   referenceSystem:<caller>:wrongPointSize
%   referenceSystem:<caller>:wrongOriginSize
%       Whichever identifierReason names, under the caller's name.
%
% REFERENCES
%   None.
%
% EXAMPLE
%   % Not called directly; see geodeticToCartesian.
%
% KEYWORDS
%   point array, size check, one point per row, empty input, private
%
% See also CHECKLATITUDE, WRAPLONGITUDE, RESOLVEELLIPSOID.
%
% -------------------------------------------------------------------------
% referenceSystem v10.1
% Developed by Matthias Weigelt with the assistance of Claude Opus 5 (Anthropic)
% Created: 2026-12-04 10:00 (CET, UTC+01:00)
% -------------------------------------------------------------------------

%#codegen

    if nargin < 6
        identifierReason = 'wrongPointSize';
    end

    if ~ismatrix(points) || (~any(size(points, 2) == columnCount) && ~isempty(points))
        if isscalar(columnCount)
            sizeText = sprintf('Nx%d', columnCount);
        else
            sizeText = sprintf('Nx%d or Nx%d', columnCount(1), columnCount(2));
        end
        squareNote = '';
        if isequal(columnCount, 3)
            squareNote = ' A 3x3 array is three points, not one transposed triple.';
        end
        error(sprintf('referenceSystem:%s:%s', functionName, identifierReason), ...
            '%s must be %s, %s; it is %s.%s', argumentName, sizeText, layout, ...
            mat2str(size(points)), squareNote);
    end
    if isempty(points)
        % [] means no points, as a 0xC array does; left 0x0 it fails further
        % down with a MATLAB-internal error.
        points = zeros(0, columnCount(1));
    end
end
