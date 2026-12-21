# Apple App Privacy inventory — Falimees

Engineering draft, reviewed 21 December 2026. **Operator approval and final-archive verification required before submission.** Google's Data Safety form is a separate declaration; do not copy its answers into Apple's form without mapping them.

Apple requires disclosure of relevant collection by the app **and its third-party partners**, including collection used only to operate the app. App Privacy labels in App Store Connect are separate from the bundled privacy manifest. [Apple App Privacy details](https://developer.apple.com/app-store/app-privacy-details/)

## First-party collection

The Runner manifest declares the categories below as **linked to the user**, **not used for tracking**, for **App Functionality**. They describe the live hosted service, not the isolated offline client preview. All roles are covered; a category can apply only to some roles. Review any additional uses by the real operator before approval.

| Apple category | Falimees source / purpose |
|---|---|
| Name | Profile, guardian/emergency contacts, staff/guest records, payment payer; account and accommodation operations |
| Email address | Pre-account applications, waitlist offers, invited account, recovery, staff administration |
| Phone number | International resident/guardian/emergency phone numbers and operational contacts |
| Physical address | Resident profile and accommodation records |
| Payment info | Submitted transaction references/UPI payment details and evidence; no UPI PIN/card password collected |
| Other financial info | Dues, deposits, adjustments, expenses and staff salary records |
| Purchase history | Rent/payment/charge history for accommodation |
| Emails or text messages | Private complaint and request conversations with staff |
| Photos or videos | User-selected profile photo, identity/evidence/payment images; video recording/upload is not implemented |
| Other user content | Request notes, feedback, leave/guest details and identity-document content |
| User ID | Auth/profile identifiers, staff assignments, record ownership |
| Product interaction | Service requests, reservations, staff actions and account audit events; no advertising analytics feature |
| Other data types | DOB, optional gender response, identity-verification and fingerprint-registration **status**, room/stay records and operational metadata |

Category/purpose keys use Apple's enumerations; the purpose is authentication, service operation, security and support. [Apple data categories](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacycollecteddatatypes/nsprivacycollecteddatatype), [Apple purpose definitions](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacycollecteddatatypes/nsprivacycollecteddatatypepurposes).

Do not claim fingerprint images/templates, microphone recordings, device contact-book access, GPS location, advertising ID or cross-company tracking: those features are not implemented. Address data is declared as contact information; it is not GPS collection. Arbitrary user uploads may contain sensitive information: the operator must specify accepted identity documents, minimize collection, and reassess categories if sensitive/health/biometric processing is introduced.

## SDKs and required-reason APIs

Source inventory from locked Flutter packages:

| Component | Source observation | Archive gate |
|---|---|---|
| `app_links` | iOS privacy manifest present | Confirm packaged resource and invite/recovery behavior |
| `image_picker_ios` | Manifest present; selected-photo flow uses `requestFullMetadata:false` | Test iOS picker/limited access and confirm resource included |
| `shared_preferences_foundation` | Manifest present; UserDefaults reason `1C8F.1` declared by the vendor | Confirm final dependency version/manifest and actual auth persistence behavior |
| `url_launcher_ios` | Manifest present | Confirm packaged manifest and external URL behavior |
| `firebase_messaging` | Wrapper manifest present; native dependencies resolved by SPM | Inspect native FirebaseMessaging/FirebaseInstallations and combined report |
| `firebase_core` | No wrapper `PrivacyInfo.xcprivacy` found in current source tree | Native FirebaseCore/related SPM resources may supply manifests. Absence in the wrapper is **not proof** the archive is missing them |
| Flutter engine | iOS engine artifact unavailable on this Linux host | Resolve on Mac; verify engine manifest, required reasons and SDK signatures |
| Supabase/Dart libraries | App-level data and hosted processing described above | Verify service logs, retention, subprocessors and actual runtime traffic in staging |

Runner's `NSPrivacyAccessedAPITypes` is empty because custom AppDelegate/SceneDelegate code adds no required-reason API calls. Native plugins must carry their own accurate declarations; app-level emptiness does not mean the compiled app uses none. Do not copy reason codes indiscriminately. Generate the Xcode combined privacy report and inspect all resolved dependencies before upload. [Apple SDK requirements](https://developer.apple.com/support/third-party-SDK-requirements/), [manifest structure](https://developer.apple.com/documentation/technotes/tn3184-adding-data-collection-details-to-your-privacy-manifest).

## Push, tracking and infrastructure

Current iOS release guard requires `ENABLE_PUSH=false`; the inbox remains available. Firebase initialization is invoked by the opt-in push path, and native auto-init is disabled. Embedded dependencies still require archive inspection. If APNs/FCM is enabled later, update the manifest and App Privacy inventory for installation/device identifiers and delivery metadata, reconcile any Firebase diagnostics, add the proper native capabilities/configuration, then test permission denial and logout. Do not infer absent SDK collection solely from a Dart flag. [Firebase's auto-initialization documentation](https://firebase.google.com/docs/cloud-messaging/flutter/get-started)

Supabase hosting may retain authentication/security/infrastructure logs (including network identifiers). The operator must confirm actual settings, purposes and retention with providers and map additional identifier/diagnostic categories as needed. No analytics/Crashlytics/ad SDK is intentionally configured by this app; Xcode/vendor reports and real deployment behavior remain the source of truth for the final declaration.

## Approval evidence to retain

- Operator-approved privacy/retention/deletion text and monitored contact.
- Provider list, processing purposes and retention settings for Supabase and any enabled Firebase services.
- Xcode archive privacy report and resolved SDK versions/manifests/signatures.
- App Store Connect App Privacy answers reconciled to this inventory and actual backend processing.
- Staging results for private-file authorization, account deletion including personal content/portraits, completion notification and backup suppression.

Do not submit a “Data Not Collected” label for the production app. The local source checks verify manifest structure and known categories, not the accuracy of unprovided operator practices.
