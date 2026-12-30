#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

APP_NAME="XNotMe Redirect"
BUNDLE_ID="com.ismail.xnotme-redirect"
DEPLOYMENT_TARGET="13.0"
CONFIGURATION="Release"
OUTPUT_DIR="$REPO_ROOT/build/safari"
PROJECT_ONLY=0
OPEN_XCODE=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Generates a macOS Safari Web Extension Xcode project configured for unsigned
local development (ad-hoc / Sign to Run Locally, no Apple Developer account
required) and builds "$APP_NAME.app".

Options:
  --configuration <Debug|Release>  Xcode build configuration (default: Release)
  --bundle-id <id>                 App bundle identifier (default: $BUNDLE_ID)
  --output <dir>                   Output directory (default: build/safari)
  --project-only                   Generate the unsigned Xcode project without building
  --open                           Open the generated Xcode project in Xcode
  -h, --help                       Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --configuration)
      [[ $# -ge 2 ]] || { echo "Error: --configuration requires a value" >&2; exit 1; }
      CONFIGURATION="$2"
      shift 2
      ;;
    --bundle-id)
      [[ $# -ge 2 ]] || { echo "Error: --bundle-id requires a value" >&2; exit 1; }
      BUNDLE_ID="$2"
      shift 2
      ;;
    --output)
      [[ $# -ge 2 ]] || { echo "Error: --output requires a value" >&2; exit 1; }
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --project-only)
      PROJECT_ONLY=1
      shift
      ;;
    --open)
      OPEN_XCODE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Error: Building the Safari extension requires macOS with Xcode." >&2
  exit 1
fi

if [[ "$CONFIGURATION" != "Debug" && "$CONFIGURATION" != "Release" ]]; then
  echo "Error: --configuration must be Debug or Release (got: $CONFIGURATION)." >&2
  exit 1
fi

if ! xcrun --find safari-web-extension-converter >/dev/null 2>&1 || ! xcrun --find xcodebuild >/dev/null 2>&1; then
  echo "Error: Full Xcode is required (safari-web-extension-converter / xcodebuild not found)." >&2
  echo "Install Xcode from the Mac App Store and run:" >&2
  echo "  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" >&2
  exit 1
fi

PYTHON_BIN="$(xcrun --find python3 2>/dev/null || command -v python3 || true)"
if [[ -z "$PYTHON_BIN" ]]; then
  echo "Error: python3 not found." >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"

STAGING_DIR="$OUTPUT_DIR/staging"
PROJECT_DIR="$OUTPUT_DIR/project"
DERIVED_DATA_DIR="$OUTPUT_DIR/derived-data"
APP_BUNDLE="$OUTPUT_DIR/$APP_NAME.app"

cleanup() {
  rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

# Stage only the web extension runtime files referenced by manifest.json so
# repository docs, scripts, SVGs, and build outputs are not bundled into the .appex.
rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"

EXT_VERSION="$("$PYTHON_BIN" - "$REPO_ROOT" "$STAGING_DIR" <<'PY'
import json
import pathlib
import shutil
import sys

repo_root = pathlib.Path(sys.argv[1])
staging = pathlib.Path(sys.argv[2])

manifest_path = repo_root / "manifest.json"
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))

files = {"manifest.json"}
for icon in manifest.get("icons", {}).values():
    files.add(icon)
for cs in manifest.get("content_scripts", []):
    for key in ("js", "css"):
        for item in cs.get(key, []):
            files.add(item)
for resource in manifest.get("declarative_net_request", {}).get("rule_resources", []):
    if "path" in resource:
        files.add(resource["path"])

for rel in sorted(files):
    src = repo_root / rel
    if not src.is_file():
        sys.exit(f"Missing extension file referenced in manifest.json: {rel}")
    dst = staging / rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)

print(manifest.get("version", "1.0.0"))
PY
)"

echo "Generating macOS Safari Xcode project (v$EXT_VERSION)..."
rm -rf "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"

xcrun safari-web-extension-converter "$STAGING_DIR" \
  --project-location "$PROJECT_DIR" \
  --app-name "$APP_NAME" \
  --bundle-identifier "$BUNDLE_ID" \
  --macos-only \
  --swift \
  --copy-resources \
  --no-open \
  --no-prompt \
  --force

