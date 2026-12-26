# closure-diff.py DRV: packages of the running system whose version changes in the
# system DRV, a .drv that need not be built. A .drv closure also holds build-time
# versions, so a line can list more than one new version
import re
import subprocess
import sys

VERSION = re.compile(
    r"(.+?)-(\d[^-]*(?:-unstable-[\d-]+)?)"
    r"(?:-(?:bin|lib|out|dev|doc|man|info|libs|data|modules|zstd))*$"
)
SOURCE = re.compile(r"\.(tar(\.\w+)?|tgz|zip|patch|diff|crate|gem|whl)$")


def versions(root, suffix=""):
    out = subprocess.check_output(["nix-store", "-qR", root], text=True)
    found = {}
    for path in out.split():
        if not path.endswith(suffix):
            continue
        # /nix/store/<32 characters>-<name>
        name = path.split("/")[-1][33:].removesuffix(".drv")
        match = VERSION.match(name)
        if match and not SOURCE.search(name):
            found.setdefault(match[1], set()).add(match[2])
    return found


old = versions("/run/current-system")
new = versions(sys.argv[1], ".drv")
for name in sorted(old.keys() & new.keys()):
    if not old[name] & new[name]:
        print(name, ",".join(sorted(old[name])), "->", ",".join(sorted(new[name])))
