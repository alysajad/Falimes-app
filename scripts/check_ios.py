#!/usr/bin/env python3
"""Linux/Mac source checks, not a substitute for Xcode archive validation."""
import json
from pathlib import Path
import plistlib
import struct

ROOT = Path(__file__).resolve().parents[1]
def read_plist(path):
    with path.open('rb') as file:
        return plistlib.load(file)

def main():
    info = read_plist(ROOT / 'ios/Runner/Info.plist')
    assert info['FirebaseMessagingAutoInitEnabled'] is False, 'FCM must not auto-register'
    assert 'NSCameraUsageDescription' not in info, 'No camera capture is implemented'
    assert 'UIBackgroundModes' not in info, 'Inbox-only release needs no background modes'
    assert 'NSAppTransportSecurity' not in info, 'Review any ATS exception before release'
    assert 'NSUserTrackingUsageDescription' not in info, 'Do not add ATT without tracking'
    assert 'profile photo' in info['NSPhotoLibraryUsageDescription']
    schemes = [s for item in info['CFBundleURLTypes'] for s in item['CFBundleURLSchemes']]
    assert 'com.falimees.app' in schemes, 'Recovery/invite callback scheme missing'
    for name in ['profile_editor.dart', 'shell.dart']:
        source = (ROOT / 'lib/features' / name).read_text()
        assert 'requestFullMetadata: false' in source, 'Use the selected photo only'
    manifest = read_plist(ROOT / 'ios/Runner/PrivacyInfo.xcprivacy')
    assert manifest['NSPrivacyTracking'] is False
    assert manifest['NSPrivacyTrackingDomains'] == []
    # These exact Apple enum spellings matter (notably PhotosorVideos and OtherDataTypes).
    expected = {'Name', 'EmailAddress', 'PhoneNumber', 'PhysicalAddress', 'PaymentInfo',
                'OtherFinancialInfo', 'PurchaseHistory', 'EmailsOrTextMessages',
                'PhotosorVideos', 'OtherUserContent', 'UserID', 'ProductInteraction', 'OtherDataTypes'}
    found = {x['NSPrivacyCollectedDataType'].removeprefix('NSPrivacyCollectedDataType') for x in manifest['NSPrivacyCollectedDataTypes']}
    assert found == expected, f'Reconcile privacy inventory: {found ^ expected}'
    for item in manifest['NSPrivacyCollectedDataTypes']:
        assert item['NSPrivacyCollectedDataTypeLinked'] is True
        assert item['NSPrivacyCollectedDataTypeTracking'] is False
        assert item['NSPrivacyCollectedDataTypePurposes'] == ['NSPrivacyCollectedDataTypePurposeAppFunctionality']
    project = (ROOT / 'ios/Runner.xcodeproj/project.pbxproj').read_text()
    assert project.count('PrivacyInfo.xcprivacy in Resources') == 2, 'Manifest must be in Resources build phase'
    assert 'ios_build_guard.mjs' in project
    assert 'IPHONEOS_DEPLOYMENT_TARGET = 15.0' in project
    assert 'TARGETED_DEVICE_FAMILY = "1,2"' in project
    icons = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
    for icon in json.loads((icons / 'Contents.json').read_text())['images']:
        if 'filename' in icon:
            assert (icons / icon['filename']).is_file(), f'Missing icon: {icon["filename"]}'
    png = (icons / 'Icon-App-1024x1024@1x.png').read_bytes()
    assert png[:8] == b'\x89PNG\r\n\x1a\n'
    assert struct.unpack('>II', png[16:24]) == (1024,1024)
    assert png[25] == 2 and b'tRNS' not in png, 'Marketing icon must be opaque RGB'
    print('PASS iOS source checks: permissions, callback, privacy manifest, build guard, icon, iPhone/iPad deployment.')
    dependencies = ROOT / '.flutter-plugins-dependencies'
    if dependencies.exists():
        for plugin in json.loads(dependencies.read_text())['plugins'].get('ios', []):
            manifests = list(Path(plugin['path']).glob('ios/**/PrivacyInfo.xcprivacy')) + list(Path(plugin['path']).glob('darwin/**/PrivacyInfo.xcprivacy'))
            for path in manifests:
                read_plist(path)
            print(f'SDK source {plugin["name"]}: {len(manifests)} parseable manifest(s); verify final archive resources/transitive SDKs on Mac.')
    else:
        print('SDK source inventory unavailable: run flutter pub get first.')
    print('NOT VERIFIED: Xcode compilation, combined privacy report, native SDK signatures, signing, APNs, TestFlight or physical devices.')

if __name__ == '__main__':
    main()
