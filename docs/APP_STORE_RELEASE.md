# Apple App Store release checklist — Falimees V1

Reviewed **21 December 2026** against Apple’s official sources. This is an engineering checklist, not an approval guarantee. **Status: not ready to submit.** Source fixes are implemented; native compilation/signing, real-device acceptance, live backend deployment and owner disclosures remain open.

Confirmed scope: **individual Apple Developer account**, no Mac available yet, India initially, residents aged **16+** (including 16–17), Resident/Manager/Admin in one app. iPhone **and iPad** are currently supported, minimum iOS 15. Android client-preview APKs retain all three demo roles. They cannot be installed on iOS.

## Submission gates

| Check | Result / required action | Owner |
|---|---|---|
| Developer membership and seller | Individual account confirmed; enrollment/active membership and agreements not verified. Apple displays the individual's legal name as seller. Confirm that identity is authorized to publish Falimees. | Account holder |
| Build tools | Apple requires Xcode 26+ and iOS/iPadOS 26 SDK+ for uploads since 28 April 2026. No Mac available: native build blocked. This does **not** require raising minimum device OS to 26. | Build engineer |
| App identity/signing | Source ID is `com.falimees.falimees`; no development team/provisioning configured or verified. Register/confirm ownership of this exact ID, select the team, create the App Store Connect record, increment build number. | Account holder + Mac engineer |
| Production configuration | New Xcode guard rejects preview/demo configuration, missing approved legal/backend settings, old SDKs and unprovisioned push. Example release config intentionally fails. | Engineer + operator |
| Backend completeness | Apply migration `202612210012_all_role_account_deletion.sql` after earlier migrations. Deploy current API/jobs, validate Auth/Storage/RLS and scheduling on staging, then production. Local PostgreSQL tests are not proof of deployment. | Backend owner |
| Policies/support | In-app and standalone privacy/support/deletion content exists. Legal entity, monitored support address, retention schedule, deletion timeline and processor notice still need approval; host public HTTPS pages without login and check every URL from a device. | Operator |
| Account deletion | In-app request is now available for every role. Admin MFA is required for processing; staff assignments and optional portraits are removed during erasure. Live Auth/Storage deletion, worker retries, completion notice and legal retention remain end-to-end release gates. | Operator + QA |
| Privacy manifest | First-party `PrivacyInfo.xcprivacy` added to Runner resources and source-validated. SDK manifests, required reasons and signatures must be checked in the **final archive**; see [privacy inventory](APPLE_APP_PRIVACY.md). | Mac engineer |
| App Privacy label | Draft inventory exists; not submitted or approved. Reconcile actual first-party, Supabase and embedded SDK processing, including infrastructure logs, with the archive and operator contracts. | Operator |
| Permissions/networking | Unused camera/background declarations removed; image selection avoids full metadata; photo-purpose text covers profile/document/evidence selection. No broad ATS exception. FCM auto-init disabled. | Source checks passed |
| Notifications | iOS release is inbox-only (`ENABLE_PUSH=false`). No APNs entitlement/configuration has been verified; the build guard rejects enabling push until the native setup and device tests are implemented. | Engineer if push is required |
| Icon | Existing 1024×1024 App Store icon is opaque RGB; catalog files exist. Inspect compiled icon and launch screen in Xcode/device. | Source check passed; visual check pending |
| Review access | Create separate working review accounts for all three roles on isolated synthetic records and supply reproducible MFA instructions for Admin. Never send production credentials or resident records. | Operator + QA |
| Audience/rating | Complete Apple's current age questionnaire accurately; align higher-rating override with the approved 16+ eligibility policy and inspect older-OS/India results. Not a Kids Category app. Guardian flows do not alone settle legal obligations. | Operator |
| Listing | India availability; correct name/category/support/privacy URLs; genuine iPhone and iPad screenshots from the release; no placeholder claims or Android screenshots. Confirm asset/font/brand rights. | Product owner |
| Export compliance | Answer App Store Connect's encryption questions based on HTTPS/auth and all bundled SDKs. `ITSAppUsesNonExemptEncryption` is deliberately not asserted without an approved classification. | Account holder |
| Acceptance | Run the matrix below on physical iPhone and iPad through TestFlight, including denied permissions, network loss, large text and all roles. | QA |

