#!/usr/bin/env python3
"""Mechanical audit of the referenceSystem package.

Mirrors, outside MATLAB, the checks the suite performs inside it: the section
C.3 help template, the D38 provenance tag, the section C.5 rule 2 qualified
sibling calls, the section C.2 error identifiers, the section B.2 layering read
from Contents.m, and the section C.1 style limits.  It cannot replace running
the suite - it is here so that the run does not have to find the mechanical
things.
"""
import os
import re
import subprocess
import sys


def _locateRoot():
    """Find the distribution folder whether this script sits beside it or in it.

    The script ships INSIDE referenceSystem/ but resolved ROOT as
    <own folder>/referenceSystem, so it could not run from where it ships.
    Both layouts are now accepted and a wrong one is named rather than
    reported as a missing directory three frames down.
    """
    here = os.path.dirname(os.path.abspath(__file__))
    for candidate in (os.path.dirname(here), here,
                      os.path.join(here, 'referenceSystem')):
        if os.path.isdir(os.path.join(candidate, '+referenceSystem')):
            return candidate
    sys.exit('No +referenceSystem folder beside or below %s' % here)


ROOT = _locateRoot()
PACKAGE = os.path.join(ROOT, '+referenceSystem')
# THE CARRIED FILES OF THE OPTIONS STANDARD (rev. 1.285): copied word for word from
# ci-admin options/ and pinned there, so they follow the organisation's text and not
# this toolbox's help, syntax and footer rules; tOptionsConformance checks they are the
# pinned ones.
CARRIED = {'optionsEngine.m', 'optionsEntry.m', 'tOptionsEngine.m', 'tOptionsConformance.m',
           'logbook.m', 'tLogbook.m'}


def _readHelpTag():
    """Derive BOTH provenance tags from toolboxVersion.m, never from a copy.

    Decision D38 makes toolboxVersion the single authority for this string and
    the MATLAB provenance test reads it from there. This script held its own
    copy, so after a version or model bump the two instruments would have
    disagreed - the cheap audit reporting 82 failures while the expensive one
    passed, or the reverse. That is rev. 1.53's finding in a third costume, and
    the repair is the same one: delete the copy.
    """
    source = open(os.path.join(PACKAGE, 'toolboxVersion.m'),
                  encoding='utf-8').read()
    name = re.search(r'toolboxName\s*=\s*"([^"]+)"', source)
    version = re.search(r'majorMinorVersion\s*=\s*"([^"]+)"', source)
    author = re.search(r'toolboxAuthor\s*=\s*"([^"]+)"', source)
    model = re.search(r'generatorModel\s*=\s*"([^"]+)"', source)
    if not (name and version and author and model):
        sys.exit('toolboxVersion.m does not expose the four tag literals.')
    return ('%s v%s' % (name.group(1), version.group(1)),
            'Developed by %s with the assistance of %s' % (
                author.group(1), model.group(1)))


VERSION_TAG, HELP_TAG = _readHelpTag()


def check_handover_revision_is_declared():
    """Decision D132: handoverRevision IS the top row of the revision log.

    THIS CHECK USED TO ENFORCE D107 - that the PATCH component was the
    revision - and it is the same instrument pointed at the field that now
    carries that fact. The provenance D107 existed for is kept: an archived
    copy still names the revision-log entry that explains it. What changed is
    that the number stopped being a component of a semantic version, so the
    check reads handoverRevision and the patch is free to count fixes, which
    is what ci-actions VERSIONING.md defines it as.

    Mirrors TestTime/toolboxVersion_contract_handoverRevisionMatchesTheLog,
    and DERIVES both numbers rather than holding either (obligation O20). The
    MATLAB test skips where the handover is absent, because a distribution may
    ship without it; this one runs in the development tree, where it never is,
    so between them the rule is checked exactly once wherever it can be.

    The revision log is written newest first, so the FIRST '| 1.x |' row is the
    current revision. Anchoring on it needs no sort and no maximum, and a row
    inserted in the wrong place is reported here instead of quietly becoming
    the declared provenance.
    """
    source = open(os.path.join(PACKAGE, 'toolboxVersion.m'),
                  encoding='utf-8').read()
    declared = re.search(r'handoverRevision\s*=\s*"([^"]+)"', source)
    patch = re.search(r'patchVersion\s*=\s*"([^"]+)"', source)
    if not declared:
        fail('version/revisionLiteral',
             'toolboxVersion.m exposes no handoverRevision')
        return
    if not patch:
        fail('version/patchLiteral', 'toolboxVersion.m exposes no patchVersion')
        return
    handover = os.path.join(ROOT, 'HANDOVER.md')
    if not os.path.isfile(handover):
        fail('version/handoverMissing', handover)
        return
    text = open(handover, encoding='utf-8').read()
    revision = re.search(r'^\|\s*1\.(\d+)\s*\|', text, re.MULTILINE)
    if not revision:
        fail('version/handoverRevision',
             'no parseable "| 1.x |" row in the revision log')
        return
    if declared.group(1) != revision.group(1):
        fail('version/handoverRevisionDisagrees',
             'handoverRevision %s against revision log 1.%s (D132)' % (
                 declared.group(1), revision.group(1)))

    contents = open(os.path.join(PACKAGE, 'Contents.m'), encoding='utf-8').read()
    listed = re.search(r'^%\s*Version\s+(\d+\.\d+\.\d+)', contents,
                       re.MULTILINE)
    release = re.search(r'majorMinorVersion\s*=\s*"([^"]+)"', source)
    if listed and release:
        expected = '%s.%s' % (release.group(1), patch.group(1))
        if listed.group(1) != expected:
            fail('version/contentsDisagrees',
                 'Contents.m says %s, toolboxVersion composes %s' % (
                     listed.group(1), expected))
SECTIONS = ['INPUT ARGUMENTS', 'OUTPUT ARGUMENTS', 'METHOD', 'ACCURACY',
            'ERRORS', 'REFERENCES', 'EXAMPLE', 'KEYWORDS']
# Handover section C.3 (8.0.0): two sections are optional, and every section
# that is present stands in this order. One list, read by the order check.
OPTIONAL_SECTIONS = ['OPTIONAL NAME-VALUE ARGUMENTS', 'WARNINGS']
SECTION_ORDER = ['INPUT ARGUMENTS', 'OPTIONAL NAME-VALUE ARGUMENTS',
                 'OUTPUT ARGUMENTS', 'METHOD', 'ACCURACY', 'ERRORS', 'WARNINGS',
                 'REFERENCES', 'EXAMPLE', 'KEYWORDS']

failures = []
warnings = []


def fail(what, detail):
    failures.append('%-28s %s' % (what, detail))


def warn(what, detail):
    """Report without failing. O37's ceiling is a WARNING and not a gate.

    Development runs from a phone against CI for days at a time, when the
    MATLAB MCP is by definition unavailable; a check that blocked on that
    would block the normal way of working to police the exceptional one. The
    channel is kept separate from failures so the exit code still means
    exactly one thing: something is WRONG, not something is OWED.
    """
    warnings.append('%-28s %s' % (what, detail))


def code_only(text):
    """Blank out comments and string literals, as the MATLAB scan does.

    BOTH literal kinds are blanked.  Until session S5 this handled 'char'
    only, while TestDispatch.codeOnlyLine handled 'char' AND "string" - so a
    sibling name written as a double-quoted literal was invisible to MATLAB
    and a finding here.  convertCoordinates stores its edge table that way and
    produced 26 false positives on its first audit.  A cheap audit that
    disagrees with the expensive one is worse than no audit (rev. 1.53); this
    is that lesson in the opposite direction, where the cheap one cries wolf
    and so trains the reader to skip it.
    """
    out = []
    for line in text.split('\n'):
        stripped = line
        # drop a trailing comment that is not inside a literal
        result = []
        in_char = False
        in_string = False
        k = 0
        while k < len(stripped):
            ch = stripped[k]
            if ch == '"' and not in_char:
                # a double quote is never a transpose in MATLAB
                in_string = not in_string
                result.append(' ')
            elif ch == "'" and not in_string and not in_char:
                prev = stripped[k - 1] if k else ' '
                if prev.isalnum() or prev in ").}]_'":
                    result.append(ch)      # transpose
                    k += 1
                    continue
                in_char = True
                result.append(' ')
            elif ch == "'" and in_char:
                # AN ESCAPED APOSTROPHE, '', STAYS INSIDE THE LITERAL.
                # Missing this was a defect in this stripper for its whole
                # life and it went unnoticed because the checks that used it
                # were insensitive to the difference. The delimiter check
                # added at rev. 1.181 is not: sprintf('max |R''R - I|') closed
                # the literal on the first quote of the pair, reopened it on
                # the second as a transpose, and leaked the brackets of the
                # following code into the count. Four false positives out of
                # five findings on the first run.
                if k + 1 < len(stripped) and stripped[k + 1] == "'":
                    result.append('  ')
                    k += 2
                    continue
                in_char = False
                result.append(' ')
            elif ch == '%' and not in_char and not in_string:
                break
            else:
                result.append(' ' if (in_char or in_string) else ch)
            k += 1
        out.append(''.join(result))
    return '\n'.join(out)




