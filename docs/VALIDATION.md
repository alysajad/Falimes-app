# Apple release preparation — 21 December 2026

Official-source review and fixes completed on Linux. Confirmed individual Apple Developer account and no Mac currently available. See the [App Store checklist](APP_STORE_RELEASE.md) and [Apple privacy inventory](APPLE_APP_PRIVACY.md).

| Check | Result |
| --- | --- |
| Flutter analysis | Passed, no issues |
| Flutter suite | 31 tests passed, including Manager/Admin in-app deletion submission and preservation of all preview demo roles |
| Database suite | 75 checks passed in PGlite: self-only requests, retry/deduplication, cross-role privacy, MFA, last-admin handover, staff erasure/assignment cleanup, immediate portrait-access revocation and removal queue, existing role/finance/guardian rules |
| Security regressions | Passed: pending deletion quota, ownership/private helper grants, restore suppression, financial reference preservation |
| Common release tooling | 3 tests passed |
| iOS source checks | Passed: permission minimization, disabled FCM auto-init, callback scheme, manifest categories/resource wiring, opaque 1024 icon and catalog files |
| iOS build guard / preflight | 6 tests passed: production config, debug demos vs archives, incomplete/preview/push rejection, toolchain/bundle identity, duplicate defines, platform-specific preflight |
| Release example config | Correctly blocked by 15 unresolved configuration checks; no values invented or approval flags changed |
| Native iOS compilation/signing/archive | Not run: no Mac/Xcode available. Source/plugin manifest presence does not prove native resource bundling or SDK signature compliance |
| Deployment / TestFlight / App Store | Not performed. Migration, live Auth/Storage/jobs, policies, account setup, archive validation and device acceptance remain required |

The iOS privacy manifest covers current first-party application processing. Native Firebase/Flutter transitive resources and provider practices need final-archive/operator review. iOS production is inbox-only until APNs setup is explicitly implemented and tested. Account-deletion completion confirmation remains an operator process; it is not automatically emailed. Existing Android preview APK artifacts were not rebuilt for this pass.

---

# Play release preparation — 21 December 2026

Source changes: guarded release/demo configuration, explicit push opt-in configuration, Android backup/device-transfer exclusions and cleartext restriction, shared public legal pages/static generator, release preflight/CI regressions, late-pagination account isolation, physical deletion quota accounting and complete newer-profile-field restore suppression. The pre-existing unfinished security tests were integrated and their HTTP mock was corrected to include the request metadata required by PostgREST.

| Check | Result |
| --- | --- |
| Flutter static analysis | Passed, no issues |
| Flutter tests | 28 passed (21 existing UI tests, 4 account-pagination regressions, 3 release/legal-page tests) |
| PostgreSQL suite | 60 checks passed using in-memory PGlite with mocked Auth |
| Additional security regressions | Passed pending-deletion quota, ownership/private helper grants, repeated restore suppression, personal-field cleanup and retained financial references |
| Release tooling tests | 3 passed: configuration rejection, HTML escaping and public deletion page generation/approval gate |
| Web release-mode preview build | Passed with explicit development/demo defines and locally bundled web resources; no production credentials used |
| Android resource compilation | `aapt2 compile` passed for updated resources; not a signed app or full Gradle/AAB build |
| Browser workflow | Not completed: default cached browser revision absent; explicitly selected cached Chromium then exited with SIGTRAP before page navigation inside the constrained sandbox |
| Live backend / AAB / Play Console | Not tested or changed; signing, legal details, hosted verification, reviewer access and required closed testing remain release gates |

Tests ran in disposable source copies with Bubblewrap network/process/user isolation, read-only cached tools/dependencies, an empty allowlisted environment, 3 GiB scratch filesystem, 240-second CPU/300-second wall limit, 24 GiB virtual-address cap, 512 MiB per-file cap, process/descriptor limits and a 512 MiB Node heap. No dependency installation, external-service probes, real identities or production writes were used. Flutter emitted read-only cache-stamp warnings; analysis/tests/web compilation still completed. Browser evidence and a full signed Android build remain pending. See [release tracker](PLAY_RELEASE.md), [data inventory](DATA_SAFETY.md) and [review packet](PLAY_REVIEW_PACKET.md).

