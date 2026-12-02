"""Optional local configuration audit; not Xcode compilation or action execution.

Uses PyYAML 6.0.3 installed in ignored .tools/validation, never an app dependency.
"""
from pathlib import Path
import plistlib
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / ".tools" / "validation"))
import yaml  # noqa: E402

# BaseLoader keeps GitHub's 'on' and Xcode's YES/NO literal, avoiding YAML 1.1 bool keys.
workflow = yaml.load((ROOT / ".github/workflows/ipad-build.yml").read_text(), Loader=yaml.BaseLoader)
project = yaml.load((ROOT / "ios/project.yml").read_text(), Loader=yaml.BaseLoader)
assert set(workflow["on"]) == {"workflow_dispatch"}
assert workflow["on"]["workflow_dispatch"]["inputs"]["approve_run"]["default"] == "false"
assert workflow["permissions"] == {"contents": "read"}
job = workflow["jobs"]["native"]
assert job["if"] == "${{ inputs.approve_run && github.event.repository.private == false }}"
assert job["runs-on"] == "xcode-27"
assert job["env"]["DEVELOPER_DIR"] == "/Applications/Xcode_27.2.app/Contents/Developer"
assert project["options"]["xcodeVersion"] == "27.2"
assert project["targets"]["CantoLearning"]["settings"]["base"]["PRODUCT_BUNDLE_IDENTIFIER"] == "com.ralph.cantolearning"
for step in job["steps"]:
    if "uses" in step:
        assert re.fullmatch(r"actions/(checkout|upload-artifact)@[0-9a-f]{40}", step["uses"])
assert project["options"]["deploymentTarget"]["iOS"] == "17.0"
assert (ROOT / "ios" / project["packages"]["CantoLearningCore"]["path"] / "Package.swift").is_file()
assert set(project["targets"]) == {"CantoLearning", "CantoLearningTests", "CantoLearningUITests"}
assert project["schemes"]["CantoLearning"]["test"]["targets"] == ["CantoLearningTests", "CantoLearningUITests"]
for name, target in project["targets"].items():
    for source in target["sources"]:
        assert (ROOT / "ios" / (source["path"] if isinstance(source, dict) else source)).is_dir(), name
with (ROOT / "ios/App/Info.plist").open("rb") as handle:
    plist = plistlib.load(handle)
assert plist["CFBundlePackageType"] == "APPL"
assert len(plist["UISupportedInterfaceOrientations~ipad"]) == 4
assert plist["UIApplicationSceneManifest"]["UIApplicationSupportsMultipleScenes"] is False
assert "never uploaded" in plist["NSMicrophoneUsageDescription"]
assert "on-device" in plist["NSSpeechRecognitionUsageDescription"]
assert "NSAppTransportSecurity" not in plist
contract = yaml.load((ROOT / ".github/workflows/service-contract.yml").read_text(), Loader=yaml.BaseLoader)
assert set(contract["on"]) == {"workflow_dispatch"}
assert contract["on"]["workflow_dispatch"]["inputs"]["approve_run"]["default"] == "false"
assert contract["permissions"] == {"contents": "read"}
assert contract["jobs"]["contract"]["if"] == job["if"]
assert contract["jobs"]["contract"]["runs-on"] == "xcode-27"
print("PASS: workflow/project YAML parsed; manual/public-only gates, free standard runner, pinned actions, native target paths and Info.plist audited.")
