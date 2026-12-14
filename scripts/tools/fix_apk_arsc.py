"""Repack a Godot APK so resources.arsc is stored uncompressed.

Android 11+ refuses to install APKs whose resources.arsc is deflated
("Targeting R+ (version 30 and above) requires the resources.arsc of
installed APKs to be stored uncompressed and aligned on a 4-byte
boundary"). Godot exports it compressed, so this rewrites the ZIP with
that single entry in ZIP_STORED mode; run zipalign -p 4 afterwards and
re-sign with apksigner.

Usage:
    python scripts/tools/fix_apk_arsc.py in.apk out.apk
"""

import sys
import zipfile

TARGET = "resources.arsc"


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    src, dst = sys.argv[1], sys.argv[2]
    with zipfile.ZipFile(src) as zin, zipfile.ZipFile(
        dst, "w", compression=zipfile.ZIP_DEFLATED
    ) as zout:
        found = False
        for info in zin.infolist():
            data = zin.read(info.filename)
            if info.filename == TARGET:
                found = True
                zout.writestr(info.filename, data, compress_type=zipfile.ZIP_STORED)
            else:
                zout.writestr(info, data)
    if not found:
        print(f"error: {TARGET} not found in {src}")
        return 1
    print(f"repacked {src} -> {dst} ({TARGET} stored)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
