#!/usr/bin/env python3
"""Flags lines that read like repeats of each other.

Compares every line in assets/lines/*.txt and every pet's own puns and facts
(assets/pets/**/*.json) after lowercasing and dropping punctuation and
{placeholders}. Two lines are "too close" when they're at least 90% the same
(difflib ratio): the same joke in two files, or one template with a word
swapped.

Pairs that were already there when this check was added are listed in
tools/line_dupes_known.txt and don't fail the build; only new ones do.

  python3 tools/check_lines.py            # fail on new near-duplicates
  python3 tools/check_lines.py --update   # accept the current pairs as known
"""
import collections
import difflib
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KNOWN = os.path.join(ROOT, 'tools', 'line_dupes_known.txt')
THRESHOLD = 0.9


def norm(s):
    s = re.sub(r'\{\w+\}', '', s.lower()).replace("'", '')
    return ' '.join(re.findall(r'\w+', s))


def lines():
    out = []
    for f in sorted(glob.glob(os.path.join(ROOT, 'assets/lines/*.txt'))):
        for i, l in enumerate(open(f, encoding='utf-8'), 1):
            l = l.strip()
            if l and not l.startswith('#'):
                out.append((f'{os.path.relpath(f, ROOT)}:{i}', l))
    for f in sorted(glob.glob(os.path.join(ROOT, 'assets/pets/**/*.json'), recursive=True)):
        d = json.load(open(f, encoding='utf-8'))
        if not isinstance(d, dict) or 'puns' not in d:
            continue
        for k in ('puns', 'facts'):
            for i, t in enumerate(d.get(k, [])):
                out.append((f'{os.path.relpath(f, ROOT)} {k}[{i}]', t))
    return out


def pairs(items):
    texts = [norm(t) for _, t in items]
    index = collections.defaultdict(set)
    for i, n in enumerate(texts):
        for w in set(n.split()):
            index[w].add(i)
    common = {w for w, s in index.items() if len(s) > 200}
    found = []
    for i, n in enumerate(texts):
        a = set(n.split()) - common
        shared = collections.Counter()
        for w in a:
            for j in index[w]:
                if j > i:
                    shared[j] += 1
        for j, c in shared.items():
            b = set(texts[j].split()) - common
            if c < 0.5 * max(len(a), len(b), 1):
                continue
            r = 1.0 if n == texts[j] else difflib.SequenceMatcher(None, n, texts[j]).ratio()
            if r >= THRESHOLD:
                found.append((i, j, r))
    return texts, found


def key(a, b):
    return ' || '.join(sorted([a, b]))


def main():
    items = lines()
    texts, found = pairs(items)
    keys = {key(texts[i], texts[j]) for i, j, _ in found}
    if '--update' in sys.argv:
        with open(KNOWN, 'w', encoding='utf-8') as f:
            f.write('# Near-duplicate line pairs that were already there (tools/check_lines.py).\n')
            f.write('# Remove a pair once one of its lines is rewritten or deleted.\n')
            f.writelines(k + '\n' for k in sorted(keys))
        print(f'{len(keys)} known pairs written to {os.path.relpath(KNOWN, ROOT)}')
        return 0
    known = set()
    if os.path.exists(KNOWN):
        known = {l.strip() for l in open(KNOWN, encoding='utf-8') if l.strip() and not l.startswith('#')}
    new = [(i, j, r) for i, j, r in found if key(texts[i], texts[j]) not in known]
    print(f'{len(items)} lines checked, {len(found)} near-duplicate pairs ({len(found) - len(new)} known).')
    if not new:
        return 0
    print('\nThese lines read like repeats. Rewrite or delete one of each pair:\n')
    for i, j, r in sorted(new, key=lambda x: -x[2]):
        print(f'  {r:.0%} same')
        print(f'    {items[i][0]}: {items[i][1]}')
        print(f'    {items[j][0]}: {items[j][1]}\n')
    return 1


if __name__ == '__main__':
    sys.exit(main())