---

# Verification record

Profile personalization and payment simplification, 12 December 2026: 19 Flutter tests passed, including 320 px / 1.6× text validation and staged-avatar selection; 59 PostgreSQL checks passed, including phone normalization, ownership boundaries, replacement cleanup and idempotent retries. `flutter analyze` and the API's Deno type check passed. Web and Android debug builds passed, and the Android APK was installed on the connected device. Profile browser coverage includes malformed-phone rejection, normalized saving, avatar choice, photo upload, cancellation and 320/390/880 px previews. Live Auth/Storage still require the new migration/API deployment and staging checks described in [deployment](DEPLOYMENT.md).

Resident Me redesign, 12 December 2026: `flutter analyze` passed and all 17 Flutter tests passed. New coverage checks collapsed private/account controls, all profile action callbacks, and layout at 320 px with 1.6× text scaling. Browser previews at 320, 390 and 880 px verified profile editing, document disclosure/privacy copy, upload-action visibility and opening/cancelling the deletion-request form. No deletion request was submitted by these browser checks. Web and Android debug builds passed. Screenshot: [resident profile](screenshots/resident-profile.png).

Resident Payments redesign, 12 December 2026: `flutter analyze` passed; all 16 Flutter tests passed, including a 320 px ledger with 1.6× text scaling and submission/history callbacks. Browser checks passed for payment submission, history, navigation, laundry, and staff finance visibility. Payment actions were also checked at 320, 390 and 880 px. The white page and compact ledger retain the existing manual verification workflow. The final amount-alignment adjustment was rechecked with the ledger/navigation tests and responsive previews. Screenshot: [resident payments](screenshots/resident-payments.png).

Local verification on 11 December 2026, Flutter 3.47.7 / Dart 3.13.5, Linux, Node 22.22.1. The client Supabase project was not modified.

| Check | Result |
| --- | --- |
| `flutter analyze` | Passed, no issues |
| `flutter test` | 15 tests passed: exact paise parsing, CSV formula escaping, resident navigation/embedded dues, Android navigation clearance and rapid tab changes, service carousel swipe/wheel/keyboard/selection and curved-strip snapping, reduced motion and large text on short screens, continuous mascot/property animation and reduced motion, IST laundry-window boundaries, clock booking/privacy at 320 px, manager dashboard, narrow sign-in |
| `npm run test:db` | 44 PostgreSQL checks passed using PGlite and mocked Auth claims |
| Deno check for `api` and `jobs` | Passed |
| `flutter build web --release --no-wasm-dry-run --dart-define-from-file=config/local.json` | Passed |
| `flutter build apk --debug --dart-define-from-file=config/local.json` | Passed; local artifact `build/app/outputs/flutter-apk/app-debug.apk` |
| `npm run test:browser` | Passed: resident navigation/payment submission/complaint creation, two-day laundry clock booking/cancellation and occupancy privacy, manager finance visibility, administrator controls; no uncaught browser errors |
| Staged source review | No private credentials found by the pattern scan; local configuration, unrelated inputs, signing files and build outputs excluded |

Database coverage includes resident/property isolation, forbidden role escalation, administrator MFA, anniversary clamping, check-in/billing idempotency, payment retries/duplicate references/partial settlement/reversal, salary and private-complaint restrictions, laundry conflicts, last-admin protection, recurrence, actual task completion, feedback privacy, pagination/report access, retention authority/holds/ID expiry/account erasure, separate minor guardian consent for admission and leave, and immediate assignment revocation.

The database test runs one local PostgreSQL connection; it does not prove concurrent independent production transactions. Hosted Auth, SMTP, Storage, Cron, Firebase/APNs, device behavior, live backup/restore and store signing remain staging/release checks. See [implementation status](IMPLEMENTATION_STATUS.md) and [deployment](DEPLOYMENT.md). These results are not a claim that the production backend is deployed or the client acceptance test is complete.

