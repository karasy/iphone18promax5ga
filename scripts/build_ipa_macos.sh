#!/usr/bin/env bash
set -euo pipefail

WORK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$WORK"
BUILD="${BUILD_DIR:-$WORK/build}"

CLANG="$(xcrun --sdk iphoneos --find clang)"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
SDK_VER="$(xcrun --sdk iphoneos --show-sdk-version)"
SDK_BUILD="$(xcrun --sdk iphoneos --show-sdk-build-version 2>/dev/null || echo "")"
XCODE_RAW="$(xcodebuild -version 2>/dev/null || true)"
XCODE_VER="$(printf '%s\n' "$XCODE_RAW" | awk '/^Xcode / {print $2}')"
XCODE_BUILD="$(printf '%s\n' "$XCODE_RAW" | awk '/^Build version / {print $3}')"

# Xcode 26.4 -> DTXcode 2640
DTXCODE="$(python3 - "$XCODE_VER" <<'PY'
import sys
parts = (sys.argv[1] or "").split(".")
maj = int(parts[0]) if len(parts) > 0 and parts[0].isdigit() else 26
mnr = int(parts[1]) if len(parts) > 1 and parts[1].isdigit() else 0
pat = int(parts[2]) if len(parts) > 2 and parts[2].isdigit() else 0
print(f"{maj:02d}{mnr}{pat}")
PY
)"

echo "Using clang:   $CLANG"
echo "Using Xcode:   ${XCODE_VER:-unknown} (${XCODE_BUILD:-unknown}, DTXcode=$DTXCODE)"
echo "Using SDK:     $SDK (iOS $SDK_VER, build ${SDK_BUILD:-unknown})"
"$CLANG" --version | head -n 1

OUT="$BUILD/out"
OBJ="$BUILD/obj"
rm -rf "$OUT" "$OBJ"

META_OUT="$(python3 - "$SRC/CBN5GTool/Info.plist" <<'PY'
import os, plistlib, sys
with open(sys.argv[1], "rb") as fp:
    pl = plistlib.load(fp)
ver = os.environ.get("APP_VERSION") or str(pl.get("CFBundleShortVersionString", "1.5.2"))
bld = os.environ.get("APP_BUILD") or str(pl.get("CFBundleVersion", "24"))
exe = str(pl.get("CFBundleExecutable", "CBN5GTool"))
bid = str(pl.get("CFBundleIdentifier", "com.cbn5g.helper.orbitb7636514"))
print(f"{ver}\n{bld}\n{exe}\n{bid}")
PY
)"
APP_VERSION="$(printf '%s\n' "$META_OUT" | sed -n '1p')"
APP_BUILD="$(printf '%s\n' "$META_OUT" | sed -n '2p')"
APP_EXE="$(printf '%s\n' "$META_OUT" | sed -n '3p')"
APP_ID="$(printf '%s\n' "$META_OUT" | sed -n '4p')"

APP="$OUT/Payload/${APP_EXE}.app"
mkdir -p "$APP" "$OBJ"

echo "Building ${APP_EXE} (${APP_ID}) v${APP_VERSION} (build ${APP_BUILD}) with iOS SDK ${SDK_VER}"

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
)

if [[ ! -f "$SDK/usr/include/xpc/xpc.h" ]]; then
  echo "SDK omits <xpc/xpc.h>; enabling minimal stub_include"
  COMMON_FLAGS+=(-I"$SRC/stub_include")
fi

echo "=== Compiling App sources (ARC) ==="
APP_OBJS=()
for name in main CBNTrace AppDelegate UIHelpers SecondaryViewControllers ViewController StandaloneEngine StandaloneEngine+Diagnostics; do
  case "$name" in
    UIHelpers|SecondaryViewControllers|ViewController)
      EXTRA_OPT=(-Oz)
      echo "-> CBN5GTool/${name}.m (-Oz)"
      ;;
    *)
      EXTRA_OPT=(-O2)
      echo "-> CBN5GTool/${name}.m (-O2)"
      ;;
  esac
  "$CLANG" "${COMMON_FLAGS[@]}" "${EXTRA_OPT[@]}" -Werror=unused-property-ivar -fobjc-arc \
    -c "$SRC/CBN5GTool/${name}.m" -o "$OBJ/${name}.o"
  APP_OBJS+=("$OBJ/${name}.o")
done

echo "=== Compiling WQAccess library sources (ARC) ==="
VENDOR_OBJS=()
for name in WQCore WQLocalization WQAccess WQHotdog WQLaunchServices; do
  echo "-> Vendor/WQAccess/${name}.m"
  "$CLANG" "${COMMON_FLAGS[@]}" -fobjc-arc \
    -c "$SRC/Vendor/WQAccess/${name}.m" -o "$OBJ/${name}.o"
  VENDOR_OBJS+=("$OBJ/${name}.o")