CATEGORIES = ('contract', 'reference', 'precision', 'vectorization',
              'diagnostics')

BLOCK_OPENER = re.compile(
    r'^(function|if|for|while|switch|try|parfor|arguments|classdef|methods|'
    r'properties|events|enumeration|spmd)\b')


def check_delimiter_balance(path, text):
    """Every ( [ { opened in a file must be closed in it.

    ADDED AT REV. 1.181, AND THE DEFECT THAT PROVOKED IT IS THE ARGUMENT FOR
    IT. A nested sprintf inside a nested call lost ONE closing parenthesis at
    TestEphemeris.m:896. MATLAB refused to parse the file, matlab.unittest
    excluded the whole class, and a run of 587 tests silently became a run of
    533. check_matlab_block_structure counts function/if/for/end and was
    fault-injection tested; it says nothing about brackets.

    THE FIRST VERSION OF THIS CHECK WAS WRONG AND PRODUCED TWELVE FALSE
    POSITIVES ON ITS FIRST RUN, which is exactly the outcome obligation O29
    predicts for an instrument written beside the change it checks. It assumed
    a logical statement ends at a line without a trailing "..." - but MATLAB
    also continues across a bare newline INSIDE an open bracket, which is how
    every multi-row array literal in this package is written. Corrected to the
    only model with no false positives: one stack for the whole file, a closer
    with nothing to close is an error, a mismatched closer is an error, and
    anything still open at end of file is an error reported AT THE LINE THAT
    OPENED IT.

    That is weaker than per-statement balance - a missing closer is caught at
    the end of the file rather than at the statement - but it is exact, and an
    exact check that fires late beats an approximate one that cries wolf and
    trains the reader to skip it (rev. 1.53).
    """
    pairs = {')': '(', ']': '[', '}': '{'}
    stack = []
    for number, line in enumerate(code_only(text).split('\n'), start=1):
        for ch in line:
            if ch in '([{':
                stack.append((ch, number))
            elif ch in pairs:
                if not stack:
                    yield ('syntax/unbalancedDelimiter',
                           '%s line %d: %s closes nothing' % (path, number, ch))
                    return
                opener, opened = stack.pop()
                if opener != pairs[ch]:
                    yield ('syntax/unbalancedDelimiter',
                           '%s line %d: %s closes the %s opened on line %d'
                           % (path, number, ch, opener, opened))
                    return
    for opener, opened in stack:
        yield ('syntax/unbalancedDelimiter',
               '%s line %d: %s is never closed' % (path, opened, opener))


def check_matlab_block_structure(path, text):
    """Balance of block keywords, and where a function is allowed to sit.

    THE CHECK THAT SHOULD HAVE EXISTED BEFORE ANY TEST METHOD WAS INSERTED BY
    STRING SURGERY. Three insertions into TestEphemeris.m added a closing 'end'
    without the opening 'methods (Test, ...)' line to match, which left two
    test methods sitting at classdef level and cascaded into fourteen unbalanced
    ends. Every existing audit category passed the file, and it was declared
    clean five revisions running, because they all read .m files as prose.
    MATLAB refused to parse it and the whole class was silently EXCLUDED from
    the suite - which is worse than a failure, because a failure is counted.

    Two properties, both mechanical:

      1. The block keywords balance, i.e. the file ends at depth zero.
      2. In a classdef, a 'function' sits at depth two - inside a methods
         block - and never at depth one.

    This is not a MATLAB parser and will not catch an expression error. It
    catches the shape of defect that string surgery produces, which is the one
    that has actually happened here.
    """
    findings = []
    depth = 0
    is_classdef = False
    for number, line in enumerate(text.splitlines(), 1):
        stripped = line.strip()
        if not stripped or stripped.startswith('%'):
            continue
        if BLOCK_OPENER.match(stripped):
            if stripped.startswith('classdef'):
                is_classdef = True
            if is_classdef and stripped.startswith('function') and depth == 1:
                findings.append((
                    'structure/looseFunction',
                    '%s:%d - function at classdef level; it belongs inside a '
                    'methods block' % (path, number)))
            depth += 1
        elif stripped == 'end':
            depth -= 1
            if depth < 0:
                findings.append((
                    'structure/unbalancedEnd',
                    '%s:%d - more ends than blocks' % (path, number)))
                return findings
    if depth != 0:
        findings.append((
            'structure/unclosedBlock',
            '%s - file ends at depth %d, not 0' % (path, depth)))
    return findings


def check_test_tags(path, text):
    """Every test method's name must agree with the tag of its block.

    The convention is <function>_<tag>_<what>, and a method whose name says
    'reference' inside a contract block is filed under the wrong category in
    every report thereafter. This has now been got wrong three times by hand
    (rev. 1.102, 1.108, 1.133), each time found after a run rather than before.
    """
    findings = []
    tag = None
    for number, line in enumerate(text.splitlines(), 1):
        # The FIRST tag is the category; a second one names a tier (D135:
        # {'reference', 'realdata'}), which moves a test, never re-files it.
        block = re.search(
            r"methods\s*\(Test,\s*TestTags\s*=\s*\{'(\w+)'(?:\s*,\s*'\w+')*\}\)",
            line)
        if block:
            tag = block.group(1)
            continue
        method = re.match(r'\s+function\s+(\w+_(\w+)_\w+)\s*\(', line)
        if method and method.group(2) in CATEGORIES and method.group(2) != tag:
            findings.append((
                'structure/tagMismatch',
                '%s:%d - %s sits in a %s block' % (
                    path, number, method.group(1), tag)))
    return findings


def check_matlab_string_syntax(path, text):
    """Syntax hazards a text audit CAN catch without a MATLAB parser.

    Rev. 1.136 shipped a hard syntax error - `\"` inside a double-quoted
    string - and every existing check passed it, because they all read .m
    files as prose. There is no MATLAB on the machine that writes this
    toolbox, so the parser that would have caught it does not exist here;
    what does exist is the knowledge that two constructs are NEVER valid.

      1. A backslash before a double quote. MATLAB escapes a double quote
         inside a double-quoted string by DOUBLING it. `\"` always ends the
         string and leaves the rest of the line as bare syntax.
    An odd-quote-count check was written alongside it and DELETED after it
    produced eight false positives on untouched files - splitting a line on
    '%' mangles any sprintf format, and a continuation carries a quote onto
    the next line. A check that cries wolf gets switched off and takes the
    precise one with it; that is the same argument D95 used to refuse a
    heuristic accuracy warning. What survives is the rule with no exceptions.

    This is not a substitute for a parser. It would have caught the defect
    that reached a user, which is the bar that matters.
    """
    findings = []
    for number, line in enumerate(text.splitlines(), 1):
        if '\\"' in line:
            findings.append(("syntax/backslash-quote",
                             f"{path}:{number} - MATLAB escapes a quote by "
                             f'doubling it, not with a backslash'))
    return findings


def check_handover_header_is_current():
    """Every vMAJOR.MINOR.PATCH the handover HEADER quotes must be current.

    Rev. 1.183's header still said "Sources are v2.1.166" seventeen revisions
    after that stopped being true, while the row directly beneath it said
    v2.1.183 - the single point of truth disagreeing with itself in its first
    screenful, which is where a cold reader starts (finding C-1 of the
    rev. 1.184 external panel review).  The header is everything before the
    '### Revision log' heading; the log itself legitimately names old
    versions, so the check stops there.  Only the full three-component form
    is compared - prose like 'v2.0' and 'rev. 1.81' is history, not a claim
    about the shipped sources.
    """
    handover = os.path.join(ROOT, 'HANDOVER.md')
    source = open(os.path.join(PACKAGE, 'toolboxVersion.m'),
                  encoding='utf-8').read()
    patch = re.search(r'patchVersion\s*=\s*"([^"]+)"', source)
    release = re.search(r'majorMinorVersion\s*=\s*"([^"]+)"', source)
    if not (patch and release and os.path.isfile(handover)):
        return
    current = '%s.%s' % (release.group(1), patch.group(1))
    header = open(handover, encoding='utf-8').read().split('### Revision log')[0]
    for quoted in sorted(set(re.findall(r'v(\d+\.\d+\.\d+)', header))):
        if quoted != current:
            fail('version/headerIsStale',
                 'the handover header says v%s against sources v%s' % (
                     quoted, current))