Laundry revision: only today and tomorrow in hostel time, with a washer selector and AM/PM clock. Forward migration `202612110008_laundry_two_day_window.sql` enforces the rule server-side and preserves existing reservations. Web and Android builds passed; the updated Android APK was installed successfully on the USB-connected device. Screenshots: [phone](screenshots/resident-laundry-clock.png), [desktop](screenshots/resident-laundry-desktop.png).

Visual revision: replaced the paper/pink direction with the lime/mint theme, bundled Nunito, original 3D hostel/house-buddy artwork, rounded surfaces and floating resident navigation. Static analysis and all 7 Flutter tests passed, including the new stay-summary shortcut assertion. The browser suite passed resident payment/support/laundry flows and manager/admin visibility. A final-build smoke check also passed the stay shortcut and payments screen. Reviewed phone layouts at 320 and 390 px and desktop screenshots. Web release and Android debug builds passed; the redesigned APK was installed successfully over USB. This revision did not change the database, Edge Functions or production deployment; their earlier validation results above were not rerun for cosmetic changes.

Updated visual examples: [home](screenshots/resident-home.png), [login](screenshots/login-desktop.png), [services](screenshots/resident-services.png), [payments](screenshots/resident-payments.png), [profile/stay](screenshots/resident-profile.png), [manager](screenshots/manager-dashboard.png). Client visual approval and full assistive-technology acceptance remain outstanding.

Mascot and property-summary revision: static analysis and all 8 Flutter tests passed, including wave/hop movement, reduced-motion handling and the embedded Due shortcut. The mascot test additionally verified tap-to-replay. Browser checks passed at 320/390/880 px for Due/Requests navigation and removal of the duplicate Room summary. Four captured replay frames differed, and the browser reduced-motion preference exposed the static mascot. Web release and Android debug builds passed. The room/bed information remains in the stay details; backend behavior was not changed.

Compact stay-card revision: static analysis and all 9 Flutter tests passed. Browser smoke checks passed at 320/390/880 px for the right-aligned stay button, Due and Requests navigation, with no uncaught browser errors. Reviewed phone screenshots for the smaller mint button/chevron, tighter room/date spacing and smaller summaries. Mascot motion now repeats continuously and property artwork gently floats; both stop for reduced motion, backgrounding or disabled tickers. Web release and Android debug builds passed; the APK was installed over USB and launched successfully.

Floating navigation revision: static analysis and all 11 Flutter tests passed, including a 320-pixel layout with a simulated 34-pixel Android bottom inset and rapid tab changes/scroll reset. Browser navigation smoke checks passed at 320/390/880 pixels. Web release and Android debug builds passed; installed and launched on the USB phone, then inspected a device screenshot to confirm the white capsule clears the system navigation controls.

Services carousel revision: static analysis and all 13 Flutter tests passed. The full browser suite passed resident payment/support/laundry flows and manager/admin visibility. Separate browser checks covered selection/opening at 320/390/880 pixels and reaching all eight resident services. Reviewed phone and browser screenshots; the primary action fits above the floating navigation at these sizes. Web release and Android debug builds passed; installed over USB and opened Services on the phone for visual verification. The Pinterest link was inaccessible, so the user-supplied screenshot informed the design.

Full-screen Services revision (12 December 2026): static analysis and all 14 Flutter tests passed. The full browser suite passed resident payment/support/laundry flows and staff/admin visibility. Additional browser checks passed at 320/390/880 pixels, verified the primary action sits above navigation and reached all eight services. Eight original transparent illustrations are bundled locally; source prompts and paths are recorded in SERVICE_ARTWORK.md. Web release and Android debug builds passed; installed and launched on the USB phone, then checked the full-screen white Services layout in a device screenshot.

Curved service chooser revision: static analysis and all 15 Flutter tests passed, including dragging the preview strip, centering the selected choice and opening the correct service. Browser checks at 320/390/880 pixels verified the compact action opens Leave and the earlier top heading/arrows are removed. Reviewed the arc layout in screenshots. The full browser suite passed resident and staff flows. Web release and Android debug builds passed; installed and launched successfully on the USB phone.
