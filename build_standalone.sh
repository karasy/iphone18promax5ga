#!/bin/bash
set -euo pipefail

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
APP_SRCS=(main CBNTrace AppDelegate UIHelpers SecondaryViewControllers ViewController StandaloneEngine StandaloneEngine+Diagnostics)
APP_OBJS=()
for name in "${APP_SRCS[@]}"; do
  case "$name" in
    UIHelpers|SecondaryViewControllers|ViewController)
      EXTRA_OPT=(-Oz)
      echo "-> $name.m (-Oz)"
      ;;
    *)
      EXTRA_OPT=(-O2)
      echo "-> $name.m (-O2)"
      ;;
  esac
  "$LLVM" "${COMMON_FLAGS[@]}" "${EXTRA_OPT[@]}" -Werror=unused-property-ivar -fobjc-arc -c "$SRC/CBN5GTool/$name.m" -o "$OBJ/$name.o"
  APP_OBJS+=("$OBJ/$name.o")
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
  -Wl,-S \
  "${APP_OBJS[@]}" \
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
d["CFBundleShortVersionString"] = "1.5.2"
d["CFBundleVersion"] = "24"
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
    if f.endswith(".der.pri.b64"):
        # Binary .pri assets are stored base64-encoded so they can be pushed
        # through the text-only GitHub connector; decode into the bundle.
        import base64 as _b64
        out_name = f[:-4]
        with open(os.path.join(res_src, f), "rb") as _fp:
            _data = _b64.b64decode(_fp.read())
        with open(os.path.join(app, out_name), "wb") as _fp:
            _fp.write(_data)
        copied.append(out_name)
    elif f.endswith((".plist", ".der.pri", ".jpg", ".png")):
        shutil.copy2(os.path.join(res_src, f), os.path.join(app, f))
        copied.append(f)
for f in ("LICENSE", "NOTICE.txt", "STATEMENT.md"):
    shutil.copy2(os.path.join(repo_src, f), os.path.join(app, f))
    copied.append(f)
print("Copied resources and legal notices:", len(copied), copied)
PY

IPA_OUT="$BUILD/运营商5GA助手_1.5.2_unsigned.ipa"
python3 - "$OUT" "$IPA_OUT" <<'PY'
import sys, zipfile, os, hashlib
out_dir, out_ipa = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out_ipa, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for r, ds, fs in os.walk(os.path.join(out_dir, "Payload")):
        for f in sorted(fs):
            full = os.path.join(r, f)
            arc = os.path.relpath(full, out_dir).replace(os.sep, "/")
            zi = zipfile.ZipInfo.from_file(full, arc)
            zi.create_system = 3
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
assert pl["CFBundleShortVersionString"] == "1.5.2" and pl["CFBundleVersion"] == "24"
for f in ["cmcc_pri.der.pri", "cmcc_sig_common.plist", "cmcc_sig_override.plist", "cmcc_official_base.plist",
          "unicom_pri.der.pri", "cuniq_bundle_carrier.plist", "cuniq_bundle_info.plist",
          "cuniq_bundle_root_override.plist", "cuniq_pri.der.pri", "cuniq_sig_common.plist",
          "cuniq_sig_override.plist", "cuniq_official_742_clean.plist",
          "singtel_bundle_carrier.plist", "singtel_bundle_info.plist",
          "singtel_bundle_root_override.plist", "singtel_pri.der.pri",
          "singtel_sig_common.plist", "singtel_sig_override.plist", "singtel_official_742_clean.plist",
          "telecom_pri.der.pri", "cbn_official_6162.der.pri", "cbn_official_base.plist",
          "cbn_73_fallback.plist",
          "AppIcon60x60@2x.png", "AppIcon60x60@3x.png",
          "cmcc_official_742_clean.plist", "unicom_official_742_clean.plist", "telecom_official_742_clean.plist",
          "LICENSE", "NOTICE.txt", "STATEMENT.md"]:
    assert os.path.isfile(os.path.join(app, f)), "Missing resource: " + f
assert "biglod" in str(pl.get("NSHumanReadableCopyright", "")), "Missing author copyright in Info.plist"
print("All required resources verified in .app bundle.")
PY
