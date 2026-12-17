# -*- coding: utf-8 -*-
"""Compares the Python code in HMRC's Linux build with the code in HMRC's Mac app.

An engine that runs the Linux build loads every Python module from the zip
that is appended to rti.linux. HMRC's own server (the reference in this
comparison) loads them from the Mac app. This compares the bytecode of every
module that both have, without file names and line numbers. A module that is
different fails, unless it is in KNOWN_DIFFERENCES.

Runs on a Python 2.7 (the bytecode is Python 2.7's):
    python2.7 -S -E -B compare_payloads.py <rti.linux> <HMRC Mac lib/python2.7 folder>
"""

from __future__ import print_function

import marshal
import os
import sys
import types
import zipfile

# HMRC freezes the Mac build with Python 2.7.16 and the Linux build with 2.7.18.
STDLIB = "standard library, Python 2.7.16 (Mac) and 2.7.18 (Linux)"
KNOWN_DIFFERENCES = {
    "buildconstants": "the platform's file suffix ('.app' or '.linux')",
    "bpt_shared/messages/catalogue": "text of the docstring of a generated file",
    "Ft/__config__": "install locations that the 4Suite installer writes",
    "_sysconfigdata": "build settings of each Python",
    "site": "py2app and cx_Freeze each bring their own",
    "cookielib": STDLIB,
    "distutils/ccompiler": STDLIB,
    "distutils/command/build": STDLIB,
    "distutils/sysconfig": STDLIB,
    "email/_parseaddr": STDLIB,
    "email/feedparser": STDLIB,
    "httplib": STDLIB,
    "textwrap": STDLIB,
    "threading": STDLIB,
    "urllib": STDLIB,
    "urlparse": STDLIB,
    "uu": STDLIB,
}


def normalise(code):
    consts = tuple(normalise(c) if isinstance(c, types.CodeType) else c for c in code.co_consts)
    return (
        code.co_code,
        consts,
        code.co_names,
        code.co_varnames,
        code.co_freevars,
        code.co_cellvars,
        code.co_argcount,
        code.co_nlocals,
        code.co_flags,
    )


def all_names(code):
    names = set(code.co_names)
    for const in code.co_consts:
        if isinstance(const, types.CodeType):
            names |= all_names(const)
    return names


class MacModules:
    """The modules in HMRC's lib/python2.7 folder and in its site-packages.zip."""

    def __init__(self, lib):
        self.lib = lib
        self.zip = zipfile.ZipFile(os.path.join(lib, "site-packages.zip"))
        self.sources = {}
        for name in self.zip.namelist():
            if name.endswith(".pyc"):
                self.sources[name[:-4]] = None
        for root, _, files in os.walk(lib):
            for name in files:
                if name.endswith(".pyc"):
                    path = os.path.join(root, name)
                    self.sources[os.path.relpath(path, lib)[:-4]] = path

    def code(self, module):
        path = self.sources[module]
        if path is None:
            data = self.zip.read(module + ".pyc")
        else:
            with open(path, "rb") as handle:
                data = handle.read()
        return marshal.loads(data[8:])


def main():
    linux_zip, mac_lib = sys.argv[1], sys.argv[2]
    linux = zipfile.ZipFile(linux_zip)
    linux_modules = set(name[:-4] for name in linux.namelist() if name.endswith(".pyc"))
    mac = MacModules(mac_lib)
    same = stubs = known = 0
    failures = []
    for module in sorted(linux_modules & set(mac.sources)):
        mac_code = mac.code(module)
        if "load_dynamic" in all_names(mac_code):
            stubs += 1  # py2app replaces "x.py" next to "x.so" with a small loader
        elif normalise(mac_code) == normalise(marshal.loads(linux.read(module + ".pyc")[8:])):
            same += 1
        elif module in KNOWN_DIFFERENCES:
            known += 1
            print("KNOWN DIFFERENCE %s: %s" % (module, KNOWN_DIFFERENCES[module]))
        else:
            failures.append(module)
            print("DIFFERENT", module)
    print(
        "MODULES same=%d known-differences=%d py2app-stubs=%d only-in-Linux=%d only-in-Mac=%d different=%d"
        % (
            same,
            known,
            stubs,
            len(linux_modules - set(mac.sources)),
            len(set(mac.sources) - linux_modules),
            len(failures),
        )
    )
    if same < 6000:
        print("Too few modules compared: are the two folders correct?")
        return 1
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
