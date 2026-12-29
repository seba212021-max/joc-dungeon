#!/usr/bin/env python3
"""Fiecare iconiță cerută pe nume în aplicații trebuie să existe în Symbols.swift."""
import glob, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
have = set(re.findall(r'\(\s*"([a-z0-9_]+)",\s*"', open('Packages/VatraKit/Sources/VatraVoxel/Symbols.swift').read())) | {'rostogol'}
bad = 0
for p in glob.glob('App/**/*.swift', recursive=True):
    for k, l in enumerate(open(p), 1):
        for c in re.finditer(r'\bSymbol\(([^()]*(?:\([^()]*\))?[^()]*)\)|\b(?:choice|toggle|action|label)\(("[a-z0-9_]+")', l):
            # într-o alegere („a ? "x" : "y"”) se verifică toate ramurile, nu și textele comparate
            t = c[1] or c[2]; t = re.sub(r'[!=]=\s*"[^"]*"|"[^"]*"(?=\s*:\s*")', '', t if '[' in t else t.split(',')[0])
            for n in re.findall(r'"([a-z0-9_]+)"', t):
                if n not in have: bad += 1; print(f'{p}:{k}: iconița „{n}” nu există')
print(f'{len(have)} iconițe, {bad} nume greșite'); sys.exit(bad > 0)
