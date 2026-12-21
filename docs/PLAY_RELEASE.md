# Falimees — Google Play release tracker

Research baseline: 21 December 2026. **Not approved for production.** Initial market: India. Intended users: residents aged 16–17 and adults; Resident, Manager and Admin in one app. Developer account: personal, created after 13 November 2023. Recheck current Console requirements at submission.

Status definitions: **implemented** = source change exists; **local pass** = named local check passed; **blocked** = missing prerequisite; **pending** = must still be demonstrated. None of these means Play approval. Keep screenshots/logs in a private client evidence folder; do not commit account credentials, identity images or production exports.

## Release gates and ownership

| ID | Gate | Owner | Status / required evidence |
| --- | --- | --- | --- |
| R01 | Client-controlled Play account, identity/contact and physical-device verification | Account owner | Pending Console verification; physical non-rooted Android 10+ device |
| R02 | Upload-key custody, Play App Signing, final package ID `com.falimees.falimees` | Account owner + engineer | Blocked: no local release signing; verify key validity and backup outside Git |
| R03 | Real legal entity, monitored support email, approved privacy/retention/deletion terms | Client/legal | Blocked: release example deliberately contains blanks; `LEGAL_APPROVED` must not be set just to pass a build |
| R04 | Public HTTPS privacy/support/deletion pages | Hosting owner | Generator implemented; not deployed. Test all three URLs logged out, without JavaScript, from an external connection; email request must reach an assigned operator |
| R05 | Hosted migrations/functions/Auth/Storage/SMTP/Cron | Backend owner | Pending: docs contain historical missing-RPC observation, not a current live probe. Apply migration 011 and validate all migrations through 011 |
| R06 | Three-role review access, all workflows, Admin MFA | Account owner + QA | Pending: exact submitted AAB, synthetic data, reusable English access instructions, no production-admin credentials; see review packet |
| R07 | Production config, demo exclusion and minimal permissions | Engineer | Implemented: preflight, Android release gate, no demo by default in release builds, explicit push flag, backup exclusions, cleartext disabled. Final AAB inspection remains pending |
| R08 | Target API 36, 64-bit and 16 KB native compatibility | Engineer + QA | Target configuration inspected; final signed bundle and 16 KB device/emulator test pending |
| R09 | Role/property/file isolation and workflow tests | Engineer + QA | Local regressions are in CI. Hosted Auth/Storage, concurrent independent transactions and revocation remain pending |
| R10 | Account erasure and backup restoration | Backend owner + support | Resident local regression covered. Hosted Auth/files/worker retry and manual staff deletion/handover process remain pending; current resident erasure RPC cannot delete staff accounts |
| R11 | Age audience and minor admission | Client/legal + QA | Audience fixed at 16+. Existing guardian rules cover under-18 admission/leave; invitation/admission controls must also exclude under-16 public-release users. Do not equate guardian contact with verified consent |
| R12 | Data safety, content rating, ads, access and applicable Console declarations | Account owner | Pending; complete from actual SDK/backend deployment, using DATA_SAFETY.md inventory |
| R13 | Device/accessibility/upgrade and pre-launch report | QA | Pending physical-device matrix and report from the uploaded release. Browser/UI tests are not substitutes |
| R14 | Closed test and production-access application | Account owner | Pending: minimum 12 continuously opted-in testers for 14 days; recruit 15–20 as a buffer, record real feedback and fixes |
| R15 | Listing assets, descriptions and rights | Client + designer | Pending real release screenshots, icon/feature graphic, support details, font/artwork rights and accurate feature claims |
| R16 | Monitoring, incident contact and restore rehearsal | Operator | Pending: alerts for worker/SMTP failures, payment discrepancies, crash/ANR monitoring, incident escalation and isolated restore evidence |

## Configuration and build procedure

1. Copy `config/release.example.json` to ignored `config/release.local.json`. Use public Supabase credentials only. Never place a service-role key, worker secret, keystore password or FCM service account in Dart defines.
2. Fill the legal values with client-approved text. `RETENTION_NOTICE` must name retained categories, periods, holds and backup handling and match the database retention configuration. `DELETION_TIMELINE` must specify an achievable response/processing timeframe. `PROCESSOR_NOTICE` must identify actual providers, purposes, hosting/transfer arrangements and any other recipients. No duration, legal entity or hosting region has been invented by this implementation.
3. Set standalone public URLs (for example paths `/privacy/`, `/support/`, `/delete-account/`) on the client's HTTPS site. Hash routes still work inside Flutter, but the store links should use the generated static pages. Keep the same approved config/content for app and web.
4. Set `ENABLE_PUSH=false` for inbox-only V1. Only enable it after supplying the matching public Firebase defines and testing mobile delivery, consent, logout, background handling and SDK disclosure. No secret FCM server JSON belongs in client config.
5. Configure ignored `android/key.properties` with the client upload key. Paths are relative to `android/app`, or absolute. Do not create throwaway production signing credentials.
6. Run:

