# -*- coding: utf-8 -*-
"""Compares the Python code of the native packages with HMRC's copies.

The native runtime builds 4Suite-XML, Pillow, lxml and scandir from source.
HMRC's builds can contain patches (HMRC's 4Suite has some). This compares the
bytecode of each pure-Python module in the native overlay with the module of
the same name in HMRC's app, without file names and line numbers. A module
that is different fails, unless it is in KNOWN_DIFFERENCES.

Runs on the runtime's Python 2.7 (the bytecode must be from the same version):
    python2.7 -S -E -B compare_modules.py <overlay folder> <HMRC lib/python2.7 folder>
"""
from __future__ import print_function

import marshal
import os
import sys
import types
import zipfile

PACKAGES = ["Ft", "PIL", "lxml", "scandir"]
# Ft/__config__.py comes from runtime/ft__config__.py. Only its branch for a
# Python that is not frozen is different, and the server is always frozen.
KNOWN_DIFFERENCES = {"Ft/__config__"}


def normalise(code):
    consts = tuple(normalise(c) if isinstance(c, types.CodeType) else c for c in code.co_consts)
    return (code.co_code, consts, code.co_names, code.co_varnames, code.co_freevars,
            code.co_cellvars, code.co_argcount, code.co_nlocals, code.co_flags)


def all_names(code):
    names = set(code.co_names)
    for const in code.co_consts:
        if isinstance(const, types.CodeType):
            names |= all_names(const)
    return names


def is_py2app_stub(code):
    # py2app replaces "x.py" next to "x.so" with a small loader.
    return "load_dynamic" in all_names(code)


def native_modules(overlay):
    """Yields (module path without extension, code) for the overlay."""
    for package in PACKAGES:
        base = os.path.join(overlay, package)
        if os.path.isfile(base + ".py"):
            yield package, compile_file(base + ".py")
            continue
        for root, _, files in os.walk(base):
            for name in sorted(files):
                if name.endswith(".py"):
                    path = os.path.join(root, name)
                    yield os.path.relpath(path, overlay)[:-3], compile_file(path)


def compile_file(path):
    with open(path, "rU") as handle:
        source = handle.read()
    return compile(source + "\n", path, "exec", 0, True)


class HMRCModules:
    """Finds a module in HMRC's lib/python2.7 folder or in its site-packages.zip."""

    def __init__(self, lib):
        self.lib = lib
        self.zip = zipfile.ZipFile(os.path.join(lib, "site-packages.zip"))
        self.zip_names = set(self.zip.namelist())

    def get(self, module):
        path = os.path.join(self.lib, module + ".pyc")
        if os.path.isfile(path):
            with open(path, "rb") as handle:
                data = handle.read()
        elif module + ".pyc" in self.zip_names:
            data = self.zip.read(module + ".pyc")
        else:
            return None
        return marshal.loads(data[8:])


def main():
    overlay, lib = sys.argv[1], sys.argv[2]
    hmrc = HMRCModules(lib)
    same = stubs = only_native = 0
    failures = []
    for module, code in native_modules(overlay):
        hmrc_code = hmrc.get(module)
        if hmrc_code is None:
            only_native += 1  # py2app copies only the modules that the server imports
        elif is_py2app_stub(hmrc_code):
            stubs += 1
        elif normalise(hmrc_code) == normalise(code):
            same += 1
        elif module in KNOWN_DIFFERENCES:
            print("KNOWN DIFFERENCE", module)
        else:
            failures.append(module)
            print("DIFFERENT", module)
    print("MODULES same=%d py2app-stubs=%d not-in-HMRC=%d different=%d" % (same, stubs, only_native, len(failures)))
    if same < 200:
        print("Too few modules compared: is the HMRC folder correct?")
        return 1
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
