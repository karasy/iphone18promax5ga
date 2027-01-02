#!/usr/bin/env python3
"""Repository invariant checker for Operator 5GA Helper (stdlib only)."""
import base64
import hashlib
import os
import plistlib
import re
import struct
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CBN_DIR = os.path.join(REPO_ROOT, "CBN5GTool")
RES_DIR = os.path.join(REPO_ROOT, "Resources")


def strip_comments_and_strings(text: str) -> str:
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            while i < n and text[i] != "\n":
                i += 1
        elif c == "/" and i + 1 < n and text[i + 1] == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
        elif c == '"':
            i += 1
            while i < n:
                if text[i] == "\\":
                    i += 2
                elif text[i] == '"':
                    i += 1
                    break
                else:
                    i += 1
        elif c == "'":
            i += 1
            while i < n:
                if text[i] == "\\":
                    i += 2
                elif text[i] == "'":
                    i += 1
                    break
                else:
                    i += 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


def check_plists() -> None:
    paths = [os.path.join(CBN_DIR, "Info.plist")] + sorted(
        os.path.join(RES_DIR, f) for f in os.listdir(RES_DIR) if f.endswith(".plist")
    )
    for p in paths:
        with open(p, "rb") as fp:
            plistlib.load(fp)
    print(f"[OK] Validated {len(paths)} plist files")


def check_carrier_invariants() -> None:
    expected = {
        "cbn_official_base.plist": (None, "NRCA"),
        "cbn_73_fallback.plist": (None, "NRCA"),
        "cmcc_official_742_clean.plist": (None, "NRCA"),
        "cmcc_official_base.plist": (None, "NRCA"),
        "cuniq_official_742_clean.plist": (None, "NRCA"),
        "singtel_official_742_clean.plist": (None, "NRPlus"),
        "unicom_official_742_clean.plist": (None, "NRCA"),
        "unicom_official_base.plist": (None, "NRCA"),
        "telecom_official_742_clean.plist": ("ims.mnc011.mcc460.3gppnetwork.org", "NRCA"),
        "telecom_official_base.plist": (None, "NRCA"),
    }
    for fn, (exp_sim, exp_ind) in expected.items():
        with open(os.path.join(RES_DIR, fn), "rb") as fp:
            d = plistlib.load(fp)
        assert d.get("Show5GStandaloneSwitch") is True, f"{fn}: Show5GStandaloneSwitch != True"
        assert d.get("Enable5GStandaloneByDefault") is True, f"{fn}: Enable5GStandaloneByDefault != True"
        assert d.get("ShowVoNRSwitch") is True, f"{fn}: ShowVoNRSwitch != True"
        assert d.get("SupportsVoNR") is True, f"{fn}: SupportsVoNR != True"
        assert d.get("DataIndicatorOverrideForNRMmwave") == exp_ind, f"{fn}: indicator != {exp_ind!r}"
        got_sim = (d.get("IMSConfig", {}).get("SIM") or {}).get("CarrierDomain")
        assert got_sim == exp_sim, f"{fn}: IMSConfig.SIM.CarrierDomain={got_sim!r}, expected {exp_sim!r}"

    with open(os.path.join(RES_DIR, "cbn_official_base.plist"), "rb") as fp:
        cbn = plistlib.load(fp)
    ims_keys = set(cbn.get("IMSConfig", {}).keys())
    required_cbn_ims = {"ConferenceCalling", "Media", "SMS", "Signaling", "Voice", "XCAP"}
    assert required_cbn_ims.issubset(ims_keys), f"cbn_official_base.plist missing IMSConfig keys: {required_cbn_ims - ims_keys}"
    print(f"[OK] Verified {len(expected)} overlay bases (SA=True, VoNR=True, indicator exact, IMSConfig.SIM exact, CBN IMSConfig complete)")