```bash
npm run test:release
npm run release:preflight -- config/release.local.json
npm run build:public -- config/release.local.json
flutter analyze
flutter test
npm run test:db
npm run test:security
flutter build appbundle --release --dart-define-from-file=config/release.local.json
```

Host `build/public/{privacy,support,delete-account}/index.html` at the configured URLs. Test receipt of a synthetic deletion email, not only opening the mail application. Preflight validates local configuration and signing-file presence; it **does not** verify deployed URLs, ownership, policy accuracy, credentials, legal compliance or Play approval.

Use a unique increasing build number for each Play upload. Inspect the AAB in App Bundle Explorer: target SDK, package ID, permissions, ABI coverage, signing and 16 KB compatibility. Debug manifests/APKs are not evidence for release configuration. Maintain separate development preview builds using `--dart-define=APP_ENV=development --dart-define=ENABLE_DEMO=true`; never submit a demo preview instead of the production app.

## Test matrix and acceptance

| Area | Scenarios | Pass evidence |
| --- | --- | --- |
| Access | Resident A/B, managers of different properties, Admin AAL1/AAL2, suspended/reassigned users; direct RPC and file requests | No cross-account/property disclosure or unauthorized writes; revoked access immediately denied |
| Sessions | Expiry/recovery, logout during reads, switching accounts while pages load, restart, app backup/restore | No old-user rows or sessions restored; successful recovery and MFA |
| Payments | Duplicate references/retries, partial payments, reversals, concurrent verification | Exactly-once ledger effects, no manager/resident final approval; correct outstanding balance |
| Laundry | Today/tomorrow in IST, midnight, cancellation cutoff, simultaneous reservations | No duplicate machine/slot; server rejects outside-window bookings |
| Minors | Age 16/17/adult, verified DOB correction, guardian admission and separate leave consent, under-16 invitation/admission prevention | Audience matches actual allowed users; guardian verification evidence retained appropriately |
| Media | Ownership, verified-ID restrictions, malformed/oversized images, abandoned uploads, replacement, pending deletion quota | Unauthorized reads denied; purge confirmed before quota release |
| Deletion | Request without app, active stay with dues, holds, worker failure/retry, staff account handover, restore suppression | Requests accepted; transparent retention; real Auth/files/tokens erased; restored data not resurrected |
| Android | Minimum supported API 24; representative API 29/33/35/36; low-memory device; 16 KB environment | Install, upgrade, cold start, resume, offline/reconnect and deep links pass |
| Accessibility | 320 px width, 200% text, TalkBack, keyboard, Android navigation, reduced motion | No clipped actions, hidden fields or inaccessible essential controls |
| Messaging | Permission denied, inbox-only build, enabled push, token refresh, offline logout and different-account login | Inbox works without push; no personal details in notification previews or wrong-account registrations |
| Operations | Scheduler outages/retries, SMTP recovery, backup export/isolated restore | Named owner can detect failures and recover without restoring erased information |

Record build/version, device/OS, principal role (no credentials), steps, expected/actual result, evidence location, owner and retest date. No unresolved critical/high security finding or core-workflow failure may remain at release.

## Testing and submission sequence

Internal Play track → hosted and device acceptance → closed testing (12/14 minimum, genuine usage/feedback) → fix and retest → resolve pre-launch report findings → production-access questionnaire → submit exact verified AAB for India → monitor initial release and prepare corrective updates. Do not promise a review duration or treat passing the tester threshold as automatic production approval.

## Official and supplementary references

- [Personal-account testing](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en), [device verification](https://support.google.com/googleplay/android-developer/answer/14316361?hl=en).
- [Target API](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en), [16 KB compatibility](https://developer.android.com/guide/practices/page-sizes), [Flutter release signing](https://docs.flutter.dev/deployment/android).
- [App content/privacy](https://support.google.com/googleplay/android-developer/answer/9859455), [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en), [deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en).
- [Audience](https://support.google.com/googleplay/android-developer/answer/9867159?hl=en), [app access](https://support.google.com/googleplay/android-developer/answer/15748846?hl=en), [photo permissions](https://support.google.com/googleplay/android-developer/answer/16935362?rd=1).
- [Payments](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en-GB): hostel rent and physical accommodation/services are not digital-feature purchases; reassess if monetization changes.
- [Pre-launch reports](https://support.google.com/googleplay/android-developer/answer/9842757), [OWASP MASVS](https://mas.owasp.org/MASVS/02-Frontispiece/): defensive guidance, not an OWASP certification or a Google requirement to use this checklist.
- [MeitY rules/enforcement timeline](https://www.meity.gov.in/documents/act-and-policies/digital-personal-data-protection-rules-2025-gDOxUjMtQWa): client legal review must account for phased commencement.
- [Android developer login-review experience](https://www.reddit.com/r/androiddev/comments/1ydcts6/android_app_publishing/): anecdotal motivation to rehearse credentials, not policy or a promised outcome.
