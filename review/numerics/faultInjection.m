function faultInjection(root)
%FAULTINJECTION Apply one change at a time to a temporary copy and run the relevant test classes.
%   Faults are read from faults.tsv beside this file:
%   id <TAB> kernel file (relative) <TAB> kind <TAB> old text <TAB> new text <TAB> test classes (comma separated)
%   The repo itself is never modified.
    here = fileparts(mfilename('fullpath'));
    lines = string(splitlines(fileread(fullfile(here, 'faults.tsv'))));
    lines = lines(strlength(strtrim(lines)) > 0 & ~startsWith(lines, "#"));
    copyRoot = fullfile(tempname, 'rsCopy');
    mkdir(copyRoot);
    copyfile(fullfile(root, '+referenceSystem'), fullfile(copyRoot, '+referenceSystem'));
    copyfile(fullfile(root, 'test'), fullfile(copyRoot, 'test'));
    copyfile(fullfile(root, 'data'), fullfile(copyRoot, 'data'));
    copyfile(fullfile(root, 'mex'), fullfile(copyRoot, 'mex'));
    copyfile(fullfile(root, 'setupReferenceSystem.m'), copyRoot);
    oldPath = path;
    restorePath = onCleanup(@() path(oldPath));
    rmpath(root);
    addpath(copyRoot); addpath(fullfile(copyRoot, 'test'));
    fprintf('FI copy at %s; referenceSystem.toolboxVersion from %s\n', copyRoot, which('referenceSystem.toolboxVersion'));
    % sanity run: unmodified copy, all listed classes
    for k = 1:numel(lines)
        f = split(lines(k), sprintf('\t'));
        if numel(f) ~= 6
            fprintf('FI %s MALFORMED (%d fields)\n', f(1), numel(f)); continue
        end
        [id, file, kind, oldText, newText, classes] = deal(f(1), f(2), f(3), unesc(f(4)), unesc(f(5)), split(f(6), ","));
        target = fullfile(copyRoot, '+referenceSystem', file);
        original = fileread(target);
        if contains(original, sprintf('\r\n'))
            oldText = replace(oldText, newline, sprintf('\r\n'));
            newText = replace(newText, newline, sprintf('\r\n'));
        end
        nOcc = count(string(original), oldText);
        if nOcc ~= 1
            fprintf('FI %s %s NOT APPLIED: old text occurs %d times\n', id, file, nOcc); continue
        end
        writeFile(target, replace(string(original), oldText, newText));
        clear functions; rehash; %#ok<CLFUNC>
        detectedBy = strings(0, 1); nRun = 0; err = "";
        try
            for c = classes.'
                suite = matlab.unittest.TestSuite.fromFile(fullfile(copyRoot, 'test', c + ".m"));
                suite = suite.selectIf(~matlab.unittest.selectors.HasTag("speed") & ~matlab.unittest.selectors.HasTag("realdata"));
                r = run(matlab.unittest.TestRunner.withNoPlugins, suite);
                nRun = nRun + numel(r);
                detectedBy = [detectedBy; string({r([r.Failed]).Name}).']; %#ok<AGROW>
            end
        catch e
            err = string(e.identifier);
        end
        writeFile(target, original);
        clear functions; rehash; %#ok<CLFUNC>
        if isempty(detectedBy)
            verdict = "UNDETECTED";
        else
            verdict = "detected";
        end
        fprintf('FI %s | %s | %s | %s | %d tests | %d failed | first: %s %s\n', id, file, kind, verdict, ...
            nRun, numel(detectedBy), strjoin(detectedBy(1:min(2,end)), ' ; '), err);
    end
    clear restorePath
    rehash;
end

function s = unesc(s)
    s = replace(s, "\n", newline);
end

function writeFile(p, txt)
    fid = fopen(p, 'w'); fprintf(fid, '%s', txt); fclose(fid);
end
