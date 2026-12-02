"""Verify a downloaded device IPA without extracting or signing it (stdlib only)."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import plistlib
import struct
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("ipa", type=Path)
parser.add_argument("--expected-sha256")
args = parser.parse_args()
with args.ipa.open("rb") as package:
    digest = hashlib.file_digest(package, "sha256").hexdigest()
if args.expected_sha256 and digest != args.expected_sha256.lower():
    raise SystemExit("IPA SHA-256 does not match the CI evidence.")

with zipfile.ZipFile(args.ipa) as archive:
    names = archive.namelist()
    if len(names) != len(set(names)):
        raise SystemExit("Duplicate archive entries.")
    if any(PurePosixPath(name).is_absolute() or ".." in PurePosixPath(name).parts for name in names):
        raise SystemExit("Unsafe archive path.")
    corrupt = archive.testzip()
    if corrupt:
        raise SystemExit(f"Archive CRC failure: {corrupt}")
    root = "Payload/CantoLearning.app/"
    info = plistlib.loads(archive.read(root + "Info.plist"))
    if info.get("CFBundleIdentifier") != "com.ralph.cantolearning":
        raise SystemExit("Unexpected bundle identifier.")
    if info.get("CFBundlePackageType") != "APPL" or info.get("CFBundleSupportedPlatforms") != ["iPhoneOS"]:
        raise SystemExit("Archive is not a device application.")
    binary = archive.read(root + info["CFBundleExecutable"])
    magic, cpu, _, filetype = struct.unpack_from("<IIII", binary)
    if (magic, cpu, filetype) != (0xFEEDFACF, 0x0100000C, 2):
        raise SystemExit("Expected a thin arm64 Mach-O executable.")
    resources = [name for name in names if name.startswith(root) and ".bundle/" in name and name.endswith("/lessons.json")]
    if len(resources) != 1:
        raise SystemExit("Expected exactly one bundled lesson resource.")
    fixture = Path(__file__).resolve().parents[1] / "ios/Core/Resources/lessons.json"
    if archive.read(resources[0]) != fixture.read_bytes():
        raise SystemExit("Bundled lessons differ from the reviewed local fixtures.")
    print(json.dumps({
        "ipa": str(args.ipa.resolve()), "sha256": digest, "bytes": args.ipa.stat().st_size,
        "bundleID": info["CFBundleIdentifier"], "version": info.get("CFBundleShortVersionString"),
        "build": info.get("CFBundleVersion"), "minimumOS": info.get("MinimumOSVersion"),
        "sdk": info.get("DTSDKName"), "architecture": "arm64", "lessonResource": resources[0],
        "lessonResourceMatchesSource": True,
        "installationStatus": "Not signed or installed by this inspection."
    }, indent=2))
