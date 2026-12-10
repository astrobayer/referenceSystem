#!/usr/bin/env python3
"""Cut the committed SPK excerpts from the NAIF/JPL kernels, record for record.

WHY THIS EXISTS
  ci-admin CI_GUIDE D-27 (referenceSystem 8.1.0): the kernel-backed path of
  readEphemeris, barycentricBodyState and geocentricBodyState ran only in the
  realdata tier, because every test of it read the user's pool. These
  excerpts let the same tests run on every pull request, at the same
  tolerances, on the same Chebyshev coefficients: a type 2 SPK record is
  copied as it stands (its MID, RADIUS and coefficients), never refitted, so
  a state evaluated inside an excerpt's window equals the full kernel's bit
  for bit. test/TestEphemeris.m (realdata tier) asserts that equality against
  the pool's kernels.

WHAT IT WRITES
  For each source kernel, a DAF/SPK file of the same name in the output
  folder holding:
    - the source's file record (its internal file name replaced) and its
      comment records VERBATIM, so the comment area readEphemeris reads the
      generation from is the original one, byte for byte;
    - for every segment of the source that covers a window, one type 2
      segment of the whole records that cover the window, with the source
      segment's name and integer descriptor (body, centre, frame, type);
      start and stop are the first record's start and the last's end.
  The windows are WINDOW_DAYS either side of each epoch in EPOCHS_JD (TDB).

USAGE
  python3 make_spice_excerpts.py SOURCE_DIR OUT_DIR
  SOURCE_DIR holds de440s.bsp and sb441-n16.bsp as served by NAIF and JPL
  (their SHA-256 are referenceSystem.dataCatalogue's); OUT_DIR receives the
  two excerpts. Standard library only.

Toolbox:  referenceSystem
Created:  2026-12-10
Author:   Matthias Weigelt with support of Anthropic Claude
          Claude Opus 5.5, 2026-12-10
"""

import os
import struct
import sys

RECORD = 1024                      # bytes per DAF record
DOUBLES = RECORD // 8              # 128 double words per record
# The epochs the kernel-backed tests evaluate (Julian dates, TDB): the
# three of test/fixtures/horizonsVectors.txt and MJD 60000 of
# readEphemeris_contract_onlyTheLiveSetAnswers.
EPOCHS_JD = (2451544.5, 2457023.5, 2460000.5, 2460676.5)
WINDOW_DAYS = 10.0
KERNELS = ('de440s.bsp', 'sb441-n16.bsp')


def read_daf(path):
    """File record, comment records and segments of a little-endian DAF/SPK."""
    with open(path, 'rb') as fh:
        data = fh.read()
    head = data[:RECORD]
    if head[:8] != b'DAF/SPK ' or head[88:96] != b'LTL-IEEE':
        raise SystemExit(f'{path}: not a little-endian DAF/SPK file')
    nd, ni = struct.unpack_from('<ii', head, 8)
    if (nd, ni) != (2, 6):
        raise SystemExit(f'{path}: ND/NI {nd}/{ni}, expected 2/6')
    fward, = struct.unpack_from('<i', head, 76)
    segments = []
    rec = fward
    while rec:
        base = (rec - 1) * RECORD
        nxt, _, nsum = struct.unpack_from('<3d', data, base)
        names = data[base + RECORD: base + 2 * RECORD]
        for k in range(int(nsum)):
            off = base + 24 + k * 40
            start, stop = struct.unpack_from('<2d', data, off)
            ic = struct.unpack_from('<6i', data, off + 16)
            segments.append({'start': start, 'stop': stop, 'ic': ic,
                             'name': names[40 * k: 40 * k + 40]})
        rec = int(nxt)
    return data, segments, fward


def doubles(data, first, last):
    """DAF double words first..last (1-based, inclusive)."""
    return struct.unpack_from(f'<{last - first + 1}d', data, (first - 1) * 8)


