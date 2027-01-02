#!/usr/bin/env bash
set -euo pipefail

WORK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$WORK"
BUILD="${BUILD_DIR:-$WORK/build}"
TOOLCHAIN="${TOOLCHAIN_DIR:-$WORK/toolchain}"

# Align with build_standalone.sh defaults; allow overriding via env in CI.
LLVM="${LLVM_CLANG:-$TOOLCHAIN/llvm17/bin/clang}"
LLD_DIR="${LLD_DIR:-$TOOLCHAIN/darwin_bin}"
SDK="${IOS_SDK:-$TOOLCHAIN/sdks/iPhoneOS16.5.sdk}"
if [[ ! -d "$SDK" && -d "$TOOLCHAIN/iPhoneOS16.5.sdk" ]]; then
  SDK="$TOOLCHAIN/iPhoneOS16.5.sdk"
fi

if [[ ! -x "$LLVM" ]]; then
  echo "Error: clang-17 not found at $LLVM" >&2
  exit 1
fi
if [[ ! -d "$SDK" ]]; then
  echo "Error: iPhoneOS16.5.sdk not found at $SDK" >&2
  exit 1
fi

BUILTIN_INC="${BUILTIN_INC:-$("$LLVM" -print-resource-dir)/include}"

echo "Using clang:   $LLVM"
echo "Using lld dir: $LLD_DIR"
echo "Using SDK:     $SDK"
echo "Using builtin: $BUILTIN_INC"
"$LLVM" --version | head -n 1

OUT="$BUILD/out"
OBJ="$BUILD/obj"
rm -rf "$OUT" "$OBJ"

# Read version metadata directly from Info.plist so this script works across builds (e.g. build 13 & build 14).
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

echo "Building ${APP_EXE} (${APP_ID}) v${APP_VERSION} (build ${APP_BUILD})"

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
  -isystem "$BUILTIN_INC"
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
  "$LLVM" "${COMMON_FLAGS[@]}" "${EXTRA_OPT[@]}" -Werror=unused-property-ivar -fobjc-arc \
    -c "$SRC/CBN5GTool/${name}.m" -o "$OBJ/${name}.o"
  APP_OBJS+=("$OBJ/${name}.o")
done

echo "=== Compiling WQAccess library sources (ARC) ==="
VENDOR_OBJS=()
for name in WQCore WQLocalization WQAccess WQHotdog WQLaunchServices; do
  echo "-> Vendor/WQAccess/${name}.m"
  "$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc \
    -c "$SRC/Vendor/WQAccess/${name}.m" -o "$OBJ/${name}.o"
  VENDOR_OBJS+=("$OBJ/${name}.o")
done

echo "=== Linking arm64 Mach-O via ld64.lld ==="
PATH="$LLD_DIR:$PATH" "$LLVM" \
  -target arm64-apple-ios15.0 \
  -isysroot "$SDK" \
  -fuse-ld=lld -B"$LLD_DIR" \
  -Wl,-platform_version,ios,15.0,16.5 \
  -Wl,-dead_strip \
  -Wl,-S \
  "${APP_OBJS[@]}" "${VENDOR_OBJS[@]}" \
  -framework UIKit -framework Foundation -framework CoreTelephony -framework Security \
  -lsqlite3 -lobjc -lSystem \
  -o "$APP/${APP_EXE}"

APP_BIN="$APP/${APP_EXE}"
BIN_SIZE_BEFORE="$(wc -c < "$APP_BIN" | tr -d ' ')"
LLVM_STRIP=""
if command -v llvm-strip-17 >/dev/null 2>&1; then
  LLVM_STRIP="$(command -v llvm-strip-17)"
elif command -v llvm-strip >/dev/null 2>&1; then
  LLVM_STRIP="$(command -v llvm-strip)"
