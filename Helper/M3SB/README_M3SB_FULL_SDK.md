# M3SB API SDK

## Contents

- `M3SBInAppGate.h` / `M3SBInAppGate.m`: license gate and verification UI.
- `M3SBV3TweakBridge.h` / `M3SBV3TweakBridge.m`: Signature v3 requests, Keychain Instance ID, hardware model identifier, response validation, and heartbeat.
- `M3SBAPILicenseSDK.swift`: Swift integration layer.
- `M3SBAPIGate.m`: Objective-C integration layer.
- `M3SB_API_Config.json`: package-specific configuration.
- `M3SB_Target_Info.plist`: target Bundle ID and package metadata.

## Integration

Add the source files to the target and include the generated configuration files. The Bundle ID in `M3SB_Target_Info.plist` must match the target application.

The SDK uses Signature v3, a Keychain-persistent Instance ID, device binding, license status checks, and a recurring heartbeat. It reports the non-unique hardware model identifier (for example, `iPhone14,5`), which the server maps to a readable model name such as `iPhone 13`; it does not need the device's real UDID or serial number for this display. The server remains authoritative for license validity, package status, device limits, expiry, and injection policy.

Keep `M3SB_API_Config.json` and `M3SB_Target_Info.plist` private. Do not commit package credentials to a public repository.

## Package Policy

`Allow Inject` and `Block Inject` are controlled by the package settings on the server. When injection is blocked, the server enforces the configured maximum dylib count. Injection policy does not replace license validation.

## Requirements

- iOS 15 or later.
- Objective-C or Swift target integration.
- A valid package configuration generated for the target Bundle ID.
- Signature v3 enabled on the API server.
