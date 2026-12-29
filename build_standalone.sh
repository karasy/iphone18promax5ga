#!/bin/bash
set -e

WORK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$WORK"
BUILD="$WORK/standalone_build_121"

LLVM="$WORK/toolchain/llvm17/bin/clang"
BUILTIN_INC="$WORK/toolchain/llvm17/lib/clang/17/include"
LLD_DIR="$WORK/toolchain/darwin_bin"
SDK="$WORK/toolchain/sdks/iPhoneOS16.5.sdk"

if [ ! -d "$SDK" ]; then
  SDK="$WORK/toolchain/iPhoneOS16.5.sdk"
fi
echo "Using SDK: $SDK"
test -d "$SDK"

OUT="$BUILD/out"
APP="$OUT/Payload/CBN5GTool.app"
OBJ="$BUILD/obj"
rm -rf "$OUT" "$OBJ"
mkdir -p "$APP" "$OBJ"

COMMON_FLAGS=(
  -target arm64-apple-ios15.0
  -isysroot "$SDK"
  -O2
  -Wall
  -Wno-deprecated-declarations
  -Wno-unused-variable
  -Wno-unused-function
  -Wno-incompatible-pointer-types
  -Wno-arc-performSelector-leaks
  -Wno-incomplete-implementation
  -Wno-missing-prototypes
  -I"$SRC/CBN5GTool"
  -I"$SRC/Vendor/WQAccess"
  -I"$WORK/stub_include"
  -isystem "$BUILTIN_INC"
)

echo "=== Compiling App sources (ARC) ==="
for name in main CBNTrace AppDelegate UIHelpers SecondaryViewControllers ViewController StandaloneEngine StandaloneEngine+Diagnostics; do
  echo "-> $name.m"
  "$LLVM" "${COMMON_FLAGS[@]}" -Werror=unused-property-ivar -fobjc-arc -c "$SRC/CBN5GTool/$name.m" -o "$OBJ/$name.o"
done

echo "=== Compiling WQAccess library sources (ARC) ==="
"$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc -c "$SRC/Vendor/WQAccess/WQCore.m" -o "$OBJ/WQCore.o"
"$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc -c "$SRC/Vendor/WQAccess/WQLocalization.m" -o "$OBJ/WQLocalization.o"
for name in WQAccess WQHotdog WQLaunchServices; do
  echo "-> $name.m (-fobjc-arc)"
  "$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc -c "$SRC/Vendor/WQAccess/$name.m" -o "$OBJ/$name.o"
done

echo "=== Linking arm64 Mach-O ==="
"$LLVM" \
  -target arm64-apple-ios15.0 \
  -isysroot "$SDK" \
  -fuse-ld=lld -B"$LLD_DIR" \
  -Wl,-platform_version,ios,15.0,16.5 \
  -Wl,-dead_strip \
  "$OBJ/main.o" "$OBJ/CBNTrace.o" "$OBJ/AppDelegate.o" "$OBJ/ViewController.o" "$OBJ/StandaloneEngine.o" \
  "$OBJ/WQCore.o" "$OBJ/WQAccess.o" "$OBJ/WQHotdog.o" "$OBJ/WQLaunchServices.o" "$OBJ/WQLocalization.o" \
  -framework UIKit -framework Foundation -framework CoreTelephony -framework Security \
  -lsqlite3 -lobjc -lSystem \
  -o "$APP/CBN5GTool"

chmod +x "$APP/CBN5GTool"

python3 - "$SRC/CBN5GTool/Info.plist" "$APP/Info.plist" <<'PY'
import sys, plistlib
src, dst = sys.argv[1], sys.argv[2]
d = plistlib.load(open(src, "rb"))
d["CFBundleExecutable"] = "CBN5GTool"
d["CFBundleIdentifier"] = "com.cbn5g.helper.orbitb7636514"
d["CFBundleDisplayName"] = "运营商5GA助手"
d["CFBundleName"] = "运营商5GA助手"
d["MinimumOSVersion"] = "15.0"
d["DTPlatformName"] = "iphoneos"
plistlib.dump(d, open(dst, "wb"), fmt=plistlib.FMT_XML)
PY
printf "APPL????" > "$APP/PkgInfo"

python3 - "$SRC/Resources" "$SRC" "$APP" <<'PY'
import sys, os, shutil
res_src, repo_src, app = sys.argv[1:4]
copied = []
for f in sorted(os.listdir(res_src)):
    if f.startswith(("donate_", "sponsor_", "Default-")) or f == "launch_bg.png":
        continue
    if f.endswith((".plist", ".der.pri", ".jpg", ".png")):
        shutil.copy2(os.path.join(res_src, f), os.path.join(app, f))
        copied.append(f)
for f in ("LICENSE", "NOTICE.txt", "STATEMENT.md"):
    shutil.copy2(os.path.join(repo_src, f), os.path.join(app, f))
    copied.append(f)
print("Copied resources and legal notices:", len(copied), copied)
PY

APP_VERSION="$(python3 -c 'import plistlib;print(plistlib.load(open("CBN5GTool/Info.plist","rb"))["CFBundleShortVersionString"])')"
IPA_OUT="$BUILD/运营商5GA助手_${APP_VERSION}_unsigned.ipa"
python3 - "$OUT" "$IPA_OUT" <<'PY'
import sys, zipfile, os, hashlib
out_dir, out_ipa = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out_ipa, "w", zipfile.ZIP_DEFLATED) as zf:
    for r, ds, fs in os.walk(os.path.join(out_dir, "Payload")):
        for f in sorted(fs):
            full = os.path.join(r, f)
            arc = os.path.relpath(full, out_dir).replace(os.sep, "/")
            zi = zipfile.ZipInfo.from_file(full, arc)
            zi.external_attr = (0o755 if f == "CBN5GTool" else 0o644) << 16
            with open(full, "rb") as fp:
                zf.writestr(zi, fp.read(), compress_type=zipfile.ZIP_DEFLATED)
b = open(out_ipa, "rb").read()
print("IPA built:", out_ipa, "size:", len(b), "sha256:", hashlib.sha256(b).hexdigest())
PY

python3 - "$APP" <<'PY'
import sys, struct, plistlib, os
app = sys.argv[1]
b = open(os.path.join(app, "CBN5GTool"), "rb").read()
magic, cputype, cpusub, ftype = struct.unpack("<IIII", b[:16])
print(f"Mach-O: magic={hex(magic)} cputype={hex(cputype)} filetype={ftype} size={len(b)}")
assert magic == 0xfeedfacf and cputype == 0x100000c
pl = plistlib.load(open(os.path.join(app, "Info.plist"), "rb"))
print("App version:", pl["CFBundleShortVersionString"], "build:", pl["CFBundleVersion"])
for f in ["cmcc_pri.der.pri", "cmcc_sig_common.plist", "cmcc_sig_override.plist", "cmcc_official_base.plist",
          "unicom_pri.der.pri", "telecom_pri.der.pri", "cbn_official_6162.der.pri", "cbn_official_base.plist",
          "cbn_73_fallback.plist",
          "AppIcon60x60@2x.png", "AppIcon60x60@3x.png",
          "cmcc_official_742_clean.plist", "unicom_official_742_clean.plist", "telecom_official_742_clean.plist",
          "LICENSE", "NOTICE.txt", "STATEMENT.md"]:
    assert os.path.isfile(os.path.join(app, f)), "Missing resource: " + f
assert "biglod" in str(pl.get("NSHumanReadableCopyright", "")), "Missing author copyright in Info.plist"
print("All required resources verified in .app bundle.")
PY