def check_reference_page_indexes_contents():
    """The generated function reference must index every Contents.m entry.

    The shipped page at rev. 1.183 was missing all twenty Part-H functions
    and named a generator that no longer exists: a stale generated artefact
    is indistinguishable from a fresh one (rev. 1.174's lesson, met again in
    the doc chain).  buildDocumentation now performs the same comparison at
    build time and rebuilds on a disagreement whatever the timestamps say;
    this is the second instrument, derived from the same two authorities
    rather than holding a copy of either (O20).  Anchors follow
    buildDocumentation/localAnchor: lowercase, non-alphanumerics collapsed.
    """
    page = os.path.join(ROOT, 'html', 'referenceSystem_functionReference.html')
    if not os.path.isfile(page):
        fail('doc/referencePageMissing', page)
        return
    html = open(page, encoding='utf-8').read()
    indexed = set(re.findall(r'<li><a href="#([a-z0-9\-]+)">', html))
    contents = open(os.path.join(PACKAGE, 'Contents.m'), encoding='utf-8').read()
    listed = set()
    for line in contents.split('\n'):
        m = re.match(r'^%\s{3}(\w+)\s+-\s', line)
        if m:
            listed.add(re.sub(r'[^A-Za-z0-9]+', '-', m.group(1)).lower())
    for name in sorted(listed - indexed):
        fail('doc/referencePageMissesFunction', name)
    for name in sorted(indexed - listed):
        fail('doc/referencePageIndexesGhost', name)


def check_generated_docs_carry_the_current_version():
    """The two GENERATED doc artefacts must stamp the current version.

    Both derive it - buildDocumentation reads toolboxVersion for the page
    footer (D38), buildReferenceManual.py parses the same file - so a stamp
    that disagrees means the artefact was not rebuilt after the sources moved,
    which is rev. 1.184 finding C-2 recurring one layer out.  Run 79 shipped
    with the page at v2.1.184 and the manual at v2.1.183 against sources at
    v2.1.185: the CONTENT gate added at rev. 1.184 compares index anchors and
    a version bump changes none of them, and a zip's timestamps cannot be
    trusted, so both gates passed a stale stamp.

    ONLY THE GENERATED PAIR IS CHECKED, AND ONLY THEIR OWN STAMP.  The
    hand-written pages mention old versions LEGITIMATELY - cApi.html says the
    six-channel interpolant format was written 'up to v2.1.178' and that zero
    still means six for code predating v2.1.179 - and those are statements of
    history, not claims to be current.  A blanket sweep of doc/ would rewrite
    them and destroy the ABI record: this is the rev. 1.121 rule that a
    substitution which must spare some occurrences names its targets rather
    than protecting its exceptions.
    """
    source = open(os.path.join(PACKAGE, 'toolboxVersion.m'),
                  encoding='utf-8').read()
    patch = re.search(r'patchVersion\s*=\s*"([^"]+)"', source)
    release = re.search(r'majorMinorVersion\s*=\s*"([^"]+)"', source)
    if not (patch and release):
        return
    current = '%s.%s' % (release.group(1), patch.group(1))

    page = os.path.join(ROOT, 'html', 'referenceSystem_functionReference.html')
    if os.path.isfile(page):
        stamp = re.search(r'class="foot">referenceSystem v(\d+\.\d+\.\d+)',
                          open(page, encoding='utf-8').read())
        if not stamp:
            fail('doc/pageStampMissing',
                 'the function reference carries no footer version stamp')
        elif stamp.group(1) != current:
            fail('doc/pageStampIsStale',
                 'the function reference says v%s against sources v%s; '
                 'rebuild it with buildDocumentation' % (stamp.group(1),
                                                         current))

    manual = os.path.join(ROOT, 'docs', 'referenceSystem_manual.pdf')
    if os.path.isfile(manual):
        # The PDF's text is compressed, so the stamp is read from the raw
        # bytes; reportlab writes it uncompressed in the title string.
        raw = open(manual, 'rb').read()
        # THE PATTERN IS DERIVED FROM toolboxVersion, NOT WRITTEN HERE.  It
        # read rb'2\.1\.\d+' until rev. 1.245, which was a second copy of
        # majorMinorVersion in a file whose whole job is to catch second
        # copies.  The copy was not merely untidy: the first MINOR bump
        # moves the sources to 2.2.x, a correctly rebuilt manual then
        # contains no 2.1.x at all, `found` comes back empty, and the guard
        # below passes it in silence - a gate that stops gating at the exact
        # release it exists for.  Measured on the 2.2.244 rebuild: the only
        # triple in the file is 2.2.244.
        pattern = re.escape(release.group(1)).encode() + rb'\.\d+'
        found = set(m.decode() for m in re.findall(pattern, raw))
        if not found:
            fail('doc/manualStampMissing',
                 'the manual carries no v%s.* version stamp; rebuild it '
                 'with tools/buildReferenceManual.py' % release.group(1))
        elif current not in found:
            fail('doc/manualStampIsStale',
                 'the manual says v%s against sources v%s; rebuild it with '
                 'tools/buildReferenceManual.py' % (sorted(found)[0], current))

        # THE REVISION IS CHECKED SEPARATELY BECAUSE D132 SEPARATED THEM.
        # Until 2.3.0 the patch component WAS the handover revision, so the
        # version stamp above caught a stale manual on every revision - the
        # two numbers moved together.  They no longer do: a revision that
        # records a run leaves the version alone, and the manual's front
        # matter would then print a revision the sources had left behind with
        # nothing to say so.  Rev. 1.247 found that by hand and could not
        # close it, because the front-matter table is page content and no
        # reader of the raw bytes can reach it.  buildReferenceManual.py now
        # writes the revision into the PDF SUBJECT, beside the version in the
        # title, which is the only reason this check can exist at all.
        declared = re.search(r'handoverRevision\s*=\s*"([^"]+)"', source)
        if declared:
            stamped = re.search(rb'handover revision 1\.(\d+)', raw)
            if not stamped:
                fail('doc/manualRevisionMissing',
                     'the manual carries no handover-revision stamp; rebuild '
                     'it with tools/buildReferenceManual.py')
            elif stamped.group(1).decode() != declared.group(1):
                fail('doc/manualRevisionIsStale',
                     'the manual says handover revision 1.%s against sources '
                     'at 1.%s; rebuild it with tools/buildReferenceManual.py'
                     % (stamped.group(1).decode(), declared.group(1)))


def check_closed_register_items_are_not_called_open():
    """No item the H.11 register records as CLOSED may be named in the header.

    Revs. 1.184, 1.185 and 1.186 each described B4 and B5 as the two remaining
    open items.  Both had been closed for five runs - B5 at run 73, B4 at run
    74 - and the register table said so plainly.  What those revisions read
    instead was the prose list further down, which had never been updated, and
    the claim was then copied forward from one header into the next.  THE
    DOCUMENT CONTAINED BOTH ANSWERS AND NOBODY COMPARED THEM: exactly the
    failure the header check was written for one revision earlier, one section
    lower down.

    The rule is narrow on purpose.  The header is a CURRENT-STATUS surface, so
    a closed identifier has no business appearing there at all - the same line
    the version stamps settled on at rev. 1.186, where history belongs in the
    log entry and the header carries only what is true now.  The revision log
    is exempt because it is history by definition; §H.11 itself is exempt
    because that is where the closures are recorded.
    """
    handover = os.path.join(ROOT, 'HANDOVER.md')
    if not os.path.isfile(handover):
        return
    text = open(handover, encoding='utf-8').read()

    # Register rows look like: | **B4** | <item> | <disposition> |
    closed = []
    for row in re.finditer(r'^\|\s*\*\*([AB]\d+)\*\*\s*\|(.*)$', text, re.M):
        if re.search(r'\b(CLOSED|DELIVERED)\b', row.group(2)):
            closed.append(row.group(1))
    if not closed:
        return

    header = text.split('### Revision log')[0]
    for name in sorted(set(closed)):
        if re.search(r'\b%s\b' % name, header):
            fail('handover/closedItemCalledOpen',
                 '%s is CLOSED in the H.11 register but is named in the '
                 'header' % name)


