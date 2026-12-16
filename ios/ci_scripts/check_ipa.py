#!/usr/bin/env python3
"""Checks a built .ipa for the mistakes that make the app quit as it starts.

The cloud build (codemagic.yaml) runs this after `flutter build ipa` and
before anything is uploaded. It looks at what was actually built, not at the
sources:

  * Info.plist: no build setting left unresolved, a well-formed
    GADApplicationIdentifier (the ad software ends the app without one), the
    tracking usage text, the SKAdNetwork list, the launch screen, the scene
    manifest, and the bundle identifier, version and build number asked for.
  * The app folder and the executable carry the name asked for
    (WORDRIS_PRODUCT_NAME in ios/AppIdentity.xcconfig), not the one every
    Flutter project starts with.
  * The bundled copy of ios/AdIdentity.xcconfig, which the game reads its ad
    units from, names the same ad app as Info.plist.
  * The executable and the embedded frameworks: every framework they need
    from the app is in the app, and none needs a system framework that the
    oldest supported iOS does not have.

Only Python's standard library is used, so the same script runs on the build
machine and in the tests (test/ios_package_check_test.dart).

Usage:
  check_ipa.py <path to .ipa> [--bundle-id ID] [--build-number N] [--version V]
               [--product-name NAME]

When WORDRIS_ADMOB_APP_ID is set, the built identifier must be that one. The
identifiers are never printed.
"""

import argparse
import os
import plistlib
import re
import struct
import sys
import zipfile

APP_ID = re.compile(r"^ca-app-pub-\d{16}~\d{10}$")
AD_UNIT = re.compile(r"^ca-app-pub-\d{16}/\d{10}$")
TEST_PUBLISHER = "ca-app-pub-3940256099942544"
AD_IDENTITY_ASSET = "Frameworks/App.framework/flutter_assets/ios/AdIdentity.xcconfig"

# System frameworks that came after the oldest iOS the app supports, with the
# first iOS that has them. A binary that needs one of these outright (not
# weakly) cannot be loaded on an older iOS: the app ends before any of its
# own code runs.
NEWER_SYSTEM_FRAMEWORKS = {
    "MarketplaceKit": (17, 4),
}

LC_REQ_DYLD = 0x80000000
LC_LOAD_DYLIB = 0x0C
LC_LOAD_WEAK_DYLIB = 0x18 | LC_REQ_DYLD
LC_REEXPORT_DYLIB = 0x1F | LC_REQ_DYLD
LC_LOAD_UPWARD_DYLIB = 0x23 | LC_REQ_DYLD
REQUIRED_LOADS = {LC_LOAD_DYLIB, LC_REEXPORT_DYLIB, LC_LOAD_UPWARD_DYLIB}


def dylibs(binary):
    """The libraries a Mach-O file loads, as (path, required) pairs.

    Returns None when the bytes are not a Mach-O file. A universal file gives
    the libraries of all its slices.
    """
    if len(binary) < 8:
        return None
    magic = struct.unpack_from(">I", binary, 0)[0]
    if magic in (0xCAFEBABE, 0xCAFEBABF):
        wide = magic == 0xCAFEBABF
        count = struct.unpack_from(">I", binary, 4)[0]
        found = []
        for index in range(count):
            if wide:
                offset, size = struct.unpack_from(">QQ", binary, 8 + index * 32 + 8)
            else:
                offset, size = struct.unpack_from(">II", binary, 8 + index * 20 + 8)
            part = dylibs(binary[offset : offset + size])
            if part is None:
                return None
            found.extend(part)
        return found
    if magic == 0xCFFAEDFE:
        order, header = "<", 32
    elif magic == 0xCEFAEDFE:
        order, header = "<", 28
    elif magic == 0xFEEDFACF:
        order, header = ">", 32
    elif magic == 0xFEEDFACE:
        order, header = ">", 28
    else:
        return None
    count = struct.unpack_from(order + "I", binary, 16)[0]
    found = []
    at = header
    for _ in range(count):
        if at + 8 > len(binary):
            return None
        command, size = struct.unpack_from(order + "II", binary, at)
        if size < 8:
            return None
        if command in REQUIRED_LOADS or command == LC_LOAD_WEAK_DYLIB:
            name_at = at + struct.unpack_from(order + "I", binary, at + 8)[0]
            end = binary.find(b"\0", name_at, at + size)
            if end < 0:
                end = at + size
            name = binary[name_at:end].decode("utf-8", "replace")
            found.append((name, command in REQUIRED_LOADS))
        at += size
    return found


def version_tuple(text):
    parts = [int(part) for part in re.findall(r"\d+", str(text))[:2]]
    return tuple(parts + [0] * (2 - len(parts)))


def unresolved(value, path="Info.plist"):
    """Yields the keys whose text still holds a build setting reference."""
    if isinstance(value, dict):
        for key, inner in value.items():
            yield from unresolved(inner, f"{path}:{key}")
    elif isinstance(value, list):
        for index, inner in enumerate(value):
            yield from unresolved(inner, f"{path}:{index}")
    elif isinstance(value, str) and ("$(" in value or "${" in value):
        yield path


