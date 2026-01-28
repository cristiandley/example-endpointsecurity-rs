# Endpoint Security Rust Example

A complete example of building a macOS Endpoint Security client in Rust using the [`endpoint-sec`](https://crates.io/crates/endpoint-sec) crate.

This guide walks through all the requirements for creating, signing, and running an ES client - including the provisioning profile setup that's often poorly documented.

## Prerequisites

1. **Apple Developer Account** (paid, $99/year)
   - Required for the Endpoint Security entitlement
   - Free accounts cannot use ES

2. **Developer ID Application Certificate**
   - Install via Xcode > Settings > Accounts > Manage Certificates
   - Or download from [Apple Developer Portal](https://developer.apple.com/account/resources/certificates)

3. **Rust toolchain**
   ```bash
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   ```

4. **Xcode Command Line Tools**
   ```bash
   xcode-select --install
   ```

## Setup Steps

### Step 1: Request Endpoint Security Entitlement

The ES entitlement requires Apple approval:

1. Go to [Apple Developer > Account > Resources > App Identifiers](https://developer.apple.com/account/resources/identifiers)
2. Create a new App ID (or edit existing)
3. Enable "Endpoint Security" capability
4. Apple will review and approve (usually quick for Developer ID)

### Step 2: Create Provisioning Profile

1. Go to [Apple Developer > Profiles](https://developer.apple.com/account/resources/profiles)
2. Click **+** to create new profile
3. Select **"Developer ID Application"** (for distribution) or **"Mac App Development"** (for testing)
4. Select your App ID that has ES entitlement
5. Select your Developer ID Application certificate
6. Download the `.provisionprofile` file
7. Save it to the project root as `ES_Example.provisionprofile`

### Step 3: Configure the Project

1. **Get your Team ID:**
   ```bash
   # Find it in your certificate
   security find-identity -v -p codesigning | grep "Developer ID"
   # Output: "Developer ID Application: Your Name (XXXXXXXXXX)"
   #                                              ^^^^^^^^^^ Team ID
   ```

2. **Update `endpoint_security.entitlements`:**
   ```xml
   <key>com.apple.application-identifier</key>
   <string>YOUR_TEAM_ID.com.example.es-example</string>
   <key>com.apple.developer.team-identifier</key>
   <string>YOUR_TEAM_ID</string>
   ```

3. **Update `scripts/build.sh`:**
   ```bash
   TEAM_ID="YOUR_TEAM_ID"
   SIGNING_IDENTITY="Developer ID Application: Your Name (YOUR_TEAM_ID)"
   KEYCHAIN_PROFILE="notary"  # or your profile name
   PROVISIONING_PROFILE="ES_Example.provisionprofile"
   ```

### Step 4: Setup Notarization Credentials

Store your Apple ID credentials for notarization:

```bash
xcrun notarytool store-credentials "notary" \
    --apple-id "your@email.com" \
    --team-id "YOUR_TEAM_ID" \
    --password "app-specific-password"
```

Generate an app-specific password at [appleid.apple.com](https://appleid.apple.com) > Security > App-Specific Passwords.

### Step 5: Build and Run

```bash
# Build, sign, and notarize
./scripts/build.sh

# Run (requires sudo)
sudo target/debug/ESExample.app/Contents/MacOS/es-example
```

## How It Works

The example:
1. Creates an ES client connection
2. Subscribes to process events (exec, fork, exit)
3. Prints events as they occur

```
[+] Successfully connected to Endpoint Security!
[*] Subscribing to process events...
[+] Subscribed! Monitoring process events...
[EXEC] PID 12345 -> /usr/bin/ls
[FORK] Parent 12345 -> Child 12346
[EXIT] PID 12346 (status: 0)
```

## Debugging Guide

### Common Error: "Failed to create ES client"

This is the most common issue. The ES client creation fails silently with a generic error.

**Root Cause:** macOS validates multiple security requirements before allowing ES access.

**Diagnosis:** Check Console.app for detailed error messages:
```bash
# Open Console.app, then filter by:
# Process: your app name OR Process: kernel
# Or search for: endpoint security
```

### Checklist for ES Client Failures

#### 1. Running as Root
ES requires root privileges:
```bash
sudo ./target/debug/ESExample.app/Contents/MacOS/es-example
```

#### 2. Proper Code Signing
Verify the signature includes all required elements:
```bash
codesign -dv --verbose=4 target/debug/ESExample.app 2>&1
```

Look for:
- `Authority=Developer ID Application: ...`
- `TeamIdentifier=YOUR_TEAM_ID`
- `Signature=adhoc` means NOT properly signed!

#### 3. Entitlements Present
```bash
codesign -d --entitlements - target/debug/ESExample.app
```

Must show:
- `com.apple.developer.endpoint-security.client` = `true`
- `com.apple.application-identifier` = `TEAM_ID.bundle.id`
- `com.apple.developer.team-identifier` = `TEAM_ID`

#### 4. Provisioning Profile Embedded
```bash
ls -la target/debug/ESExample.app/Contents/embedded.provisionprofile
```

If missing, the build script didn't copy it.

#### 5. Notarization Complete
```bash
spctl --assess -vv target/debug/ESExample.app
xcrun stapler validate target/debug/ESExample.app
```

Should say "accepted" or "valid".

#### 6. Terminal Has Full Disk Access (FDA)
**This is critical and often overlooked!**

The terminal you run from must have FDA:
1. System Settings > Privacy & Security > Full Disk Access
2. Enable your terminal app (Terminal.app, iTerm2, etc.)
3. **Restart the terminal after enabling**

Without FDA, the ES client creation will fail even with everything else correct.

### Console.app Error Messages

| Message | Meaning | Solution |
|---------|---------|----------|
| `ES: client lacks TCC authorization for Full Disk Access` | Terminal needs FDA | Enable FDA for terminal |
| `AMFI: code signature invalid` | Signing issue | Re-sign with correct identity |
| `ES: failed to resolve the process's code signing status` | Not notarized | Run notarization |
| `Provisioning profile not valid` | Profile issue | Re-download from Apple |

### Verification Commands

```bash
# Check signing identity
security find-identity -v -p codesigning

# Verify app signature
codesign --verify --deep --strict target/debug/ESExample.app

# Check entitlements
codesign -d --entitlements :- target/debug/ESExample.app

# Verify notarization
xcrun stapler validate target/debug/ESExample.app

# Check provisioning profile contents
security cms -D -i ES_Example.provisionprofile

# List installed profiles
ls -la "$HOME/Library/MobileDevice/Provisioning Profiles/"
```

## Project Structure

```
example-endpointsecurity-rs/
├── Cargo.toml                      # Rust dependencies
├── src/
│   └── main.rs                     # ES client implementation
├── endpoint_security.entitlements  # Required entitlements
├── Info.plist                      # App bundle metadata
├── scripts/
│   └── build.sh                    # Build, sign, notarize script
├── ES_Example.provisionprofile     # Your provisioning profile (not in git)
└── README.md                       # This file
```

## Troubleshooting FAQ

**Q: I get "resource fork, Finder information, or similar detritus not allowed"**
A: Clean the binary: `xattr -cr target/`

**Q: Notarization fails with "invalid signature"**
A: Ensure you're using `--options runtime` when signing (hardened runtime required).

**Q: The app runs but no events appear**
A: Check that you subscribed to the correct event types. Use `ES_EVENT_TYPE_NOTIFY_*` for monitoring (vs `AUTH_*` for blocking).

**Q: "Could not find specified service" error**
A: Endpoint Security service isn't available. Ensure macOS 10.15+ and SIP is enabled.

**Q: Profile shows "not valid" but I just downloaded it**
A: Ensure the profile's App ID matches your bundle identifier and includes the ES entitlement.

## Resources

- [endpoint-sec crate documentation](https://docs.rs/endpoint-sec)
- [Apple Endpoint Security documentation](https://developer.apple.com/documentation/endpointsecurity)
- [Code Signing Guide](https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/)
- [Notarizing macOS Software](https://developer.apple.com/documentation/security/notarizing_macos_software_before_distribution)

## License

MIT