Sources: [membership and individual seller identity](https://developer.apple.com/help/account/membership/program-enrollment/), [SDK minimum](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/), [age-rating configuration](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/), [export-compliance workflow](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/).

## Policy decisions for this app

- Hostel rent/deposits pay for accommodation outside the app; the current external/manual payment-reference flow is appropriate for physical services. Do not introduce in-app purchase merely for rent. Reassess if selling digital features later.
- Current login is a Falimees invited account, not Google/Facebook/social sign-in. There is no automatic requirement to add Sign in with Apple solely because Supabase hosts authentication.
- No advertising/tracking feature is implemented. Do not add an unnecessary ATT prompt. Confirm SDKs and actual operator practices before declaring no tracking.
- Complaints are private resident-to-staff workflows, not an open social feed. Explain this to review; do not describe the fingerprint **registration-status** screen as biometric capture or hardware integration.
- Use functioning review accounts in the production-configured app. The Android offline preview is for client feedback, not proof of a functioning live service. If proposing an in-app demo instead of review credentials for legal/security reasons, seek Apple's agreement rather than assuming it qualifies.

Sources: [review guidelines, sections 2.1, 3.1.3(e), 4.8 and 5.1](https://developer.apple.com/app-store/review/guidelines/), [tracking and ATT](https://developer.apple.com/support/user-privacy-and-data-use/), [review-access instructions](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review/).

## Account deletion: required operational test

Resident: **Me → Request account deletion**. Manager/Admin: **More → Settings → Account deletion**. Submission requires no email composer, phone call or support conversation. Repeated submissions reuse a pending request; a requester cannot select another account. Email remains an alternative for someone who cannot log in.

A verified administrator processes the request in Account requests. Resident checkout/reservation closure and necessary administrator handover are handled by staff; outstanding dues are not a condition for requesting deletion. The last active administrator can request deletion but requires a successor before processing so the business is not locked out. This must not become an indefinite refusal: the operator must complete handover within the disclosed timeframe.

Processing revokes application access, anonymizes personal profile fields, removes manager assignments and notification registrations, queues Auth deletion, and immediately revokes/queues optional profile portraits for Storage removal. Financial/operational references follow the approved retention policy. Verify the retained categories actually have an applicable legal/operational basis; do not claim all data is instantly purged. Test text messages, evidence, identity files, legal holds and backup suppression against the promised schedule. The existing worker completes Auth/Storage jobs; **a user-facing completion message is an operator responsibility and is not automatically emailed by the app**. Record when/how it was delivered through the verified contact channel.

Apple permits a reasonable manual deletion process but requires a disclosed timeframe and completion confirmation; ordinary apps should not force users to email/call to initiate it. [Apple account-deletion guidance](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion)

## Commands available now (Linux or Mac)

```sh
flutter pub get
flutter analyze
flutter test
npm ci
npm run test:db
npm run test:security
npm run test:release
npm run test:ios
node scripts/release_preflight.mjs config/release.local.json --platform=ios --config-only
```

Use an owner-approved local copy of `config/release.example.json`, not synthetic fixtures from tests. Keep only public settings in it. The example fails deliberately until populated/approved. `test:ios` checks source plist/manifest keys, resource wiring, icon format, callback scheme, selected-photo access, dependency-source manifests and native build-guard behavior. It cannot verify an archive or App Store acceptance.

## Mac signing and TestFlight handoff

1. Obtain access to a Mac or managed macOS build runner with **Xcode 26+**, a compatible macOS version, Flutter matching this repository, Node 22+ and Python 3. Node must be visible to Xcode's Run Script environment; if installed through a shell version manager, ensure Xcode receives its PATH. No signing secrets belong in git or Dart defines.
2. Run `flutter doctor -v`, `xcodebuild -version` and `xcrun --sdk iphoneos --show-sdk-version`. This project uses Flutter's **Swift Package Manager** integration; absence of a Podfile is intentional. Resolve packages and inspect the resulting lockfile/dependency versions.
3. Open `ios/Runner.xcworkspace`, select the developer team and registered bundle ID. Check certificates/profiles/entitlements for the intended distribution method. Preserve iPhone+iPad support unless product scope explicitly changes.
4. Run the checks above and `node scripts/release_preflight.mjs config/release.local.json --platform=ios`. This verifies local config and tool versions, not certificate validity or deployment.
5. For local simulator demo testing use a Debug build with `config/preview.json`; all roles remain available. Do not use that offline preview as the submission artifact. Android preview packaging is unchanged.
6. Build the release with a unique build number:

   ```sh
   flutter build ipa --release --dart-define-from-file=config/release.local.json --build-number=2
   ```

   Replace `2` with the next unused App Store Connect number. If Xcode signing/export setup needs interaction, configure it in Organizer and repeat; do not bypass the release guard or swap in a debug profile.
7. In Organizer validate the archive, generate/export its privacy report, inspect bundled SDK manifests and signatures, and reconcile App Privacy answers. Check native SDK errors rather than adding unrelated required-reason declarations to suppress warnings.
8. Upload to App Store Connect, complete export-compliance questions, and test with TestFlight. TestFlight builds last up to **90 days**; up to **100 internal App Store Connect testers** and **10,000 external testers** are supported. The first build added for external testing is sent for review. Google Play's personal-account closed-testing rule is not an Apple TestFlight rule. [Apple TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
9. Complete the listing, reviewer packet and acceptance evidence. Choose manual release for client sign-off if desired; do not submit until the gates above are closed.

## Physical-device acceptance matrix

Record device/OS/build, role, test result and evidence. Apple expects testing on the actual supported platforms, not only simulators. [Apple device testing guidance](https://developer.apple.com/help/app-review/before-submitting-for-review/test-compatible-devices)

| Area | Required scenarios |
|---|---|
| Install/lifecycle | Fresh install, update over prior build, cold launch, suspend/resume, low connectivity; no blank screen/crash |
| Screen support | Small iPhone and notched/Dynamic Island iPhone, iPad portrait/landscape and multitasking; keyboard and safe areas do not hide actions |
| Accessibility | VoiceOver labels/focus, Larger Text, contrast, Reduce Motion, screen-reader completion of auth/payment/deletion; do not claim accessibility support in the listing before checking |
| Login | Invite, existing account, invalid password, password recovery link when closed/open, expired link, session expiry, logout and switching users |
| Role boundaries | Resident sees own records; Manager only assigned properties; Admin operations require MFA; role cannot be elevated from client input |
| Resident services | Laundry today/tomorrow and occupied-slot race, complaint/evidence, guardian-controlled minor leave, rules, avatar/photo change |
| Payments | Correct UPI destination/reference, partial payment, duplicate submission, admin verification/reversal; no false success or request for UPI PIN |
| Media | Picker cancellation, limited/denied permissions, iCloud-only photo, supported file/size limits, metadata stripped, private-file access denied to other users |
| Staff | Manager rounds/occupancy/review and Admin finance/approval flows work with synthetic data; no missing desktop-only required action |
| Deletion | All three request routes, duplicate retry, admin handover, job retries after Auth/Storage outage, portrait purge, completion confirmation and legally justified retention |
| Security/storage | Signout clears private UI/session access; restored backup suppression works; verify on-device session protection and lock-screen exposure against the operator's risk model |
| Network/server | Offline/timeout/server rejection and retry, expired session mid-upload, revoked property access, links/support unavailable; useful errors without leaking credentials |
| Notifications | In-app inbox works with no push. If push is later enabled, test allow/deny/revoke, foreground/background/terminated delivery and account switch on real devices |

## Review packet to fill privately in App Store Connect

- Purpose: hostel accommodation management for invited residents and staff in India; three roles in one app.
- Resident account: synthetic active stay, example dues and services available.
- Manager account: assigned to the synthetic property with rounds/bookings to inspect.
- Admin account: synthetic organization data, MFA enrollment/recovery instructions that reviewers can complete without depending on a staff member's personal OTP. Do not disable production MFA or ship secrets in the app.
- Provide exact navigation to payments, identity upload, deletion for every role, guardian flows and fingerprint-status screen. Explain that payment verification is manual and no real payment is needed during review.
- Explain inbox-only notifications, permissions and any prerequisite data/hardware. State the review environment and keep its backend reachable during review.
- Supply a monitored reviewer contact and accurate notes on this release. Credentials and MFA material belong in App Store Connect's private review fields, never this repository.

## Local evidence

See [VALIDATION.md](VALIDATION.md) for commands/results from this pass. No signed iOS build, Simulator run, physical iPhone/iPad run, archive privacy report, App Store Connect upload or review has been performed on this Linux workstation. No remote database migration was applied in this task.