fi
if [[ -n "$LLVM_STRIP" ]]; then
  if "$LLVM_STRIP" -x "$APP_BIN" 2>/dev/null; then
    BIN_SIZE_AFTER="$(wc -c < "$APP_BIN" | tr -d ' ')"
    echo "Stripped local symbols ($LLVM_STRIP -x): ${BIN_SIZE_BEFORE} -> ${BIN_SIZE_AFTER} bytes (delta $((BIN_SIZE_AFTER - BIN_SIZE_BEFORE)) B)"
  else
    echo "$LLVM_STRIP -x unsupported for this Mach-O target; kept -Wl,-S output (${BIN_SIZE_BEFORE} bytes)"
  fi
else
  echo "llvm-strip-17/llvm-strip not found; relying on -Wl,-S only (${BIN_SIZE_BEFORE} bytes)"
fi

chmod 0755 "$APP_BIN"

python3 - "$SRC/CBN5GTool/Info.plist" "$APP/Info.plist" "$APP_EXE" "$APP_ID" "$APP_VERSION" "$APP_BUILD" <<'PY'
import plistlib, sys
src, dst, exe, bid, ver, bld = sys.argv[1:7]
with open(src, "rb") as fp:
    d = plistlib.load(fp)
d["CFBundleExecutable"] = exe
d["CFBundleIdentifier"] = bid
d["CFBundleShortVersionString"] = ver
d["CFBundleVersion"] = bld
d["MinimumOSVersion"] = "15.0"
d["DTPlatformName"] = "iphoneos"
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

IPA_NAME="Operator5GA_${APP_VERSION}_b${APP_BUILD}_unsigned.ipa"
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
python3 - "$APP" "$IPA_OUT" "$APP_EXE" "$APP_ID" "$APP_VERSION" "$APP_BUILD" <<'PY'
import os, plistlib, struct, sys, zipfile
app, ipa_path, exe_name, expected_id, expected_ver, expected_bld = sys.argv[1:7]

with open(os.path.join(app, exe_name), "rb") as fp:
    b = fp.read()
magic, cputype, cpusub, ftype, ncmds = struct.unpack("<IIIII", b[:20])
print(f"Mach-O: magic={hex(magic)} cputype={hex(cputype)} cpusub={cpusub} filetype={ftype} ncmds={ncmds} size={len(b)}")
assert magic == 0xfeedfacf, f"Unexpected Mach-O magic: {hex(magic)}"
assert cputype == 0x100000c, f"Unexpected cputype (expected arm64): {hex(cputype)}"
assert ftype == 2, f"Unexpected filetype (expected MH_EXECUTE=2): {ftype}"

with open(os.path.join(app, "Info.plist"), "rb") as fp:
    pl = plistlib.load(fp)
print(f"Info.plist: id={pl.get('CFBundleIdentifier')} version={pl.get('CFBundleShortVersionString')} build={pl.get('CFBundleVersion')}")
assert pl.get("CFBundleIdentifier") == expected_id
assert str(pl.get("CFBundleShortVersionString")) == expected_ver
assert str(pl.get("CFBundleVersion")) == expected_bld
assert "UILaunchScreen" in pl, "Missing UILaunchScreen"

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
for f in required:
    assert os.path.isfile(os.path.join(app, f)), f"Missing resource: {f}"
assert "biglod" in str(pl.get("NSHumanReadableCopyright", "")), "Missing author copyright in Info.plist"

with zipfile.ZipFile(ipa_path, "r") as zf:
    names = zf.namelist()
    exe_arc = f"Payload/{exe_name}.app/{exe_name}"
    assert exe_arc in names, f"Missing executable in IPA: {exe_arc}"
    exe_mode = (zf.getinfo(exe_arc).external_attr >> 16) & 0o777
    assert exe_mode == 0o755, f"Unexpected executable mode: {oct(exe_mode)}"
    forbidden = [n for n in names if "_CodeSignature" in n or n.endswith((".mobileprovision", ".pem", ".p12", ".key"))]
    assert not forbidden, f"Unexpected signing files in unsigned IPA: {forbidden}"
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
  } >> "$GITHUB_OUTPUT"
fi