def check_no_handover_date_is_in_the_future():
    """No DATED FIELD may post-date the header's own 'Last revised' date.

    Rev. 1.184 found the log dates of revs. 1.143-1.183 running to 2026-08-19
    against a wall clock of 2026-07-30 and recorded the anomaly rather than
    guessing at a repair; rev. 1.185 found the same wrong date inside
    toolboxVersion.buildDate.  Matthias adjudicated at rev. 1.188: the wall
    clock is the truth, so every impossible field was clamped to it.  A log
    entry cannot post-date the revision that contains it, and that is the
    invariant checked here - self-contained, needing no notion of 'today'.

    FIELDS ONLY, NEVER PROSE.  The document legitimately states dates beyond
    its own: the leap-second table is valid through 2028-12-31 and every
    epoch from 2029-01-01 raises the dubious-year warning, and several log
    entries QUOTE an old report header verbatim, wrong date and all.  Those
    are facts and history; rewriting them would destroy the record, which is
    the trap the doc-stamp check avoided at rev. 1.186 and the same rule
    applies here: name the fields, do not sweep the text.
    """
    handover = os.path.join(ROOT, 'HANDOVER.md')
    if not os.path.isfile(handover):
        return
    text = open(handover, encoding='utf-8').read()

    revised = re.search(r'^\| Last revised \| (\d{4}-\d{2}-\d{2})', text, re.M)
    if not revised:
        fail('handover/noLastRevisedDate',
             'the header carries no parseable "Last revised" date')
        return
    latest = revised.group(1)

    for row in re.finditer(r'^\| (1\.\d+) \| (\d{4}-\d{2}-\d{2}) \|', text,
                           re.M):
        if row.group(2) > latest:
            fail('handover/futureDate',
                 'revision %s is dated %s, after the document was last '
                 'revised (%s)' % (row.group(1), row.group(2), latest))

    for row in re.finditer(r'^\| (P\d+\w*) \|(.*)$', text, re.M):
        for cell in row.group(2).split('|'):
            if re.fullmatch(r'\s*\d{4}-\d{2}-\d{2}\s*', cell) and \
                    cell.strip() > latest:
                fail('handover/futureDate',
                     'status board row %s is dated %s, after %s' % (
                         row.group(1), cell.strip(), latest))


def check_licence_is_present_and_derives_its_author():
    """LICENSE and THIRD_PARTY_NOTICES.md exist, and the holder is the author.

    A copyright line is a fourth place the author's name could drift from
    `toolboxVersion.toolboxAuthor`, after the two help-block tags and the
    generated documentation - and unlike those it is a legal statement, so it
    is the one worst suited to being retyped.  The name is DERIVED here from
    the same literal every other consumer derives it from (O20).

    The scope sentence is checked too, not only the file's presence: this
    tree ships SOFA and the transcribed IERS Conventions routines under their
    own terms, and an MIT file that did not say so would purport to relicense
    them.  That is the failure this check exists to catch, not a missing file.
    """
    source = open(os.path.join(PACKAGE, 'toolboxVersion.m'),
                  encoding='utf-8').read()
    author = re.search(r'toolboxAuthor\s*=\s*"([^"]+)"', source)
    if not author:
        fail('licence/noAuthorAuthority',
             'toolboxVersion.m exposes no toolboxAuthor to derive from')
        return

    licence = os.path.join(ROOT, 'LICENSE')
    if not os.path.isfile(licence):
        fail('licence/missing', 'LICENSE is absent')
        return
    text = open(licence, encoding='utf-8').read()

    if not re.search(r'Copyright \(c\) \d{4} %s' % re.escape(author.group(1)),
                     text):
        fail('licence/holderIsNotTheAuthor',
             'LICENSE does not name %s as the copyright holder' %
             author.group(1))
    if 'Permission is hereby granted, free of charge' not in text:
        fail('licence/notMit', 'LICENSE does not carry the MIT grant')

    notices = os.path.join(ROOT, 'THIRD_PARTY_NOTICES.md')
    if not os.path.isfile(notices):
        fail('licence/noThirdPartyNotices', 'THIRD_PARTY_NOTICES.md is absent')
        return
    if 'THIRD_PARTY_NOTICES.md' not in text:
        fail('licence/scopeNotStated',
             'LICENSE does not point at THIRD_PARTY_NOTICES.md, so its scope '
             'is unbounded and appears to cover mex/sofa and mex/iers')
    for vendored in ('mex/sofa', 'mex/iers'):
        if os.path.isdir(os.path.join(ROOT, vendored)) and \
                vendored not in open(notices, encoding='utf-8').read():
            fail('licence/vendoredNotNoticed',
                 '%s ships but is not listed in THIRD_PARTY_NOTICES.md' %
                 vendored)


def check_build_date_agrees_with_contents():
    """toolboxVersion.buildDate and the Contents.m version line are one date.

    Rev. 1.200 moved the Contents.m line to 31-Jul-2026 and left buildDate at
    2026-07-30, and no test noticed: the version test compares the NUMBER and
    not the date.  Two copies of one fact, drifting - and this exact field had
    already drifted once before, sitting at 2026-08-19 until rev. 1.185 caught
    it in a report header.  A second occurrence in fifteen revisions is what
    makes it worth an instrument rather than a resolution.
    """
    source = open(os.path.join(PACKAGE, 'toolboxVersion.m'),
                  encoding='utf-8').read()
    built = re.search(r'buildDate\s*=\s*"(\d{4})-(\d{2})-(\d{2})"', source)
    contents = open(os.path.join(PACKAGE, 'Contents.m'), encoding='utf-8').read()
    listed = re.search(r'^%\s*Version\s+\S+\s+(\d{2})-(\w{3})-(\d{4})',
                       contents, re.M)
    if not (built and listed):
        return
    month = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
             'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
    listedIso = '%s-%02d-%s' % (listed.group(3),
                                month.index(listed.group(2)) + 1,
                                listed.group(1))
    builtIso = '-'.join(built.groups())
    if listedIso != builtIso:
        fail('version/buildDateDisagrees',
             'toolboxVersion.buildDate is %s and Contents.m says %s' % (
                 builtIso, listedIso))


def _versionTuple(text):
    return tuple(int(part) for part in text.split('.'))


def check_pull_request_bumps_the_version():
    """A pull request must raise the version above every release before it.

    WHY: release.yml tags what Contents.m states on merge, and a merge that
    leaves Contents.m alone releases nothing. PR #36 fixed the gate and
    shipped no version, so toolboxInstaller's release channel kept v2.3.0 and
    its broken gate - with nothing anywhere to say a release had been
    skipped. The bump belongs INSIDE the pull request that earns it (ci-actions
    VERSIONING.md, mode: file, as lsqvce, geoMap and shAnalysis do it), and
    this is the instrument that makes it a rule rather than a habit.

    WHAT IS COMPARED: the Contents.m version of the tree under audit against
    (a) the newest vX.Y.Z tag and (b) the Contents.m version of the base
    branch, and it must be STRICTLY greater than both. (b) is not redundant:
    a release job that failed leaves the base ahead of the newest tag, and a
    pull request that matched the tag would then re-release nothing. Which
    field rises is the author's call under the owner's ruling of 2026-09-21
    (MAJOR breaks a caller, MINOR adds, PATCH fixes); this only refuses no
    rise at all. The rest of the chain (toolboxVersion, the handover header,
    the generated page and the manual) is held to Contents.m by the checks
    above, so a bump made in one place only still fails, there.

    WHERE IT RUNS: only in a pull_request run of CI, where GITHUB_EVENT_NAME
    says so and the checkout is the merge preview, whose FIRST parent is the
    base tip. A local run has no merge preview and may have no tags, so it is
    skipped there and says so; it is a gate on merging, not on editing.
    """
    if os.environ.get('GITHUB_EVENT_NAME') != 'pull_request':
        print('version bump: not a pull_request run, not checked')
        return
    contentsPath = '+referenceSystem/Contents.m'
    pattern = r'^%\s*Version\s+(\d+\.\d+\.\d+)'

    def git(*args):
        return subprocess.run(['git', '-C', ROOT] + list(args),
                              capture_output=True, text=True)

    here = re.search(pattern, open(os.path.join(ROOT, contentsPath),
                                   encoding='utf-8').read(), re.M)
    if not here:
        fail('version/bumpUnreadable', 'Contents.m states no version')
        return
    current = here.group(1)

    listed = git('tag', '--list', 'v*')
    tags = [t[1:] for t in listed.stdout.split()
            if re.fullmatch(r'v\d+\.\d+\.\d+', t)]
    if listed.returncode != 0 or not tags:
        # No tags means a shallow or tagless checkout, not a first release:
        # this repository has carried tags since v2.0. Silence here would
        # pass every pull request, so it is a finding.
        fail('version/bumpNoTags',
             'no vX.Y.Z tag is visible; the audit job needs fetch-depth: 0')
        return
    newestTag = max(tags, key=_versionTuple)

    base = git('show', 'HEAD^1:' + contentsPath)
    baseVersion = re.search(pattern, base.stdout, re.M)         if base.returncode == 0 else None
    if not baseVersion:
        fail('version/bumpNoBase',
             'the base branch Contents.m could not be read from HEAD^1')
        return

    floor = max(newestTag, baseVersion.group(1), key=_versionTuple)
    if _versionTuple(current) <= _versionTuple(floor):
        fail('version/notBumped',
             'Contents.m says %s; a pull request must raise it above %s '
             '(newest tag v%s, base %s)' % (current, floor, newestTag,
                                            baseVersion.group(1)))
    else:
        print('version bump: %s above newest tag v%s and base %s'
              % (current, newestTag, baseVersion.group(1)))


