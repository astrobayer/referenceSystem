#!/usr/bin/env python3
"""pdfSame.py - do two reportlab PDFs hold the same document?

    python3 tools/pdfSame.py A.pdf B.pdf      # exit 0 same, 1 different (says where)
    python3 tools/pdfSame.py A.pdf --git PATH # B = PATH as committed at HEAD

WHY NOT A BYTE COMPARISON. The PDF is dated by the version (SOURCE_DATE_EPOCH)
and built by a pinned reportlab, so on one machine two builds give the same
bytes. Across machines they do not: reportlab deflates every stream with the
zlib of the Python that runs it, and zlib-ng (Python 3.14+ on Windows, and
some Linux builds) and classic zlib, or zlib-ng on CPUs with different vector
units, write different deflate bytes for the same input. Measured 19-Dec-2026:
the same sources gave equal bytes on A8 and in a Linux container for one guide
and different bytes for another manual, while the inflated content was equal
in both cases. So this compares what the bytes MEAN: every object's dictionary
(its /Length aside) and its stream inflated, and the trailer without /ID,
which reportlab derives from the bytes.

Reads the PDFs reportlab writes (plain objects, ASCII85 and Flate filters, a
classic cross-reference table); anything else is reported as not comparable
and counts as different.
"""
import base64
import re
import subprocess
import sys
import zlib

OBJ = re.compile(rb"(\d+) 0 obj\s*(.*?)endobj", re.S)
STREAM = re.compile(rb"^(.*?)stream\r?\n(.*?)\s*endstream\s*$", re.S)


def decode(head, data):
    filters = re.findall(rb"/(ASCII85Decode|FlateDecode)", head)
    for f in filters:
        if f == b"ASCII85Decode":
            data = data.strip()
            data = data[2:] if data.startswith(b"<~") else data
            data = base64.a85decode(data[:-2] if data.endswith(b"~>") else data)
        else:
            data = zlib.decompress(data)
    return data


def content(pdf):
    """{object number: (dictionary without /Length, inflated stream or None)}, trailer."""
    objs = {}
    for num, body in OBJ.findall(pdf):
        m = STREAM.match(body)
        if m:
            head, data = m.group(1), m.group(2)
            objs[int(num)] = (re.sub(rb"/Length\s+\d+", b"", head).split(), decode(head, data))
        else:
            objs[int(num)] = (body.split(), None)
    trailer = re.search(rb"trailer\s*(<<.*?>>)\s*startxref", pdf, re.S)
    if not objs or trailer is None:
        raise ValueError("not a PDF this tool can read (no objects or no classic trailer)")
    return objs, re.sub(rb"/ID\s*\[[^\]]*\]", b"", trailer.group(1)).split()


def same(a, b):
    """(True, '') or (False, where they differ)."""
    (oa, ta), (ob, tb) = content(a), content(b)
    if set(oa) != set(ob):
        return False, "different objects: %s" % sorted(set(oa) ^ set(ob))[:10]
    for n in sorted(oa):
        if oa[n] != ob[n]:
            return False, "object %d differs" % n
    if ta != tb:
        return False, "trailer differs"
    return True, ""


def main(argv):
    if len(argv) == 4 and argv[2] == "--git":
        a = open(argv[1], "rb").read()
        b = subprocess.run(["git", "show", "HEAD:" + argv[3]], capture_output=True, check=True).stdout
        names = (argv[1], "HEAD:" + argv[3])
    elif len(argv) == 3:
        a, b = open(argv[1], "rb").read(), open(argv[2], "rb").read()
        names = (argv[1], argv[2])
    else:
        print(__doc__.split("\n\n")[1])
        return 2
    try:
        ok, where = same(a, b)
    except Exception as exc:  # unreadable counts as different
        ok, where = False, "not comparable: %s" % exc
    print("pdfSame: %s and %s hold %s" % (names[0], names[1], "the same document" if ok else "DIFFERENT documents - " + where))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