XCODEPROJ="$PROJECT_DIR/$APP_NAME/$APP_NAME.xcodeproj"
if [[ ! -d "$XCODEPROJ" ]]; then
  echo "Error: Expected generated project at $XCODEPROJ" >&2
  exit 1
fi

# Configure the generated Xcode project for unsigned local development:
# - Align app and extension bundle IDs (works around a converter casing mismatch in Xcode 27).
# - Switch to manual ad-hoc signing ("Sign to Run Locally") so both xcodebuild and Xcode IDE
#   build without an Apple Developer account while keeping App Sandbox required by Safari.
# - Sync MARKETING_VERSION with manifest.json and clamp MACOSX_DEPLOYMENT_TARGET.
"$PYTHON_BIN" - "$XCODEPROJ" "$PROJECT_DIR/$APP_NAME/$APP_NAME/ViewController.swift" "$BUNDLE_ID" "$EXT_VERSION" "$DEPLOYMENT_TARGET" <<'PY'
import pathlib
import re
import sys

xcodeproj = pathlib.Path(sys.argv[1])
vc_path = pathlib.Path(sys.argv[2])
bundle_id = sys.argv[3]
version = sys.argv[4]
target_ver = sys.argv[5]
target_tuple = tuple(int(p) for p in target_ver.split("."))


def clamp_ver(ver_str):
    try:
        parts = tuple(int(p) for p in ver_str.split("."))
    except ValueError:
        return ver_str
    return target_ver if parts > target_tuple else ver_str


xcproj = xcodeproj / "project.xcproj"
pbxproj = xcodeproj / "project.pbxproj"

if xcproj.is_file():
    text = xcproj.read_text(encoding="utf-8")

    def fix_xcproj_bundle_id(m):
        prefix, val = m.group(1), m.group(2)
        if val.endswith(".Extension"):
            return f'{prefix}"{bundle_id}.Extension"'
        return f'{prefix}"{bundle_id}"'

    text = re.sub(r'("PRODUCT_BUNDLE_IDENTIFIER":\s*)"([^"]*)"', fix_xcproj_bundle_id, text)
    text = re.sub(
        r'^[ \t]*"(?:CODE_SIGN_IDENTITY|CODE_SIGNING_REQUIRED|DEVELOPMENT_TEAM|PROVISIONING_PROFILE_SPECIFIER)":[^\n]*\n',
        "",
        text,
        flags=re.MULTILINE,
    )
    text = re.sub(
        r'^([ \t]*)"CODE_SIGN_STYLE":\s*"Automatic",?$',
        lambda m: (
            f'{m.group(1)}"CODE_SIGN_IDENTITY": "-",\n'
            f'{m.group(1)}"CODE_SIGN_STYLE": "Manual",\n'
            f'{m.group(1)}"CODE_SIGNING_REQUIRED": "NO",\n'
            f'{m.group(1)}"DEVELOPMENT_TEAM": "",\n'
            f'{m.group(1)}"PROVISIONING_PROFILE_SPECIFIER": "",'
        ),
        text,
        flags=re.MULTILINE,
    )
    text = re.sub(r'("REGISTER_APP_GROUPS":\s*)"YES"', r'\1"NO"', text)
    text = re.sub(r'("MARKETING_VERSION":\s*)"[^"]*"', rf'\1"{version}"', text)
    text = re.sub(
        r'("MACOSX_DEPLOYMENT_TARGET":\s*)"([^"]*)"',
        lambda m: f'{m.group(1)}"{clamp_ver(m.group(2))}"',
        text,
    )
    xcproj.write_text(text, encoding="utf-8")