def check_reference_page_bodies_match_the_help(files):
    """The RENDERED help must equal the help it was rendered from.

    Rev. 1.207 found the shipped function reference carrying `toolboxVersion`
    help text from twenty-one revisions earlier, behind a footer stamp that was
    correct.  Every existing doc gate passed it: `doc/pageStampIsStale` compares
    the STAMP, and the rev. 1.184 checks compare the INDEX - which function
    names appear, and whether any is a ghost.  Nothing compared the BODIES, so a
    help block could change and the page keep the old text indefinitely.

    THIS DOES NOT RE-IMPLEMENT THE GENERATOR, WHICH WOULD BE A SECOND
    AUTHORITY.  It reads what the page actually rendered - each `<h4>SECTION`
    followed by its `<pre>` - and asks whether that text is still what the
    source says.  A section the generator deliberately does not render is
    therefore out of scope here and stays the business of the index checks;
    what is asserted is that nothing RENDERED has gone stale.

    THE COMPARISON IS EXACT, AND THE SECTIONS ARE CUT BY THE GENERATOR'S OWN
    RULES (rev. 1.228).  Until then the check had three blind spots, each found
    by walking into it rather than by the check.  It collapsed whitespace,
    so a page that was word-accurate and byte-wrong passed (rev. 1.216).  It
    never compared SYNTAX, because its own parser named no section before the
    first heading, while the generator renders that paragraph as SYNTAX (rev.
    1.219).  And its rendered-side heading pattern had no hyphen, so OPTIONAL
    NAME-VALUE ARGUMENTS was compared for no function at all (rev. 1.219) -
    the lesson below had been applied to one of its two patterns.  What is
    mirrored is the TEXT EXTRACTION only, three rules read from
    buildDocumentation's localHelpBlock, localSplitSections and
    localSectionBody, not the HTML it builds.  Each rule is named where it is
    used, so a change there has one place to be matched here.

    THE HEADING PATTERN ADMITS A HYPHEN, AND THAT WAS NOT THE FIRST GUESS.
    Written as [A-Z ]+ it silently failed to recognise OPTIONAL NAME-VALUE
    ARGUMENTS as a heading, so its body was appended to INPUT ARGUMENTS and 68
    functions were reported stale when nothing was.  An instrument firing on
    most of the tree is more likely broken than the tree is; the vocabulary was
    then read off BOTH sides - nine mandatory sections, plus OPTIONAL
    NAME-VALUE ARGUMENTS and WARNINGS - instead of being guessed a second time.
    """
    page = os.path.join(ROOT, 'html', 'referenceSystem_functionReference.html')
    if not os.path.isfile(page):
        return
    html = open(page, encoding='utf-8').read()

    def unescape(text):
        # buildDocumentation/localEscape escapes exactly & < >, ampersand first.
        return text.replace('&lt;', '<').replace('&gt;', '>').replace('&amp;', '&')

    rendered = {}
    for block in re.finditer(r'<div class="fcn" id="([^"]+)">(.*?)(?=<div class="fcn"|\Z)',
                             html, re.S):
        sections = {}
        for section in re.finditer(r'<h4>([A-Z][A-Z \-]*)</h4>\n<pre>(.*?)</pre>',
                                   block.group(2), re.S):
            sections[section.group(1)] = unescape(section.group(2))
        rendered[block.group(1)] = sections

    for filename in files:
        if filename == 'Contents.m':
            continue
        name = filename[:-2]
        sections = rendered.get(name.lower())
        if not sections:
            continue
        text = open(os.path.join(PACKAGE, filename), encoding='utf-8').read()
        source = _help_sections(text)
        for section, shown in sections.items():
            if source.get(section) != shown:
                fail('doc/referencePageBodyIsStale',
                     '%s section %s in the function reference no longer matches '
                     'the help block; rebuild with buildDocumentation' % (
                         name, section))


def check_raised_identifiers_are_documented(filename, text):
    """Every identifier a file raises is in that file's own ERRORS or WARNINGS.

    The check above collected raised and documented identifiers and compared
    only their shape and owner, so an error raised and never listed passed:
    rotationItrsToGcrs raised cipModelMismatch for months with no line in its
    ERRORS block, and runTestSuite listed its error cannotWriteReport under a
    WARNINGS paragraph dropped into the middle of ERRORS. A caller catching
    errors by the documented list misses both. The sections are cut exactly as
    buildDocumentation cuts them, so what is checked is what the reference page
    shows. Identifiers built with sprintf are not literals and are not seen.
    """
    sections = _help_sections(text)
    # Comment lines out, literals kept: the identifier IS a literal.
    code = '\n'.join(line for line in text.split('\n')
                     if not line.strip().startswith('%'))
    for kind, section in (('error', 'ERRORS'), ('warning', 'WARNINGS')):
        listed = sections.get(section, '')
        pattern = r"\b%s\(\s*'(referenceSystem:[A-Za-z0-9_:]+)'" % kind
        for identifier in sorted(set(re.findall(pattern, code))):
            if not re.search(re.escape(identifier) + r'(?![A-Za-z0-9_])', listed):
                fail('%sId/undocumented' % kind,
                     '%s raises %s, which its %s block does not list' % (
                         filename, identifier, section))


REVISION_REFERENCE = re.compile(
    r'\b[Rr][Ee][Vv](?:ISION|ision)?[Ss]?\.?\s+\d+\.\d+')


def check_help_carries_no_revision_history(filename, text):
    """A help block states what the function does now, not how it got there.

    Decision D131. Help blocks had accumulated revision narratives - "until
    rev. 1.235 ...", "revision 1.52 recorded ..." - thirty-two of them in
    twenty-one files, which made the primary document a changelog, drifted
    from the code (carryEpoch said the registry's flag was false for GLONASS
    while timeScale set it true) and duplicated the handover's revision log,
    which is where history belongs. Code comments may keep it; the help block,
    which the reference page and the manual are generated from, may not.
    """
    started = False
    for k, raw in enumerate(text.replace('\r\n', '\n').split('\n')):
        line = raw.strip()
        if not started:
            started = line.startswith('%') and k > 0
            if not started:
                continue
        if not line.startswith('%'):
            break
        if REVISION_REFERENCE.search(line):
            fail('help/revisionHistory', '%s:%d %s' % (filename, k + 1, line[:80]))


def _help_sections(text):
    """Help sections exactly as buildDocumentation cuts them."""
    # localHelpBlock: the contiguous comment block after the function line,
    # each line stripped on the right and its leading "%" and ONE space removed.
    block = []
    started = False
    for k, raw in enumerate(text.replace('\r\n', '\n').split('\n')):
        line = raw.rstrip()
        if not started:
            started = line.strip().startswith('%') and k > 0
            if not started:
                continue
        if not line.strip().startswith('%'):
            break
        block.append(re.sub(r'^\s*%\s?', '', line))
    # localSplitSections: after the H1 line, text before the first heading is
    # SYNTAX; a heading is a whole line of capitals, spaces and hyphens; a
    # "See also" line while still in SYNTAX ends the parse.
    sections = {}
    current = 'SYNTAX'
    body = []
    for line in block[1:]:
        if re.fullmatch(r'[A-Z][A-Z \-]+', line):
            sections.setdefault(current, '\n'.join(body))
            current = line
            body = []
            continue
        if current == 'SYNTAX' and line.strip().startswith('See also'):
            break
        body.append(line)
    sections.setdefault(current, '\n'.join(body))
    # localSectionBody: the body is stripped at both ends.
    return {name: value.strip() for name, value in sections.items()}


def _balanced_arguments(body, open_index):
    """The text between a '(' and its match, quotes respected."""
    depth = 0
    i = open_index
    while i < len(body):
        c = body[i]
        if c == '"':
            i += 1
            while i < len(body) and body[i] != '"':
                i += 1
        elif c == '(':
            depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0:
                return body[open_index + 1:i]
        i += 1
    return None


def _split_arguments(text):
    """Top-level commas only, continuations and comment lines removed."""
    kept = []
    for line in text.split('\n'):
        stripped = line.strip()
        if stripped.startswith('%'):
            continue
        kept.append(line.replace('...', ' '))
    text = ' '.join(kept)
    parts, depth, current = [], 0, ''
    i = 0
    while i < len(text):
        c = text[i]
        if c == '"':
            current += c
            i += 1
            while i < len(text) and text[i] != '"':
                current += text[i]
                i += 1
            current += '"'
        elif c in '([{':
            depth += 1
            current += c
        elif c in ')]}':
            depth -= 1
            current += c
        elif c == ',' and depth == 0:
            parts.append(current.strip())
            current = ''
        else:
            current += c
        i += 1
    parts.append(current.strip())
    return parts


BENCHMARK_CALLS = {'benchmarkRecord': 3, 'verifiedBenchmark': 4}


