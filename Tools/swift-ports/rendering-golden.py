#!/usr/bin/env python3
"""Turns the JSON recorded by MPSwiftPortRenderingTests (MP_RENDER_ORACLE_OUT) into
MacDownTests/MPSwiftPortRenderingGolden.h.  Usage: rendering-golden.py oracle.json > golden.h"""
import json, sys

def lit(s):
    out = []
    for ch in s:
        o = ord(ch)
        if ch == '\\': out.append('\\\\')
        elif ch == '"': out.append('\\"')
        elif ch == '?': out.append('\\?')
        elif ch == '\n': out.append('\\n')
        elif ch == '\r': out.append('\\r')
        elif ch == '\t': out.append('\\t')
        elif o < 0x20 or o == 0x7f: out.append('\\%03o' % o)
        else: out.append(ch)
    return '@"' + ''.join(out) + '"'

d = json.load(open(sys.argv[1], encoding='utf-8'))
print('// Recorded from the original Objective-C MPRenderer by MPSwiftPortRenderingTests.')
print('// Regenerate with Tools/swift-ports/rendering-golden.py; do not edit by hand.\n')
print('static NSDictionary<NSString *, NSString *> *MPRenderingGolden(void)\n{\n    return @{')
for k in sorted(d):
    print('        %s: %s,' % (lit(k), lit(d[k])))
print('    };\n}')