elif pbxproj.is_file():
    text = pbxproj.read_text(encoding="utf-8")

    def fix_pbx_bundle_id(m):
        prefix, val = m.group(1), m.group(2).strip().strip('"')
        if val.endswith(".Extension"):
            return f'{prefix}"{bundle_id}.Extension";'
        return f'{prefix}"{bundle_id}";'

    text = re.sub(r'(PRODUCT_BUNDLE_IDENTIFIER\s*=\s*)([^;]+);', fix_pbx_bundle_id, text)
    text = re.sub(
        r'^[ \t]*(?:CODE_SIGN_IDENTITY(?:\[[^\]]*\])?|CODE_SIGNING_REQUIRED|DEVELOPMENT_TEAM|PROVISIONING_PROFILE_SPECIFIER)\s*=\s*[^;]*;\n',
        "",
        text,
        flags=re.MULTILINE,
    )
    text = re.sub(
        r'^([ \t]*)CODE_SIGN_STYLE\s*=\s*Automatic;$',
        lambda m: (
            f'{m.group(1)}CODE_SIGN_IDENTITY = "-";\n'
            f'{m.group(1)}CODE_SIGN_STYLE = Manual;\n'
            f'{m.group(1)}CODE_SIGNING_REQUIRED = NO;\n'
            f'{m.group(1)}DEVELOPMENT_TEAM = "";\n'
            f'{m.group(1)}PROVISIONING_PROFILE_SPECIFIER = "";'
        ),
        text,
        flags=re.MULTILINE,
    )
    text = re.sub(r'(REGISTER_APP_GROUPS\s*=\s*)YES;', r'\1NO;', text)
    text = re.sub(r'(MARKETING_VERSION\s*=\s*)[^;]+;', rf'\1{version};', text)
    text = re.sub(
        r'(MACOSX_DEPLOYMENT_TARGET\s*=\s*)([^;]+);',
        lambda m: f'{m.group(1)}{clamp_ver(m.group(2).strip().strip(chr(34)))};',
        text,
    )
    pbxproj.write_text(text, encoding="utf-8")
else:
    sys.exit(f"Unsupported Xcode project format in {xcodeproj}")

if vc_path.is_file():
    vc = vc_path.read_text(encoding="utf-8")
    vc = re.sub(
        r'(let\s+extensionBundleIdentifier\s*=\s*)"[^"]*"',
        rf'\1"{bundle_id}.Extension"',
        vc,
    )
    vc_path.write_text(vc, encoding="utf-8")
PY

if [[ "$PROJECT_ONLY" -eq 0 ]]; then
  echo "Building unsigned $CONFIGURATION app..."
  xcodebuild \
    -project "$XCODEPROJ" \
    -scheme "$APP_NAME" \
    -configuration "$CONFIGURATION" \
    -derivedDataPath "$DERIVED_DATA_DIR" \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="-" \
    DEVELOPMENT_TEAM="" \
    CODE_SIGNING_REQUIRED=NO \
    PROVISIONING_PROFILE_SPECIFIER="" \
    build

  BUILT_APP="$DERIVED_DATA_DIR/Build/Products/$CONFIGURATION/$APP_NAME.app"
  if [[ ! -d "$BUILT_APP" ]]; then
    echo "Error: Built app not found at $BUILT_APP" >&2
    exit 1
  fi

  rm -rf "$APP_BUNDLE"
  ditto "$BUILT_APP" "$APP_BUNDLE"
  codesign --verify --deep --strict "$APP_BUNDLE"
fi

if [[ "$OPEN_XCODE" -eq 1 ]]; then
  open "$XCODEPROJ"
fi

echo ""
echo "Done."
echo "  Xcode project: $XCODEPROJ"
if [[ "$PROJECT_ONLY" -eq 0 ]]; then
  echo "  Unsigned app:  $APP_BUNDLE"
  echo ""
  echo "To load it into Safari as a developer:"
  echo "  1. Open \"$APP_BUNDLE\" once so macOS registers the extension."
  echo "     (Move it to /Applications first if you want a permanent location.)"
  echo "  2. In Safari: Settings > Advanced > check \"Show features for web developers\"."
  echo "  3. In Safari: Settings > Developer > check \"Allow unsigned extensions\"."
  echo "     (Safari resets this checkbox whenever you quit Safari.)"
  echo "  4. In Safari: Settings > Extensions > enable \"$APP_NAME\" and grant access"
  echo "     to the X and Twitter websites."
fi