def cut(data, segment, t0, t1):
    """The whole type 2 records of one segment that cover [t0, t1], or None."""
    body, centre, frame, typ, first, last = segment['ic']
    if typ != 2:
        raise SystemExit(f'segment of body {body} is type {typ}; only type 2 is cut')
    init, intlen, rsize, n = doubles(data, last - 3, last)
    rsize, n = int(rsize), int(n)
    lo, hi = max(t0, segment['start']), min(t1, segment['stop'])
    if lo >= hi:
        return None
    k1 = max(0, int((lo - init) // intlen))
    k2 = min(n - 1, int((hi - init) // intlen))
    recs = doubles(data, first + k1 * rsize, first + (k2 + 1) * rsize - 1)
    return {'ic': (body, centre, frame, typ), 'name': segment['name'],
            'start': init + k1 * intlen, 'stop': init + (k2 + 1) * intlen,
            'data': recs + (init + k1 * intlen, intlen, float(rsize),
                            float(k2 - k1 + 1))}


def write_daf(path, source, fward, pieces, internal_name):
    """A DAF/SPK file: the source's file and comment records, then the pieces."""
    ncomment = fward - 2                      # comment records 2..fward-1
    per = 25                                  # summaries per record, (125 // 5)
    ngroups = (len(pieces) + per - 1) // per
    first_summary = fward
    next_free = (fward - 1 + 2 * ngroups) * DOUBLES + 1
    summary_recs, name_recs, payload = [], [], []
    for g in range(ngroups):
        group = pieces[g * per:(g + 1) * per]
        srec = bytearray(RECORD)
        nrec = bytearray(RECORD)
        nxt = first_summary + 2 * (g + 1) if g + 1 < ngroups else 0
        prv = first_summary + 2 * (g - 1) if g > 0 else 0
        struct.pack_into('<3d', srec, 0, nxt, prv, len(group))
        for k, p in enumerate(group):
            begin = next_free
            end = begin + len(p['data']) - 1
            next_free = end + 1
            struct.pack_into('<2d', srec, 24 + 40 * k, p['start'], p['stop'])
            struct.pack_into('<6i', srec, 24 + 40 * k + 16, *p['ic'], begin, end)
            nrec[40 * k: 40 * k + 40] = p['name']
            payload.append(struct.pack(f'<{len(p["data"])}d', *p['data']))
        summary_recs.append(bytes(srec))
        name_recs.append(bytes(nrec))
    head = bytearray(source[:RECORD])
    head[16:76] = internal_name.ljust(60).encode('ascii')[:60]
    last_summary = first_summary + 2 * (ngroups - 1)
    struct.pack_into('<3i', head, 76, first_summary, last_summary, next_free)
    body = b''.join(payload)
    body += bytes((-len(body)) % RECORD)
    with open(path, 'wb') as fh:
        fh.write(bytes(head))
        fh.write(source[RECORD: RECORD * (1 + ncomment)])
        for s, n in zip(summary_recs, name_recs):
            fh.write(s)
            fh.write(n)
        fh.write(body)


def main(argv):
    if len(argv) != 3:
        raise SystemExit(__doc__)
    source_dir, out_dir = argv[1], argv[2]
    windows = [((jd - 2451545.0) * 86400.0 - WINDOW_DAYS * 86400.0,
                (jd - 2451545.0) * 86400.0 + WINDOW_DAYS * 86400.0)
               for jd in EPOCHS_JD]
    os.makedirs(out_dir, exist_ok=True)
    for name in KERNELS:
        data, segments, fward = read_daf(os.path.join(source_dir, name))
        pieces = []
        for t0, t1 in windows:
            for s in segments:
                p = cut(data, s, t0, t1)
                if p is not None:
                    pieces.append(p)
        write_daf(os.path.join(out_dir, name), data, fward, pieces,
                  'EXCERPT OF ' + name + ', REFERENCESYSTEM TEST FIXTURE')
        print(f'{name}: {len(pieces)} segments from {len(segments)}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