def _benchmark_call_sites(body):
    """Every (label, target) a test file asserts, targets resolved."""
    found = []
    for name, index in BENCHMARK_CALLS.items():
        for call in re.finditer(r'\b' + name + r'\(', body):
            opening = call.end() - 1
            inner = _balanced_arguments(body, opening)
            if inner is None:
                continue
            args = _split_arguments(inner)
            if len(args) <= index:
                continue
            label = args[index - 3]
            if not (label.startswith('"') and label.endswith('"')):
                continue
            found.append((label[1:-1], args[index], opening, body))
    resolved = []
    for label, token, opening, text in found:
        try:
            resolved.append((label, float(token)))
            continue
        except ValueError:
            pass
        if not re.match(r'^[A-Za-z]\w*$', token):
            yield_fail = 'perf/targetNotALiteral'
            fail(yield_fail, '%s carries the expression %s' % (label, token))
            continue
        assignment = None
        for hit in re.finditer(r'\b' + token + r'\s*=\s*([0-9.eE+-]+)\s*;',
                               text[:opening]):
            assignment = hit.group(1)
        if assignment is None:
            fail('perf/targetUnresolved',
                 '%s reads %s and no assignment of it was found' % (label, token))
            continue
        resolved.append((label, float(assignment)))
    return resolved


def check_benchmark_targets_match_section_b7():
    """Section G.2a: every B.7 target equals the target its test asserts.

    THIS CHECK WAS A MANUAL ROW OF THE G.2a TABLE FROM REV. 1.81 TO REV.
    1.250, and it was added because the table published 80 us for the N=1
    rotation while the test asserted 5 ms - a 62x disagreement that stood
    from rev. 1.0 and that nothing looked for, because the audit checked
    signatures and names and never numbers. A row of a table that a human
    is supposed to re-run is not an instrument; rev. 1.250 moved every
    target in the suite at once, which is exactly the pass where a manual
    comparison of twenty-seven rows silently goes stale.

    IT DERIVES BOTH SIDES AND HOLDS NEITHER (obligation O20). The published
    target is parsed out of section B.7 and the asserted one out of the test
    that measures it, so this file cannot be the thing that is right while
    the suite is wrong - the failure shape rev. 1.53, rev. 1.77 and rev.
    1.81 each found in a Python mirror.

    TestPerformance.m IS EXCLUDED ON PURPOSE. It owns the record FORMAT and
    its contract tests build rows with invented numbers - benchmarkRecord
    ("convertItrf", 1000000, 0.412, 0.5) is a format fixture, not a target.
    The measuring test owns its numbers; this class owns their format.
    """
    handover = os.path.join(ROOT, 'HANDOVER.md')
    if not os.path.isfile(handover):
        fail('perf/handoverMissing', handover)
        return
    text = open(handover, encoding='utf-8').read()
    start = text.find('| Report row | N | Slowest median [s] |')
    if start < 0:
        fail('perf/sectionB7TableMissing',
             'section B.7 carries no "Report row" benchmark table')
        return
    end = text.find('\n\n', start)
    published = {}
    for line in text[start:end].split('\n'):
        row = re.match(r'^\|\s*`([^`]+)`\s*\|[^|]*\|[^|]*\|\s*\*\*([0-9.eE+-]+)\*\*\s*\|',
                       line)
        if row:
            published[row.group(1)] = float(row.group(2))
    if not published:
        fail('perf/sectionB7Unparseable',
             'the section B.7 benchmark table parsed to no rows')
        return

    asserted = {}
    testdir = os.path.join(ROOT, 'tests')
    for leaf in sorted(os.listdir(testdir)):
        if not leaf.endswith('.m') or leaf == 'TestPerformance.m':
            continue
        body = open(os.path.join(testdir, leaf), encoding='utf-8').read()
        for label, target in _benchmark_call_sites(body):
            if label in asserted and asserted[label][1] != target:
                fail('perf/benchmarkTargetAmbiguous',
                     '%s is asserted as %g in %s and %g in %s' % (
                         label, asserted[label][1], asserted[label][0],
                         target, leaf))
            asserted[label] = (leaf, target)

    for label in sorted(published):
        if label not in asserted:
            fail('perf/benchmarkRowUnmeasured',
                 'section B.7 publishes %s and no test asserts it' % label)
        elif asserted[label][1] != published[label]:
            fail('perf/benchmarkTargetDisagrees',
                 '%s: section B.7 says %g, %s asserts %g' % (
                     label, published[label], asserted[label][0],
                     asserted[label][1]))
    for label in sorted(asserted):
        if label not in published:
            fail('perf/benchmarkRowUnpublished',
                 '%s is measured by %s and section B.7 does not publish it' % (
                     label, asserted[label][0]))


def check_no_unexpected_file_at_the_root():
    """The distribution root holds a known set of files and nothing else.

    Rev. 1.211: a scratch pull-request payload written by a session's container
    was swept in by `git add -A`, committed, reviewed, merged, and sat on main
    through two runs.  Nothing objected, because every existing structural
    check looks INSIDE something - the package against Contents.m, the doc
    folder against the generators, the test folder against the runner - and the
    root itself was the one place with no inventory.

    An allow-list rather than a pattern: a pattern describes the strays you
    have already met, and the next one will be shaped differently.  A new file
    at the root is a deliberate act, so adding it here costs one line and says
    who meant it.
    """
    allowed = {
        '.gitignore', '.gitattributes', 'LICENSE', 'README.md',
        'THIRD_PARTY_NOTICES.md', 'HANDOVER.md', 'CHANGELOG.md', 'CLAUDE.md',
        'runTest_referenceSystem.m', 'setup_referenceSystem.m',
        'info.xml', 'codeAnalyzerConfiguration.json',
    }
    for leaf in sorted(os.listdir(ROOT)):
        full = os.path.join(ROOT, leaf)
        if os.path.isdir(full) or leaf.startswith('.git'):
            continue
        if leaf not in allowed:
            fail('structure/unexpectedRootFile',
                 '%s is at the distribution root and is not in the allow-list '
                 'in auditPackage.py. Add it there deliberately, or move it '
                 'out of the tree.' % leaf)


def check_unrun_revisions_against_the_o37_ceiling():
    """Count OPEN O2 debt against the ceiling and warn past it.

    O37 lets a CI-green change merge while the MATLAB MCP is unavailable and
    turns the unrun MATLAB tier into a recorded debt.  A debt nobody rereads is
    the failure mode that exception creates, so the document counts its own.

    REV. 1.209: THIS CHECK USED TO PATTERN-MATCH ENGLISH AND WAS SILENTLY
    WRONG.  It scanned revision rows for the phrases "NOT RUN" or "O2 is open"
    and counted them as debt.  Three ways that failed at once, all live in the
    tree when the defect was found:

      * rev. 1.208 matched on "NOT RUN AND NOTHING TO RUN", which means the
        OPPOSITE of a debt;
      * rev. 1.207 matched on "sixteen planted NOT RUN rows" - the check
        matching prose describing its own fault injection;
      * rev. 1.205 matched a real debt that run 99 had already discharged,
        because the log is HISTORY and this check was reading it as STATE.

    It read 4 against a true debt of 0 and did not fire, because 4 < 15.  The
    fault injection proved it FIRES; it did not prove it fires on the RIGHT
    THING.  Had the ceiling been the 3 originally proposed, it would have fired
    falsely on the revision that introduced it.

    THE REPAIR IS TO STOP PARSING PROSE FOR A FACT.  A revision that carries
    unrun MATLAB debt opens its Change cell with the literal token
    "[O2-OPEN]"; a revision that discharges opens with
    "[O2-DISCHARGED 1.a-1.b]".  The token is required AT THE START of the cell,
    so prose mentioning it - this docstring, or a revision entry explaining the
    convention - cannot be mistaken for it.  Counting stops at the most recent
    discharge, because everything at or below it is settled.
    """
    ceiling = 15
    handover = os.path.join(ROOT, 'HANDOVER.md')
    if not os.path.isfile(handover):
        return
    text = open(handover, encoding='utf-8').read()
    rows = re.findall(r'^\| (1\.\d+) \| [^|]*\| (.*)$', text, re.M)

    unrun = []
    for revision, body in rows:
        cell = body.strip()
        if cell.startswith('[O2-DISCHARGED'):
            break
        if cell.startswith('[O2-OPEN]'):
            unrun.append(revision)

    if len(unrun) > ceiling:
        warn('o37/unrunCeiling',
             '%d revisions carry open O2 debt (ceiling %d): %s. Run the suite '
             'and discharge by opening the next row with [O2-DISCHARGED a-b].'
             % (len(unrun), ceiling, ', '.join(unrun)))


NETWORK_CALL = re.compile(
    r'\b(websave|webread|webwrite|urlread|urlwrite)\s*\(|\bmatlab\.net\.http\b|'
    r'\bftp\s*\(')
WORKFLOW_NETWORK = re.compile(
    r'\b(curl|wget|Invoke-WebRequest|Invoke-RestMethod|Start-BitsTransfer)\b|'
    r'\b(websave|webread|urlread|urlwrite)\s*\(')