def xcconfig_value(text, name):
    matches = re.findall(
        r"^[ \t]*" + re.escape(name) + r"[ \t]*=[ \t]*(\S*)", text, re.MULTILINE
    )
    return matches[0] if len(matches) == 1 else None


def check(
    ipa,
    bundle_id=None,
    build_number=None,
    version=None,
    expected_app_id=None,
    product_name=None,
):
    """Returns (errors, warnings, notes) for the .ipa at [ipa]."""
    errors, warnings, notes = [], [], []

    try:
        archive = zipfile.ZipFile(ipa)
    except (OSError, zipfile.BadZipFile) as error:
        return [f"{ipa} açılamadı: {error}"], warnings, notes

    with archive:
        names = set(archive.namelist())
        apps = sorted(
            {
                match.group(1)
                for match in (re.match(r"^(Payload/[^/]+\.app)/", name) for name in names)
                if match
            }
        )
        if len(apps) != 1:
            return [f"pakette tek bir uygulama bekleniyordu, bulunan: {apps}"], warnings, notes
        app = apps[0]

        def read(inner):
            path = f"{app}/{inner}"
            return archive.read(path) if path in names else None

        raw = read("Info.plist")
        if raw is None:
            return ["pakette Info.plist yok"], warnings, notes
        try:
            info = plistlib.loads(raw)
        except Exception as error:  # plistlib raises several unrelated types.
            return [f"Info.plist okunamadı: {error}"], warnings, notes

        for path in unresolved(info):
            errors.append(f"{path} içinde çözülmemiş bir derleme ayarı kaldı ($(...)).")

        # ---- The ad app identifier -----------------------------------------
        app_id = info.get("GADApplicationIdentifier")
        well_formed = isinstance(app_id, str) and APP_ID.match(app_id) is not None
        if app_id is None or app_id == "":
            errors.append(
                "Info.plist içinde GADApplicationIdentifier yok ya da boş: "
                "reklam yazılımı böyle bir uygulamayı açılışta kapatır."
            )
        elif not well_formed:
            errors.append(
                "Info.plist içindeki GADApplicationIdentifier bir AdMob uygulama "
                "kimliğine benzemiyor (ca-app-pub-<16 rakam>~<10 rakam>): "
                "reklam yazılımı böyle bir uygulamayı açılışta kapatır."
            )
        else:
            if expected_app_id and app_id != expected_app_id:
                errors.append(
                    "Info.plist içindeki GADApplicationIdentifier, "
                    "WORDRIS_ADMOB_APP_ID değişkenindeki kimlik değil."
                )
            if app_id.startswith(TEST_PUBLISHER + "~"):
                warnings.append(
                    "reklam uygulama kimliği Google'ın deneme kimliği; bu derleme "
                    "deneme reklamı gösterir ve mağazaya gönderilmemeli."
                )
            else:
                notes.append("Reklam uygulama kimliği: biçimi doğru, gerçek kimlik.")

        asset = read(AD_IDENTITY_ASSET)
        if asset is None:
            errors.append(
                f"{AD_IDENTITY_ASSET} pakette yok: oyun reklam birimlerini buradan okur."
            )
        else:
            text = asset.decode("utf-8", "replace")
            bundled = xcconfig_value(text, "WORDRIS_ADMOB_APP_ID")
            if well_formed and bundled != app_id:
                errors.append(
                    "paketteki AdIdentity.xcconfig ile Info.plist aynı reklam "
                    "uygulama kimliğini göstermiyor."
                )
            for name in ("WORDRIS_AD_REWARDED", "WORDRIS_AD_INTERSTITIAL"):
                unit = xcconfig_value(text, name)
                if unit is None or not AD_UNIT.match(unit):
                    errors.append(
                        f"paketteki AdIdentity.xcconfig içinde {name} bir reklam "
                        "birimi kimliğine benzemiyor."
                    )
                elif well_formed and unit.split("/")[0] != app_id.split("~")[0]:
                    errors.append(
                        f"{name} ile reklam uygulama kimliği aynı AdMob hesabına ait değil."
                    )

        # ---- What iOS asks of an app that shows ads -------------------------
        usage = info.get("NSUserTrackingUsageDescription")
        if not isinstance(usage, str) or not usage.strip():
            errors.append(
                "Info.plist içinde NSUserTrackingUsageDescription yok: izleme "
                "sorusu sorulduğu anda iOS uygulamayı kapatır."
            )
        networks = info.get("SKAdNetworkItems")
        if not isinstance(networks, list) or not networks:
            errors.append("Info.plist içinde SKAdNetworkItems yok ya da boş.")
        elif not all(
            isinstance(item, dict)
            and str(item.get("SKAdNetworkIdentifier", "")).endswith(".skadnetwork")
            for item in networks
        ):
            errors.append("SKAdNetworkItems içinde biçimi bozuk bir kayıt var.")

        # ---- What iOS asks of every app at launch ---------------------------
        if not info.get("UILaunchStoryboardName"):
            errors.append("Info.plist içinde UILaunchStoryboardName yok.")
        scenes = info.get("UIApplicationSceneManifest")
        configurations = (
            scenes.get("UISceneConfigurations", {}).get("UIWindowSceneSessionRoleApplication")
            if isinstance(scenes, dict)
            else None
        )
        if not configurations:
            errors.append(
                "Info.plist içinde UIApplicationSceneManifest eksik: yeni iOS "
                "sürümleri sahne kullanmayan uygulamayı açmaz."
            )

        # ---- Identity --------------------------------------------------------
        for key, wanted, label in (
            ("CFBundleIdentifier", bundle_id, "bundle kimliği"),
            ("CFBundleVersion", build_number, "derleme numarası"),
            ("CFBundleShortVersionString", version, "sürüm"),
        ):
            built = info.get(key)
            if not built:
                errors.append(f"Info.plist içinde {key} yok.")
            elif wanted is not None and str(built) != str(wanted):
                errors.append(f"{label} '{built}', beklenen '{wanted}'.")

        # The name of what was built: the app folder and the executable in
        # it. Both come from PRODUCT_NAME; a build that still carries the
        # name of Flutter's template has not read ios/AppIdentity.xcconfig.
        folder = app[len("Payload/") : -len(".app")]
        executable = info.get("CFBundleExecutable")
        if product_name is not None:
            for built, label in (
                (folder, "uygulama klasörünün adı"),
                (executable, "çalıştırılabilir dosyanın adı (CFBundleExecutable)"),
            ):
                if built != product_name:
                    errors.append(
                        f"{label} '{built}', beklenen '{product_name}' "
                        "(ios/AppIdentity.xcconfig, WORDRIS_PRODUCT_NAME)."
                    )
        notes.append(f"Uygulama: Payload/{folder}.app, çalıştırılabilir dosya: {executable}.")

        # ---- What the binaries need in order to load ------------------------
        minimum = version_tuple(info.get("MinimumOSVersion", "0"))
        binaries = {}
        if not executable or read(executable) is None:
            errors.append("uygulamanın çalıştırılabilir dosyası pakette yok.")
        else:
            binaries[executable] = read(executable)
        embedded = set()
        for name in names:
            match = re.match(
                "^" + re.escape(app) + r"/(Frameworks/([^/]+)\.framework/([^/]+))$", name
            )
            if match and match.group(2) == match.group(3):
                embedded.add(match.group(2))
                binaries[match.group(1)] = archive.read(name)

        for path, data in sorted(binaries.items()):
            loads = dylibs(data)
            if loads is None:
                message = f"{path} bir Mach-O dosyası olarak okunamadı."
                (errors if path == executable else warnings).append(message)
                continue
            for name, required in loads:
                if not required:
                    continue
                system = re.match(r"^/System/Library/Frameworks/([^/]+)\.framework/", name)
                if system:
                    since = NEWER_SYSTEM_FRAMEWORKS.get(system.group(1))
                    if since and minimum < since:
                        errors.append(
                            f"{path}, {system.group(1)} çerçevesini zorunlu olarak "
                            f"yüklüyor; bu çerçeve iOS {since[0]}.{since[1]} ile geldi, "
                            f"uygulama ise iOS {minimum[0]}.{minimum[1]} ve üstünü "
                            "destekliyor. Daha eski iOS'ta uygulama açılışta kapanır "
                            "(dyld: Library not loaded). Çerçeve zayıf bağlanmalı: "
                            f"-Wl,-weak_framework,{system.group(1)}"
                        )
                    continue
                own = re.match(r"^@rpath/([^/]+)\.framework/", name)
                if own and own.group(1) not in embedded:
                    errors.append(
                        f"{path}, {own.group(1)} çerçevesini istiyor ama çerçeve "
                        "pakette yok: uygulama açılışta kapanır (dyld: Library not "
                        "loaded)."
                    )
        notes.append(
            f"Denetlenen dosyalar: {', '.join(sorted(binaries))}; "
            f"en düşük iOS {minimum[0]}.{minimum[1]}."
        )

    return errors, warnings, notes


def main(arguments):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("ipa")
    parser.add_argument("--bundle-id")
    parser.add_argument("--build-number")
    parser.add_argument("--version")
    parser.add_argument("--product-name")
    options = parser.parse_args(arguments)

    errors, warnings, notes = check(
        options.ipa,
        bundle_id=options.bundle_id,
        build_number=options.build_number,
        version=options.version,
        product_name=options.product_name,
        # Compared as write_ad_identity.sh wrote it: without the spaces or
        # line ends a pasted value may carry.
        expected_app_id="".join(os.environ.get("WORDRIS_ADMOB_APP_ID", "").split()) or None,
    )
    for note in notes:
        print(note)
    for warning in warnings:
        print(f"UYARI: {warning}")
    for error in errors:
        print(f"HATA: {error}")
    if errors:
        print(
            "Paket yüklenmedi. Bu denetim, açılışta kapanan bir derlemenin "
            "TestFlight'a ya da incelemeye gitmesini önler (docs/ios.md, "
            "Paket denetimi)."
        )
        return 1
    print("Paket denetimi temiz.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
