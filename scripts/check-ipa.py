"""Verify the IPA contains an original arm64 iPhone executable and metadata."""
import plistlib
import struct
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as archive:
    if archive.testzip() is not None:
        raise SystemExit("IPA contains a corrupt ZIP entry")
    prefix = "Payload/5IVEINDO.app/"
    info = plistlib.loads(archive.read(prefix + "Info.plist"))
    assert info["CFBundleIdentifier"] == "id.fiveindo.rp"
    assert info["CFBundleSupportedPlatforms"] == ["iPhoneOS"]
    assert info["MinimumOSVersion"] == "16.3"
    landscape = ["UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
    assert info["UISupportedInterfaceOrientations"] == landscape
    assert info["UISupportedInterfaceOrientations~ipad"] == landscape
    assert info["UIRequiresFullScreen"] is True
    assert archive.read(prefix + "BrandLandscape.jpg").startswith(b"\xff\xd8")
    for icon, size in {
        "AppIcon60@2x": 120, "AppIcon60@3x": 180, "AppIcon76": 76,
        "AppIcon76@2x": 152, "AppIcon83.5@2x": 167,
    }.items():
        image = archive.read(prefix + icon + ".png")
        assert image[:8] == b"\x89PNG\r\n\x1a\n"
        assert struct.unpack_from(">II", image, 16) == (size, size)
    for resource in ("Vinewood.jpg", "SanAndreas.jpg", "Map-Credits.txt", "Launcher.json",
                     "Audio/intro.m4a", "Audio/focus.m4a", "Audio/confirm.m4a", "Audio/back.m4a"):
        assert archive.getinfo(prefix + resource).file_size > 0
    import json
    content = json.loads(archive.read(prefix + "Launcher.json"))
    assert len(content["shop"]) == 59 and len(content["guide"]) == 4
    assert archive.getinfo(prefix + "SanAndreas.jpg").file_size > 500_000
    assert "NSFaceIDUsageDescription" in info
    entry = archive.getinfo(prefix + info["CFBundleExecutable"])
    assert entry.external_attr >> 16 & 0o111, "Missing executable bit"
    executable = archive.read(entry)
    magic, cpu, _, filetype, commands, commands_size, _, _ = struct.unpack_from("<8I", executable)
    assert (magic, cpu, filetype) == (0xFEEDFACF, 0x0100000C, 2), "Expected arm64 Mach-O executable"

    build_platforms = []
    dependencies = set()
    position = 32
    for _ in range(commands):
        command, size = struct.unpack_from("<II", executable, position)
        assert size >= 8 and position + size <= 32 + commands_size, "Invalid Mach-O command"
        if command == 0x32:
            build_platforms.append(struct.unpack_from("<II", executable, position + 8))
        if command in (0xC, 0x80000018):
            name_offset = struct.unpack_from("<I", executable, position + 8)[0]
            dependencies.add(executable[position + name_offset:position + size].split(b"\x00")[0])
        position += size
    assert position == 32 + commands_size
    assert build_platforms == [(2, (16 << 16) | (3 << 8))], "Expected physical iOS devices, minimum 16.3"
    for framework in (b"UIKit", b"Foundation", b"SwiftUI", b"PhotosUI", b"LocalAuthentication"):
        assert b"/System/Library/Frameworks/" + framework + b".framework/" + framework in dependencies
    assert all(dep.startswith((b"/System/Library/", b"/usr/lib/", b"@rpath/libswift")) for dep in dependencies)
    assert all("embedded.mobileprovision" not in name for name in archive.namelist())
    assert all(name.startswith(prefix) or name == "Payload/" for name in archive.namelist())
    print("IPA verified | iPhoneOS arm64 | iOS 16.3+ | landscape and brand assets verified | requires iOS signing")