NETWORK_ALLOWED = {os.path.join('+referenceSystem', 'downloadData.m')}


def check_no_network_outside_download_data(root=None):
    """D1 and D11 of the organisation's plan of 2026-11-29 (here D135).

    Shipped MATLAB code may CALL the network in exactly one file,
    +referenceSystem/downloadData.m: no setup, no other package function, no
    test and no helper.  Calls are found in code with comments and literals
    blanked (code_only), so a help text that names websave is no finding and a
    call hidden after a string is.  The workflows are scanned too, whole,
    because a download step in CI is the same fetch by another route.
    Returns the findings, so a scratch tree with an injected call can be
    shown to fire it (`python auditPackage.py --selftest-network`).
    """
    root = ROOT if root is None else root
    findings = []
    for folder, dirs, tree in os.walk(root):
        dirs[:] = [d for d in dirs if d not in ('.git', '__pycache__')]
        relative_folder = os.path.relpath(folder, root)
        for leaf in sorted(tree):
            relative = os.path.normpath(os.path.join(relative_folder, leaf))
            full = os.path.join(folder, leaf)
            if leaf.endswith('.m'):
                if relative in NETWORK_ALLOWED:
                    continue
                text = code_only(open(full, encoding='utf-8').read())
                pattern = NETWORK_CALL
            elif leaf.endswith(('.yml', '.yaml')) and '.github' in relative:
                text = open(full, encoding='utf-8').read()
                pattern = WORKFLOW_NETWORK
            else:
                continue
            for number, line in enumerate(text.split('\n'), 1):
                if pattern.search(line):
                    findings.append(('network/callOutsideDownloadData',
                                     '%s:%d - %s' % (relative, number,
                                                     line.strip()[:80])))
    return findings


def selftest_network():
    """Fault injection for the network check: silent on a clean scratch
    tree, firing on each kind of defect it claims to catch."""
    import tempfile
    with tempfile.TemporaryDirectory() as scratch:
        package = os.path.join(scratch, '+referenceSystem')
        os.makedirs(package)
        os.makedirs(os.path.join(scratch, '.github', 'workflows'))
        allowed = os.path.join(package, 'downloadData.m')
        open(allowed, 'w').write("function f\n    websave('a', 'b');\nend\n")
        other = os.path.join(scratch, 'other.m')
        open(other, 'w').write("function g\n% websave(x) in a comment\n"
                               "s = \"webread(u)\";\nend\n")
        assert check_no_network_outside_download_data(scratch) == [], \
            'the clean tree must be silent'
        cases = ["x = webread (u);", "websave(f, u);", "r = matlab.net.http.RequestMessage;",
                 "urlwrite(u, f);", "s = 'a'; webread(u);"]
        for case in cases:
            open(other, 'w').write("function g\n%s\nend\n" % case)
            found = check_no_network_outside_download_data(scratch)
            assert len(found) == 1, (case, found)
        open(other, 'w').write("function g\nend\n")
        workflow = os.path.join(scratch, '.github', 'workflows', 'ci.yml')
        open(workflow, 'w').write("steps:\n  - run: curl -O https://x/y\n")
        assert len(check_no_network_outside_download_data(scratch)) == 1, \
            'a curl step in a workflow must be found'
    print('network check self-test: silent on a clean tree, fired on 6 defects')


TIER_BLOCK = re.compile(r"^\s*methods\s*\((.*)\)")
TIER_METHOD = re.compile(r"^\s*function\s+(?:[^=\n]*=\s*)?(\w+)\s*\(")
REPRESENTATIVE = re.compile(r"%\s*Representative:\s*(?:\n\s*%\s*)?(\w+)/(\w+)")


def check_deep_tests_name_a_representative(folder=None):
    """D141, rule 5 of ci-admin CI_GUIDE D-27: every deep correctness test
    names a fast test that keeps its code path at its tolerance.

    A deep correctness test is a test method whose block carries the tag
    realdata. Its body must hold a line `% Representative: Class/method`
    (the name may stand on the next comment line), and that method must exist
    in tests/<Class>.m in a Test block tagged neither realdata nor speed.
    Speed-only tests are measurements, not correctness tests, and name none.
    Whether the representative really keeps the same path and tolerance is a
    reviewer's question; this check makes the claim explicit and keeps it
    pointing at a test that runs on every pull request.
    Returns the findings, so `python auditPackage.py --selftest-tiers` can
    show the check fire on a scratch tree.
    """
    folder = os.path.join(ROOT, 'tests') if folder is None else folder
    if not os.path.isdir(folder):
        return []
    tags = {}            # (class, method) -> tag list of a Test block
    deep = []            # (class, method, body text)
    for leaf in sorted(f for f in os.listdir(folder)
                       if f.startswith('Test') and f.endswith('.m')):
        stem = leaf[:-2]
        lines = open(os.path.join(folder, leaf), encoding='utf-8').read().split('\n')
        block = None     # None outside a Test block, else its tag list
        current = None
        for line in lines:
            header = TIER_BLOCK.match(line)
            if header:
                if current:
                    deep.append(current)
                current = None
                inside = header.group(1)
                if re.match(r'\s*Test\b', inside):
                    block = re.findall(r"'(\w+)'", inside)
                else:
                    block = None
                continue
            method = TIER_METHOD.match(line)
            if method and block is not None:
                if current:
                    deep.append(current)
                current = None
                tags[(stem, method.group(1))] = block
                if 'realdata' in block:
                    current = [stem, method.group(1), '']
                continue
            if current is not None:
                current[2] += line + '\n'
        if current:
            deep.append(current)
    findings = []
    for stem, name, body in deep:
        match = REPRESENTATIVE.search(body)
        if not match:
            findings.append(('tier/noRepresentative',
                             '%s/%s is in the realdata tier and names no fast '
                             'representative' % (stem, name)))
            continue
        target = (match.group(1), match.group(2))
        if target not in tags:
            findings.append(('tier/representativeMissing',
                             '%s/%s names %s/%s, which is no test method' % (
                                 stem, name, target[0], target[1])))
        elif {'realdata', 'speed'} & set(tags[target]):
            findings.append(('tier/representativeNotFast',
                             '%s/%s names %s/%s, which is not in the fast tier' % (
                                 stem, name, target[0], target[1])))
    return findings


def selftest_tiers():
    """Fault injection for the representative check: silent on a healthy
    scratch suite, firing once on each defect it claims to catch."""
    import tempfile
    fast = ("classdef TestA < matlab.unittest.TestCase\n"
            "    methods (Test, TestTags = {'contract'})\n"
            "        function f_contract_fast(testCase)\n        end\n    end\n"
            "    methods (Test, TestTags = {'speed'})\n"
            "        function f_speed_slow(testCase)\n        end\n    end\n"
            "    methods (Test, TestTags = {'reference', 'realdata'})\n"
            "        function f_reference_deep(testCase)\n"
            "            %% Representative:\n            %% TestA/%s\n"
            "            x = 1;\n        end\n    end\n"
            "    methods (Access = private)\n"
            "        function helper(testCase)\n        end\n    end\nend\n")
    with tempfile.TemporaryDirectory() as scratch:
        path = os.path.join(scratch, 'TestA.m')
        cases = [('f_contract_fast', 0), ('f_speed_slow', 1),
                 ('f_reference_deep', 1), ('nothing', 1), ('helper', 1)]
        for target, expected in cases:
            open(path, 'w').write(fast % target)
            found = check_deep_tests_name_a_representative(scratch)
            assert len(found) == expected, (target, found)
        open(path, 'w').write((fast % 'f_contract_fast').replace('Representative:', 'Note:'))
        found = check_deep_tests_name_a_representative(scratch)
        assert [f[0] for f in found] == ['tier/noRepresentative'], found
    print('tier check self-test: silent on a healthy suite, fired on 5 defects')