def check_objc_and_sha_pins() -> None:
    for fn in sorted(os.listdir(CBN_DIR)):
        if not fn.endswith((".h", ".m")):
            continue
        with open(os.path.join(CBN_DIR, fn), "r", encoding="utf-8") as fp:
            src = fp.read()
        stripped = strip_comments_and_strings(src)
        stack = []
        pairs = {")": "(", "]": "[", "}": "{"}
        for ch in stripped:
            if ch in "([{":
                stack.append(ch)
            elif ch in ")]}":
                assert stack and stack[-1] == pairs[ch], f"{fn}: unbalanced {ch}"
                stack.pop()
        assert not stack, f"{fn}: unclosed delimiters {stack}"

    with open(os.path.join(CBN_DIR, "StandaloneEngine.h"), "r", encoding="utf-8") as fp:
        hdr = fp.read()
    with open(os.path.join(CBN_DIR, "StandaloneEngine.m"), "r", encoding="utf-8") as fp:
        eng = fp.read()
    eng_all = eng
    for extra in ("StandaloneEngine+Diagnostics.m",):
        ep = os.path.join(CBN_DIR, extra)
        if os.path.isfile(ep):
            with open(ep, "r", encoding="utf-8") as fp:
                eng_all += "\n" + fp.read()

    ui_all = ""
    for fn in sorted(os.listdir(CBN_DIR)):
        if fn.endswith(".m") and not fn.startswith("StandaloneEngine"):
            with open(os.path.join(CBN_DIR, fn), "r", encoding="utf-8") as fp:
                ui_all += "\n" + fp.read()

    for m in re.findall(r"^[-+]\s*\([^)]+\)\s*([A-Za-z_][A-Za-z0-9_]*)(?::|;)", hdr, re.M):
        pat = rf"^[-+]\s*\([^)]+\)\s*{re.escape(m)}(?:\s*:|\s*\{{)"
        assert re.search(pat, eng_all, re.M), f"StandaloneEngine.h method {m} missing in .m"

    norm_defs = re.findall(r"^static NSString \*SA_NormalizePrivateVar\(", eng_all, re.M)
    assert len(norm_defs) == 1, f"Expected 1 SA_NormalizePrivateVar definition, found {len(norm_defs)}"
    assert len(re.findall(r"^NSData \*SA_LoadAndVerifyBundledAsset\(", eng_all, re.M)) == 1, (
        "Expected SA_LoadAndVerifyBundledAsset helper"
    )
    assert len(re.findall(r"^static NSString \*SA_ExtractOverlayVersion\(", eng_all, re.M)) == 1, (
        "Expected SA_ExtractOverlayVersion helper"
    )
    assert '@[@"73.0", @"74.0", @"74.0.2"]' in eng_all, "Expected ensured overlay list to cover 73.0, 74.0, and 74.0.2"
    assert "if (writeErrs.count > 0)" in eng_all, "restoreFromSnapshotDirUnlocked: must surface write errors"
    assert "restoreOfficialCleanFallbackForCarrierType:" in eng_all, "Missing official fallback restore"
    assert "deepResetCarrierForType:" in eng_all, "Missing deep reset method"
    assert "cleanupOldAutoBackupsKeepRecent:" in eng_all, "Missing auto snapshot cleanup method"
    assert "verifyBundledAssets" in eng_all, "Missing bundled asset self-check method"
    assert "onOfficialFallbackTapped:" in ui_all, "Missing official fallback UI entry"
    assert "onCleanupAutoBackupsTapped" in ui_all, "Missing cleanup UI entry"

    all_m = eng_all + "\n" + ui_all
    assert "ws->" not in all_m, "Unsafe weak-self ivar dereference (ws->) found in CBN5GTool/*.m"
    assert not re.search(r"@available\b|__builtin_available\b", all_m), (
        "Avoid @available/__builtin_available (requires libclang_rt.ios.a under Linux clang-17)"
    )
    assert not re.search(r"\b(CGPointZero|CGSizeZero|CGRectZero)\b", all_m), (
        "Avoid CGPointZero/CGSizeZero/CGRectZero (CoreGraphics is not linked; use CGPointMake/CGSizeMake/CGRectMake)"
    )
    assert "startUsbPolling" not in all_m and "task.json" not in all_m, "USB remote-command polling must stay removed"
    assert "sponsor_banner" not in ui_all and "donate_qr" not in ui_all and "DonateViewController" not in ui_all and "xgkjgsm" not in ui_all, "Donation/sponsor UI must stay removed"
    assert "lockipcc" not in all_m.lower(), "Unexpected LockIPCC reference in source"
    assert "广电5GA助手" not in all_m, "Legacy app name 广电5GA助手 found"
    assert "initForOpeningContentTypes" not in ui_all, "Avoid raw objc_msgSend on initForOpeningContentTypes (ARC ownership UB)"
    assert "SA_NormalizePrivateVar(dir)" in eng_all, "SA_PrepareDirWritable must normalize dir with SA_NormalizePrivateVar"
    assert 'roamMatch = ([pn containsString:@"NonPublicNetwork.bundle/"] && [pn hasSuffix:@".der.pri"] && pv.length > 0' in eng_all, (
        "roamMatch must verify pv.length > 0"
    )

    sels = sorted(set(re.findall(r"@selector\(([A-Za-z_][A-Za-z0-9_:]*)\)", ui_all)))
    for sel in sels:
        head = sel.split(":")[0]
        pat = rf"^[-+]\s*\([^)]+\)\s*{re.escape(head)}(?:\s*:|\s*\{{)"
        assert re.search(pat, ui_all, re.M), f"UI sources missing selector impl: {sel}"

    consts = dict(re.findall(r'static NSString \* const (k\w+SHA)\s*=\s*@"([0-9a-f]{64})";', eng))
    asset_pairs = re.findall(r'@"src":\s*@"([^"]+)"[^}]*@"sha":\s*(?:@"([0-9a-f]{64})"|(k\w+SHA))', eng)
    assert len(asset_pairs) >= 20, f"Unexpectedly few SHA-pinned assets: {len(asset_pairs)}"
    for fn, hexsha, kname in asset_pairs:
        want = hexsha or consts[kname]
        _path = os.path.join(RES_DIR, fn)
        if not os.path.exists(_path) and os.path.exists(_path + ".b64"):
            with open(_path + ".b64", "rb") as fp:
                got = hashlib.sha256(base64.b64decode(fp.read())).hexdigest()
        else:
            with open(_path, "rb") as fp:
                got = hashlib.sha256(fp.read()).hexdigest()
        assert got == want, f"SHA-256 mismatch for {fn}: got={got} want={want}"

    print(
        f"[OK] ObjC checks passed (delimiters, .h/.m parity, {len(sels)} selectors, "
        f"{len(asset_pairs)} SHA-256 pinned assets, zero ws->, zero @available)"
    )


