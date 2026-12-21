# Falimees client preview

The client APK is an optimized release-mode **demo**, signed with the local development key. Its application ID is `com.falimees.falimees.preview` and its launcher name is **Falimees Preview**, so it installs alongside the ordinary Falimees app. Production signing and legal-release gates remain in place. Preview App Bundles and preview builds with backend credentials are rejected.

## Build and share

Run `bash scripts/build_client_preview.sh` with Flutter on PATH. Outputs are ignored by Git:

- `build/client/Falimees-Preview-arm64.apk`: smaller version for ARM64 phones, which includes most modern Android phones.
- `build/client/Falimees-Preview-universal.apk`: compatible fallback with ARM32, ARM64 and x86-64 native libraries.
- `build/client/SHA256SUMS.txt`: artifact checksums.

Send the APK as a file/document. On Android 7.0/API 24 or newer, open the downloaded file and allow installation from that file manager/browser if prompted. This is sideloading, not a Play Store release. On iPhone these APKs will not install.

## What the client can test

The preview opens on hostel search. Apply at Garden House with sample details. Return to search, choose Sign in → Admin demo, then Applications under More. Approve the contact and choose Simulate activation to create a sample booking. Choose Manager demo to inspect the result. Use the demo role selector to explore Manager and Admin. Test navigation, screen layouts, profile/avatar selection, sample payment submissions, laundry reservations and staff approval workflows. The demo banner remains visible. To reset sample changes, fully close/force-stop and reopen the app; the demo database is in memory.

No Supabase project credentials are included. Actions affect sample data only. Real login/invitations, SMTP, push delivery, hosted permissions, genuine payments and real account deletion require separate staging acceptance. Legal pages remain marked as preview until the operator's information is supplied and approved.

## Size reduction

Measured APK files from this build (decimal MB):

| APK | Size |
| --- | ---: |
| Previous universal debug | 208.2 MB |
| Optimized ARM64 preview | 52.9 MB |
| Optimized universal preview | 93.2 MB |

The ARM64 preview is **74.6% smaller** than the previous debug APK. Debug binaries include hot-reload/runtime tooling and several native architectures. This preview instead uses AOT release compilation, R8/resource shrinking, icon tree shaking and an ARM64-specific option. For Play distribution use the production AAB so Google Play delivers device-specific files.

The next large asset opportunity is approximately 30 MiB of bundled artwork/fonts. Many service/avatar PNGs are 1,254 × 1,254 pixels; the hostel illustration is 1,536 × 1,024. Prepare right-sized WebP versions preserving transparency and compare image quality on high-density phones before replacing the originals. Those assets have not been changed in this build. Measure release download/install size in Play Console rather than treating a debug APK as the final size.

References: [Flutter Android APK builds](https://docs.flutter.dev/deployment/android), [measuring/reducing Flutter app size](https://docs.flutter.dev/perf/app-size).

## Verification

Both APK signatures and 16 KB ZIP alignment passed. The manifests confirm the preview application ID/name, non-debuggable release mode, API 24 minimum/API 36 target and disabled backup/cleartext traffic. ARM64 contains only arm64-v8a native libraries; universal contains armeabi-v7a, arm64-v8a and x86_64. Neither contains the debug Dart kernel. No physical Android device was connected for this build, so on-device installation/launch is still to be checked.

Flutter analysis passed. The existing 28 tests passed; the additional role-switching widget test passed after correcting its menu-animation timing. It verifies Resident → Manager → Admin → Resident with the visible demo selector. Three Gradle dry-run checks passed (`python3 scripts/test_preview_build.py`): reject preview App Bundles, reject previews containing backend configuration, and keep ordinary release signing/configuration requirements. APK build outputs and analysis reports are local artifacts and are not pushed into Git.

If switching APK variants produces an Android version-downgrade warning, uninstall **Falimees Preview** before installing the alternate variant; its sample data resets. This does not require uninstalling the ordinary Falimees app.
