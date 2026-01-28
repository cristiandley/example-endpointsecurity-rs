#!/bin/bash
set -e

#############################################
# CONFIGURATION - Update these values!
#############################################
TEAM_ID="YOUR_TEAM_ID"                    # Your Apple Team ID (10 characters)
SIGNING_IDENTITY="Developer ID Application: Your Name ($TEAM_ID)"
KEYCHAIN_PROFILE="notary"                 # Your notarytool keychain profile name
PROVISIONING_PROFILE="ES_Example.provisionprofile"

#############################################
# Derived values (usually don't need to change)
#############################################
PROJECT_NAME="es-example"
BUNDLE_ID="com.example.es-example"
BINARY="target/debug/$PROJECT_NAME"
BUNDLE="target/debug/ESExample.app"

echo "=== Building and Notarizing $PROJECT_NAME ==="
echo ""

# Check configuration
if [ "$TEAM_ID" = "YOUR_TEAM_ID" ]; then
    echo "ERROR: Please update the configuration at the top of this script:"
    echo "  - TEAM_ID: Your Apple Developer Team ID"
    echo "  - SIGNING_IDENTITY: Your Developer ID Application certificate"
    echo "  - PROVISIONING_PROFILE: Path to your provisioning profile"
    echo ""
    echo "Also update endpoint_security.entitlements with your Team ID."
    exit 1
fi

# Verify provisioning profile exists
if [ ! -f "$PROVISIONING_PROFILE" ]; then
    echo "ERROR: Provisioning profile not found: $PROVISIONING_PROFILE"
    echo ""
    echo "Create one at: https://developer.apple.com/account/resources/profiles"
    echo "  1. Click '+' to create new profile"
    echo "  2. Select 'Mac App Development' or 'Developer ID Application'"
    echo "  3. Select your App ID with ES entitlement enabled"
    echo "  4. Download and save to project root"
    exit 1
fi

# Step 1: Build
echo "[1/6] Building with cargo..."
cargo build

if [ ! -f "$BINARY" ]; then
    echo "ERROR: Build failed - binary not found: $BINARY"
    exit 1
fi

# Step 2: Install provisioning profile
echo "[2/6] Installing provisioning profile..."
PROFILE_DIR="$HOME/Library/MobileDevice/Provisioning Profiles"
mkdir -p "$PROFILE_DIR"
PROFILE_UUID=$(security cms -D -i "$PROVISIONING_PROFILE" 2>/dev/null | grep -A1 UUID | tail -1 | sed 's/.*<string>\(.*\)<\/string>.*/\1/')
if [ -z "$PROFILE_UUID" ]; then
    echo "ERROR: Could not extract UUID from provisioning profile"
    exit 1
fi
cp "$PROVISIONING_PROFILE" "$PROFILE_DIR/${PROFILE_UUID}.provisionprofile"
echo "    Profile UUID: $PROFILE_UUID"

# Step 3: Create app bundle
echo "[3/6] Creating app bundle..."
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS"

# Copy binary
cp "$BINARY" "$BUNDLE/Contents/MacOS/"

# Copy Info.plist
cp "Info.plist" "$BUNDLE/Contents/"

# Embed provisioning profile
cp "$PROVISIONING_PROFILE" "$BUNDLE/Contents/embedded.provisionprofile"

# Step 4: Sign with hardened runtime
echo "[4/6] Signing with entitlements..."
codesign --force --sign "$SIGNING_IDENTITY" \
    --options runtime \
    --entitlements endpoint_security.entitlements \
    "$BUNDLE"

# Step 5: Notarize
echo "[5/6] Submitting for notarization..."
ZIP_FILE="${PROJECT_NAME}.zip"
ditto -c -k --keepParent "$BUNDLE" "$ZIP_FILE"
xcrun notarytool submit "$ZIP_FILE" --keychain-profile "$KEYCHAIN_PROFILE" --wait
rm -f "$ZIP_FILE"

# Step 6: Staple
echo "[6/6] Stapling notarization ticket..."
xcrun stapler staple "$BUNDLE"

# Verify
echo ""
echo "=== Verification ==="
codesign -dv --verbose=2 "$BUNDLE" 2>&1 | grep -E "(Identifier|Authority|TeamIdentifier|Format)" || true

echo ""
echo "=== Success! ==="
echo ""
echo "Run with: sudo $BUNDLE/Contents/MacOS/$PROJECT_NAME"
echo ""
echo "IMPORTANT: Make sure your terminal has Full Disk Access enabled!"
echo "System Settings > Privacy & Security > Full Disk Access > [Your Terminal]"