done

echo "=== Linking arm64 Mach-O via Apple ld ==="
"$CLANG" \
  -target arm64-apple-ios15.0 \
  -isysroot "$SDK" \
  -Wl,-dead_strip \
  "${APP_OBJS[@]}" "${VENDOR_OBJS[@]}" \
  -framework UIKit -framework Foundation -framework CoreTelephony -framework Security \
  -lsqlite3 -lobjc \
  -o "$APP/${APP_EXE}"

APP_BIN="$APP/${APP_EXE}"
BIN_SIZE_BEFORE="$(wc -c < "$APP_BIN" | tr -d ' ')"
if xcrun --find strip >/dev/null 2>&1; then
  xcrun strip -x "$APP_BIN"
  BIN_SIZE_AFTER="$(wc -c < "$APP_BIN" | tr -d ' ')"
  echo "Stripped local symbols (xcrun strip -x): ${BIN_SIZE_BEFORE} -> ${BIN_SIZE_AFTER} bytes (delta $((BIN_SIZE_AFTER - BIN_SIZE_BEFORE)) B)"
else
  echo "xcrun strip not found; skipping strip (size: ${BIN_SIZE_BEFORE} bytes)"
fi

chmod 0755 "$APP_BIN"

python3 - "$SRC/CBN5GTool/Info.plist" "$APP/Info.plist" "$APP_EXE" "$APP_ID" "$APP_VERSION" "$APP_BUILD" "$SDK_VER" "$SDK_BUILD" "$DTXCODE" "$XCODE_BUILD" <<'PY'
import plistlib, sys
src, dst, exe, bid, ver, bld, sdk_ver, sdk_bld, dtxcode, xbuild = sys.argv[1:11]
with open(src, "rb") as fp:
    d = plistlib.load(fp)
d["CFBundleExecutable"] = exe
d["CFBundleIdentifier"] = bid
d["CFBundleShortVersionString"] = ver
d["CFBundleVersion"] = bld
d["MinimumOSVersion"] = "15.0"
d["DTPlatformName"] = "iphoneos"
d["DTPlatformVersion"] = sdk_ver
d["DTSDKName"] = f"iphoneos{sdk_ver}"
if sdk_bld:
    d["DTSDKBuild"] = sdk_bld
    d["DTPlatformBuild"] = sdk_bld
if dtxcode:
    d["DTXcode"] = dtxcode
if xbuild:
    d["DTXcodeBuild"] = xbuild
with open(dst, "wb") as fp:
    plistlib.dump(d, fp, fmt=plistlib.FMT_XML)
PY

printf "APPL????" > "$APP/PkgInfo"

python3 - "$SRC/Resources" "$SRC" "$APP" <<'PY'
import os, shutil, sys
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
print(f"Copied resources and legal notices: {len(copied)}")
PY

if [[ -d "$SRC/CBN5GTool/Assets.xcassets" ]] && xcrun --find actool >/dev/null 2>&1; then
  echo "=== Compiling Assets.xcassets (Light/Dark/Tinted AppIcon) ==="
  xcrun actool "$SRC/CBN5GTool/Assets.xcassets" \
    --compile "$APP" \
    --platform iphoneos \
    --target-device iphone \
    --optimization space \
    --minimum-deployment-target 15.0 \
    --app-icon AppIcon \
    --output-partial-info-plist "$OBJ/assetcatalog_info.plist" >/dev/null
  python3 - "$APP/Info.plist" "$OBJ/assetcatalog_info.plist" <<'PY'
import os, plistlib, sys
dst, ac_plist = sys.argv[1:3]
if os.path.isfile(ac_plist):
    with open(dst, "rb") as fp:
        d = plistlib.load(fp)
    with open(ac_plist, "rb") as fp:
        ac = plistlib.load(fp)
    d.update(ac)
    with open(dst, "wb") as fp:
        plistlib.dump(d, fp, fmt=plistlib.FMT_XML)
PY
fi

IPA_NAME="Operator5GA_${APP_VERSION}_b${APP_BUILD}_sdk${SDK_VER}_unsigned.ipa"
IPA_OUT="$BUILD/$IPA_NAME"

IPA_SHA256="$(python3 - "$OUT" "$IPA_OUT" "$APP_EXE" <<'PY'
import hashlib, os, sys, zipfile
out_dir, out_ipa, exe_name = sys.argv[1:4]
with zipfile.ZipFile(out_ipa, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for root, dirs, files in os.walk(os.path.join(out_dir, "Payload")):
        dirs.sort()
        for f in sorted(files):
            full = os.path.join(root, f)
            arc = os.path.relpath(full, out_dir).replace(os.sep, "/")
            zi = zipfile.ZipInfo.from_file(full, arc)
            zi.create_system = 3
            zi.external_attr = (0o755 if f == exe_name else 0o644) << 16
            with open(full, "rb") as fp:
                zf.writestr(zi, fp.read(), compress_type=zipfile.ZIP_DEFLATED)
with open(out_ipa, "rb") as fp:
    data = fp.read()
print(hashlib.sha256(data).hexdigest())
PY
)"