def check_images_and_versions() -> None:
    for fn in ("donate_qr.jpg", "donate_wechat.jpg", "sponsor_banner.jpg"):
        assert not os.path.exists(os.path.join(RES_DIR, fn)), f"Donation/sponsor image must not be bundled: {fn}"

    for fn, exp_w, exp_h in (("AppIcon60x60@2x.png", 120, 120), ("AppIcon60x60@3x.png", 180, 180)):
        with open(os.path.join(RES_DIR, fn), "rb") as fp:
            hdr = fp.read(29)
        assert hdr[:8] == b"\x89PNG\r\n\x1a\n" and hdr[12:16] == b"IHDR", f"{fn} is not a valid PNG"
        w, h, bit_depth, color_type = struct.unpack(">IIBB", hdr[16:26])
        assert (w, h) == (exp_w, exp_h), f"{fn}: size={w}x{h}, expected {exp_w}x{exp_h}"
        assert color_type == 2 and bit_depth == 8, f"{fn}: expected 8-bit RGB (no alpha), got depth={bit_depth} type={color_type}"

    with open(os.path.join(CBN_DIR, "Info.plist"), "rb") as fp:
        info = plistlib.load(fp)
    assert info.get("CFBundleLocalizations") == ["zh_CN"], "Info.plist missing CFBundleLocalizations=['zh_CN']"
    icon_files = ((info.get("CFBundleIcons") or {}).get("CFBundlePrimaryIcon") or {}).get("CFBundleIconFiles")
    assert icon_files == ["AppIcon60x60"], f"Info.plist CFBundleIconFiles mismatch: {icon_files}"
    ver = str(info["CFBundleShortVersionString"])
    bld = str(info["CFBundleVersion"])

    with open(os.path.join(REPO_ROOT, "build_standalone.sh"), "r", encoding="utf-8") as fp:
        bsh = fp.read()
    assert f'd["CFBundleShortVersionString"] = "{ver}"' in bsh, "build_standalone.sh version mismatch"
    assert f'd["CFBundleVersion"] = "{bld}"' in bsh, "build_standalone.sh build mismatch"
    assert f'pl["CFBundleShortVersionString"] == "{ver}"' in bsh, "build_standalone.sh assert version mismatch"
    assert f'pl["CFBundleVersion"] == "{bld}"' in bsh, "build_standalone.sh assert build mismatch"
    assert '"${APP_OBJS[@]}"' in bsh and "StandaloneEngine+Diagnostics" in bsh and "SecondaryViewControllers" in bsh and "UIHelpers" in bsh, (
        "build_standalone.sh must link all App objects via APP_OBJS"
    )

    with open(os.path.join(REPO_ROOT, "scripts", "build_ipa_linux.sh"), "r", encoding="utf-8") as fp:
        lsh = fp.read()
    assert '"donate_wechat.jpg"' not in lsh and '"donate_qr.jpg"' not in lsh and '"sponsor_banner.jpg"' not in lsh, "build_ipa_linux.sh must not require donation/sponsor images"
    assert f'CFBundleShortVersionString", "{ver}"' in lsh and f'CFBundleVersion", "{bld}"' in lsh, "build_ipa_linux.sh fallback version/build mismatch"

    with open(os.path.join(REPO_ROOT, "scripts", "build_ipa_macos.sh"), "r", encoding="utf-8") as fp:
        msh = fp.read()
    assert f'CFBundleShortVersionString", "{ver}"' in msh and f'CFBundleVersion", "{bld}"' in msh, "build_ipa_macos.sh fallback version/build mismatch"
    assert "NSHumanReadableCopyright" in msh, "build_ipa_macos.sh missing NSHumanReadableCopyright assertion"
    assert '"donate_wechat.jpg"' not in msh and '"donate_qr.jpg"' not in msh and '"sponsor_banner.jpg"' not in msh, "build_ipa_macos.sh must not require donation/sponsor images"
    assert '"donate_qr.jpg"' not in bsh and '"sponsor_banner.jpg"' not in bsh, "build_standalone.sh must not require donation/sponsor images"
    assert "NSPhotoLibraryAddUsageDescription" not in info, "Photo-library permission must stay removed with donation UI"

    with open(os.path.join(CBN_DIR, "StandaloneEngine.m"), "r", encoding="utf-8") as fp:
        eng_ver_src = fp.read()
    assert f'v.length ? v : @"{ver}"' in eng_ver_src and f'b.length ? b : @"{bld}"' in eng_ver_src, (
        "StandaloneEngine.m appVersionShort/appBuildString fallback version/build mismatch"
    )

    print(f"[OK] No donation/sponsor images & versions aligned: v{ver} (build {bld})")


def check_no_secrets() -> None:
    bad_ext = (".pem", ".p12", ".key", ".mobileprovision")
    bad_hits = []
    for root, dirs, files in os.walk(REPO_ROOT):
        dirs[:] = [d for d in dirs if d not in (".git", "build", ".build", "out")]
        if "_CodeSignature" in dirs:
            bad_hits.append(os.path.join(root, "_CodeSignature"))
        for fn in files:
            if fn.endswith(bad_ext) or fn.endswith("_signed.ipa"):
                bad_hits.append(os.path.join(root, fn))
    assert not bad_hits, f"Forbidden signing artifacts in repo: {bad_hits}"
    print("[OK] Zero signing secrets or signed IPAs in workspace")


def main() -> int:
    check_plists()
    check_carrier_invariants()
    check_objc_and_sha_pins()
    check_images_and_versions()
    check_no_secrets()
    print("[PASS] All repository checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
