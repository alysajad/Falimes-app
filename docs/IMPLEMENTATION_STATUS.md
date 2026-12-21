# Implementation and release status

The approved PRD is the scope baseline. This document distinguishes implemented code from deployment and acceptance evidence; it does not replace the client approval register.

| Area | Implemented | Validation / remaining work |
| --- | --- | --- |
| Discovery and admissions | Store landing page, searchable listings, referrals, approval, timed offers and activation | See [staging checklist](ADMISSIONS.md) for provider and device checks |
| Roles and access | Admin-approved resident provisioning, property-scoped manager access, admin TOTP gate, suspension and last-admin protection | PostgreSQL policy tests; hosted invitation, callback and recovery checks required |
| Admission and stays | Profile/guardian/ID review, reservations, check-in, moves, transfers, checkout | Transactional command tests; multi-device concurrency and minor pilot cases required |
| Finance | Integer paise, anniversary billing, partial evidence, manager review, admin verification/reversal, deposits/refunds, expenses/salaries | Database tests; reconcile against client bank examples and opening balances |
| Operations | Complaints/escalation, recurring cleaning/waste tasks with actual completion, maintenance, guests, leave, fingerprint status, notices | Recurrence tests and UI flows; staff acceptance needed |
| Laundry | Today/tomorrow hourly slots, per-day limits, conflicts, cancellation and maintenance blocking | Database constraints tested; actual concurrent hosted requests still to test |
| Feedback/reports | Restricted authors, minimum-size manager summaries, redacted feedback publication, property finance and monthly operations, manager activity, CSV audit | Permission tests; no formal accounting, automated payroll or historical balance snapshots |
| Private uploads | JPEG compression/normalization, private API reads, audited access, quota ceiling, rejected-ID replacement | Type-checked Edge code; live Storage/network-failure checks required |
| Retention/deletion | Approved-policy settings, holds, ID deadlines, profile/Auth erasure jobs, deletion manifests, retryable media purge | PostgreSQL tests; hosted Auth/Storage erasure and restore rehearsal required |
| Notifications | Persistent inbox, due reminders/notices, FCM opt-in, service worker with retries | Code/type checks; client Firebase/APNs credentials and physical-device verification needed |
| Design | Responsive Flutter shell, revised lime/mint theme, Nunito typography, floating navigation, original 3D art/icons, local fonts | Widget/browser checks; client visual review and accessibility/device testing |
| Delivery | Flutter Android/iOS/web projects, migrations, functions, CI, deployment and recovery scripts | Web and debug Android builds; production deployment and iOS signing not performed here |

Important implementation boundaries:

- Demo actions are in-memory examples, not a substitute for backend authorization. Demo retention/account-erasure actions deliberately require the live admin workspace.
- Business-record periods are client configuration. Financial/audit identifiers remain after personal-detail redaction; full accounting destruction/archival requires a separate approved procedure.
- Recurring task cadence is daily or weekly. Laundry uses the approved 60-minute default. Wider recurrence/slot customization can be added after pilot feedback.
- Lists initially load recent records and offer older finance/operations pages. Search filters loaded records; reporting totals are server-wide within the user's scope.
- Manager activity is an entry/review count, not a subjective performance score. No AI chatbot, biometric hardware integration, payment gateway, parent login, cleaner/security role or formal payroll is included in V1.
- Server commands provide durable idempotency for the same request ID. Offline forms do not claim success, and the app is not an offline financial ledger.
- Client-owned SMTP, final support/legal details, retention approval, signing, Firebase configuration and a proven encrypted backup destination are launch dependencies. The public project key alone does not authorize deployment operations.

See `test/widget_test.dart`, `scripts/test_database.mjs` and `scripts/test_browser.mjs` for executable checks. PGlite uses real PostgreSQL with mocked Auth and one connection; it cannot prove hosted Supabase behavior or simultaneous independent transactions. No production release should be described as accepted until the remaining PRD acceptance cases pass in staging with the client.