IPA_SIZE="$(wc -c < "$IPA_OUT" | tr -d ' ')"

echo "=== Verifying Mach-O, bundle, permissions, and unsigned status ==="
otool -l "$APP/${APP_EXE}" | grep -A 4 "LC_BUILD_VERSION" || true
python3 - "$APP" "$IPA_OUT" "$APP_EXE" "$APP_ID" "$APP_VERSION" "$APP_BUILD" <<'PY'
import os, plistlib, struct, sys, zipfile
app, ipa_path, exe_name, expected_id, expected_ver, expected_bld = sys.argv[1:7]

with open(os.path.join(app, exe_name), "rb") as fp:
    b = fp.read()
magic, cputype, cpusub, ftype, ncmds = struct.unpack("<IIIII", b[:20])
print(f"Mach-O: magic={hex(magic)} cputype={hex(cputype)} cpusub={cpusub} filetype={ftype} ncmds={ncmds} size={len(b)}")
assert magic == 0xfeedfacf and cputype == 0x100000c and ftype == 2

with open(os.path.join(app, "Info.plist"), "rb") as fp:
    pl = plistlib.load(fp)
print(f"Info.plist: id={pl.get('CFBundleIdentifier')} version={pl.get('CFBundleShortVersionString')} build={pl.get('CFBundleVersion')} sdk={pl.get('DTSDKName')} xcode={pl.get('DTXcode')}")
assert pl.get("CFBundleIdentifier") == expected_id
assert str(pl.get("CFBundleShortVersionString")) == expected_ver
assert str(pl.get("CFBundleVersion")) == expected_bld
assert "UILaunchScreen" in pl

assert "biglod" in str(pl.get("NSHumanReadableCopyright", "")), "Missing author copyright in Info.plist"

required = [
    "cmcc_pri.der.pri",
    "cmcc_sig_common.plist",
    "cmcc_sig_override.plist",
    "cmcc_official_base.plist",
    "unicom_pri.der.pri",
    "cuniq_bundle_carrier.plist",
    "cuniq_bundle_info.plist",
    "cuniq_bundle_root_override.plist",
    "cuniq_pri.der.pri",
    "cuniq_sig_common.plist",
    "cuniq_sig_override.plist",
    "cuniq_official_742_clean.plist",
    "singtel_bundle_carrier.plist",
    "singtel_bundle_info.plist",
    "singtel_bundle_root_override.plist",
    "singtel_pri.der.pri",
    "singtel_sig_common.plist",
    "singtel_sig_override.plist",
    "singtel_official_742_clean.plist",
    "telecom_pri.der.pri",
    "cbn_official_6162.der.pri",
    "cbn_official_base.plist",
    "cbn_73_fallback.plist",
    "AppIcon60x60@2x.png",
    "AppIcon60x60@3x.png",
    "cmcc_official_742_clean.plist",
    "unicom_official_742_clean.plist",
    "telecom_official_742_clean.plist",
    "LICENSE",
    "NOTICE.txt",
    "STATEMENT.md",
]
for req in required:
    assert os.path.isfile(os.path.join(app, req)), f"Missing resource in .app: {req}"

with zipfile.ZipFile(ipa_path, "r") as zf:
    names = zf.namelist()
    exe_arc = f"Payload/{exe_name}.app/{exe_name}"
    assert exe_arc in names
    for req in required:
        assert f"Payload/{exe_name}.app/{req}" in names, f"Missing {req}"
    exe_mode = (zf.getinfo(exe_arc).external_attr >> 16) & 0o777
    assert exe_mode == 0o755
    forbidden = [n for n in names if "_CodeSignature" in n or n.endswith((".mobileprovision", ".pem", ".p12", ".key"))]
    assert not forbidden, f"Unexpected signing files: {forbidden}"
    print(f"IPA verified: {len(names)} entries, {exe_arc} mode={oct(exe_mode)}, unsigned=true")
PY

echo "=== Build succeeded ==="
echo "IPA:    $IPA_OUT"
echo "Size:   $IPA_SIZE bytes"
echo "SHA256: $IPA_SHA256"

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  {
    echo "ipa_name=$IPA_NAME"
    echo "ipa_path=$IPA_OUT"
    echo "ipa_size=$IPA_SIZE"
    echo "ipa_sha256=$IPA_SHA256"
    echo "app_version=$APP_VERSION"
    echo "app_build=$APP_BUILD"
    echo "sdk_version=$SDK_VER"
  } >> "$GITHUB_OUTPUT"
fi