def main():
    if '--selftest-network' in sys.argv:
        selftest_network()
        return
    if '--selftest-tiers' in sys.argv:
        selftest_tiers()
        return
    check_handover_revision_is_declared()
    check_no_unexpected_file_at_the_root()
    for what, detail in check_no_network_outside_download_data():
        fail(what, detail)
    for what, detail in check_deep_tests_name_a_representative():
        fail(what, detail)
    check_benchmark_targets_match_section_b7()
    check_unrun_revisions_against_the_o37_ceiling()
    check_build_date_agrees_with_contents()
    check_pull_request_bumps_the_version()
    check_handover_header_is_current()
    check_reference_page_indexes_contents()
    check_generated_docs_carry_the_current_version()
    check_closed_register_items_are_not_called_open()
    check_no_handover_date_is_in_the_future()
    check_licence_is_present_and_derives_its_author()
    files = sorted(f for f in os.listdir(PACKAGE) if f.endswith('.m'))
    names = [f[:-2] for f in files if f != 'Contents.m']
    contents = open(os.path.join(PACKAGE, 'Contents.m'), encoding='utf-8').read()

    # ---- layer map, parsed exactly as TestDispatch.layerMap does
    layer_of = {}
    current = None
    for line in contents.split('\n'):
        m = re.match(r'^%\s*L(\d+)(b?)\s', line)
        if m:
            current = float(m.group(1)) - (0.5 if m.group(2) == 'b' else 0.0)
            continue
        m = re.match(r'^%\s{3,}(\w+)\s+-\s', line)
        if m and current is not None:
            layer_of[m.group(1)] = current

    for name in names:
        if name not in layer_of:
            fail('contents/unlisted', name)

    for root, _, tree in os.walk('.'):
        if any(part in root for part in ('/.git', 'tests/c', '/html', '/examples')):
            continue
        for leaf in sorted(tree):
            if not leaf.endswith('.m') or leaf in CARRIED:
                continue
            full = os.path.join(root, leaf)
            body = open(full, encoding='utf-8').read()
            for what, detail in check_matlab_string_syntax(full, body):
                fail(what, detail)
            for what, detail in check_matlab_block_structure(full, body):
                fail(what, detail)
            for what, detail in check_delimiter_balance(full, body):
                fail(what, detail)
            for what, detail in check_test_tags(full, body):
                fail(what, detail)

    check_reference_page_bodies_match_the_help(files)

    # The private helpers are held to the same two help rules as the public
    # functions: their identifiers reach callers, and their help is read.
    private = os.path.join(PACKAGE, 'private')
    for leaf in sorted(f for f in os.listdir(private)
                       if f.endswith('.m') and f not in CARRIED):
        text = open(os.path.join(private, leaf), encoding='utf-8').read()
        check_raised_identifiers_are_documented('private/' + leaf, text)
        check_help_carries_no_revision_history('private/' + leaf, text)

    for filename in files:
        path = os.path.join(PACKAGE, filename)
        text = open(path, encoding='utf-8').read()
        name = filename[:-2]

        if HELP_TAG not in text:
            fail('provenance/helpTag', filename)
        if VERSION_TAG not in text:
            fail('provenance/versionTag', filename)
        if filename == 'Contents.m':
            continue
        if ('%' + name.upper() + ' ') not in text:
            fail('provenance/h1', filename)
        for section in SECTIONS:
            if ('% ' + section) not in text:
                fail('provenance/section', '%s lacks %s' % (filename, section))
        present = [h for h in _help_sections(text) if h in SECTION_ORDER]
        if present != sorted(present, key=SECTION_ORDER.index):
            fail('provenance/sectionOrder', '%s: %s' % (filename,
                                                       ', '.join(present)))
        if 'Ecef' in name or 'Eci' in name:
            if 'ITRS' not in text or 'GCRS' not in text:
                fail('provenance/frameNames', filename)

        for number, line in enumerate(text.split('\n'), 1):
            if len(line) > 100:
                fail('style/lineLength', '%s:%d (%d cols)' % (filename, number,
                                                             len(line)))
            if '\t' in line:
                fail('style/tab', '%s:%d' % (filename, number))

        # only RAISE sites count: warning('off', id) legitimately names another
        # function's identifier, which is how D62 suppresses an inner warning.
        raised = re.findall(r"(?:error|warning)\(\s*'(referenceSystem:[A-Za-z0-9_:]+)'",
                            text)
        documented = re.findall(r"^%\s+(referenceSystem:[A-Za-z0-9_:]+)\s*$",
                                text, re.M)
        for identifier in set(raised) | set(documented):
            if len(identifier.split(':')) != 3:
                fail('errorId/shape', '%s %s' % (filename, identifier))
        # a DOCUMENTED identifier may name a callee: an error raised on this
        # function's behalf still reaches the caller and belongs in the block.
        # a RAISED one may not - that is the binding section C.2 rule.
        for identifier in set(raised):
            owner = identifier.split(':')[1]
            if owner != name and owner != 'mex':
                fail('errorId/function', '%s raises %s' % (filename, identifier))
        check_raised_identifiers_are_documented(filename, text)
        check_help_carries_no_revision_history(filename, text)

        body = code_only(text)
        signature = re.search(r'^\s*function\b[^\n]*?\(([^)]*)\)', body, re.M)
        takesArguments = bool(signature) and signature.group(1).strip() != ''
        if takesArguments and 'arguments' not in body:
            fail('style/argumentsBlock', filename)
        if 'inputParser' in body:
            fail('style/inputParser', filename)

        # section C.5 rule 2: sibling calls must be qualified
        for other in names:
            if other == name:
                continue
            # TestDispatch scans for the BARE identifier, not for a call
            # pattern. A local variable sharing a sibling's name is caught by
            # that scan and must be caught by this one too, or the two audits
            # disagree and the cheaper one gives false comfort (S4 run).
            for match in re.finditer(r'(?<![\w.])' + other + r'(?![\w])', body):
                start = match.start()
                if body[max(0, start - 16):start].endswith('referenceSystem.'):
                    continue
                fail('namespace/unqualified',
                     '%s calls %s at offset %d' % (filename, other, start))

        # section B.2: call downward only
        if name in layer_of:
            for other in names:
                if other == name or other not in layer_of:
                    continue
                if ('referenceSystem.' + other) in body:
                    if layer_of[other] > layer_of[name]:
                        fail('layering/upward', '%s (L%g) calls %s (L%g)' % (
                            name, layer_of[name], other, layer_of[other]))

    # A DUPLICATE METHOD NAME REMOVES A WHOLE TEST CLASS FROM THE SUITE.
    # MATLAB refuses to load the class, matlab.unittest warns to the console
    # and carries on, and every remaining test passes - so the run reports
    # green while a tenth of it never executed. That happened once, and it is
    # the only failure this project has met that LOOKS like success. Checked
    # here because it must be caught before the archive is built; the harness
    # now also refuses to end quietly when a class contributed nothing.
    import collections
    testFolder = os.path.join(ROOT, 'tests')
    if os.path.isdir(testFolder):
        classFile = sorted(f for f in os.listdir(testFolder)
                           if f.startswith('Test') and f.endswith('.m'))
        for name in classFile:
            with open(os.path.join(testFolder, name), encoding='utf-8') as handle:
                text = handle.read()
            method = re.findall(r'^\s+function\s+(?:[^=\n]*=\s*)?(\w+)\s*\(',
                                text, re.M)
            for method_name, count in collections.Counter(method).items():
                if count > 1:
                    fail('test/duplicateMethod',
                         '%s defines %s %d times; MATLAB will exclude the '
                         'whole class' % (name, method_name, count))

        # A STATIC MEMBER THAT NO LONGER EXISTS IS THE MIRROR IMAGE OF A
        # DUPLICATE ONE, and until rev. 1.116 nothing looked for it. Removing a
        # duplicate method by deleting the block that held it also deleted the
        # two helpers that shared the block, and four tests that had been green
        # for a session failed with classHasNoPropertyOrMethod. The duplicate
        # scan above exists because the failure is invisible until a run; this
        # one exists for the same reason and costs the same four lines.
        defined = {}
        constant = {}
        for name in classFile:
            with open(os.path.join(testFolder, name), encoding='utf-8') as handle:
                text = handle.read()
            stem = name[:-2]
            defined[stem] = set(re.findall(
                r'^\s+function\s+(?:[^=\n]*=\s*)?(\w+)\s*\(', text, re.M))
            # A CLASS MAY CARRY SEVERAL properties BLOCKS - TestRotationAlgebra
            # carries two - so every one of them is read. Reading only the
            # first is how the first draft of this check produced six false
            # positives, which is obligation O20 in its usual costume.
            constant[stem] = set()
            for block in re.finditer(r'^\s+properties\b[^\n]*\n(.*?)^\s+end\s*$',
                                     text, re.M | re.S):
                constant[stem] |= set(re.findall(r'^\s+(\w+)\s*=',
                                                 code_only(block.group(1)), re.M))
        for name in classFile:
            with open(os.path.join(testFolder, name), encoding='utf-8') as handle:
                text = code_only(handle.read())
            for owner, member in re.findall(r'\b(Test\w+)\.(\w+)\b', text):
                if owner not in defined:
                    continue
                if member in defined[owner] or member in constant[owner]:
                    continue
                fail('test/missingStaticMember',
                     '%s references %s.%s and %s defines no such method or '
                     'constant' % (name, owner, member, owner))

    print('audited %d package files, %d listed in Contents.m, %d test classes'
          % (len(files), len(layer_of), len(classFile) if os.path.isdir(testFolder) else 0))
    if warnings:
        print()
        print('%d WARNING(S) - recorded, not blocking' % len(warnings))
        for line in warnings:
            print('  ' + line)
    if failures:
        print('\n%d FINDINGS' % len(failures))
        for line in failures:
            print('  ' + line)
        return 1
    print('clean')
    return 0


if __name__ == '__main__':
    sys.exit(main())
