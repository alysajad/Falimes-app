# Falimees V1: Architecture

**Status:** Scope approved for implementation; launch decisions remain in the client approval register.
**Version:** 1.0
**Prepared:** 11 December 2026

Requirements authority: [PRD](PRD.md). Screen journeys and transitions: [Flows](flow.md). This is an implementation specification, not a claim that infrastructure or application code has been deployed.

## 1. Architecture decisions

| Decision | Choice and consequence |
|---|---|
| Client | One Flutter repository, resident mobile and staff web entry points; shared Dart domain/services/widgets |
| Backend | Supabase Auth, PostgreSQL, private Storage, Edge Functions and scheduled jobs |
| Authorization | Database row-level security (RLS), explicit server actor checks, MFA for administrator access |
| Hosting | Cloudflare Pages Free for staff app, public download page and privacy/support/deletion pages |
| Email | Resend API for admissions and Supabase custom SMTP for staff and account recovery |
| Push | FCM for resident apps, with APNs configuration for iOS; no Firebase database/storage/functions |
| Critical writes | PostgreSQL transactions through named RPCs; no client-side financial/occupancy finalization |
| Media | Bounded private images with server-issued upload reservations and access audit |
| Background work | Postgres cron for billing/task instances/cleanup; Edge Functions for external delivery |
| Analytics | Scoped SQL queries/views; no separate analytics warehouse or AI service |
| Offline | No queued financial, booking, or approval mutations; show last refresh and connectivity state |
| Cost boundary | Free plans only; capacity failure is visible; no automatic upgrade |

Supabase fits the relational relationships among stays, beds, charges, allocations, property scope, and reporting. Firebase serves only as the push transport. [RLS documentation](https://supabase.com/docs/guides/database/postgres/row-level-security), [FCM documentation](https://firebase.google.com/docs/cloud-messaging).

## 2. Runtime boundaries

| From | To | Purpose / trust boundary |
|---|---|---|
| Resident Flutter app / staff Flutter web | Supabase Auth | Invite acceptance, verified login, reset, session refresh, admin MFA |
| Authenticated client | PostgREST / read views | Paginated permitted records; RLS applies |
| Authenticated client | PostgreSQL RPC | Validated business commands with one transaction and application audit |
| Authenticated client | Edge Function | Invitations, private media access, export preparation, deletion request initiation |
| Server jobs | PostgreSQL | Idempotent charges, task instances, expiry and outbox events |
| Outbox worker | FCM | Generic resident push referencing a protected in-app record |
| Auth service | Resend SMTP | Invitations, verification, password reset |
| Named client backup machine | Database and private files | Daily encrypted off-site exports; service credentials held outside apps |

The browser/mobile app is untrusted. A hidden control is not authorization. Service-role credentials bypass RLS and therefore belong only in restricted server/backup environments. Each Edge Function using those credentials must independently authorize the caller and constrain data scope.

## 3. Flutter structure and design system

Use Flutter stable and compatible stable packages at project initialization; pin resolved versions in the lockfile. Direct dependencies: `supabase_flutter`, `go_router`, `flutter_riverpod`, `firebase_core`, `firebase_messaging`, `intl`, `image_picker` for system image/camera selection, and `image` for bounded image normalization/compression. Accept JPEG/PNG in the cross-platform upload pipeline; handle unsupported source formats with a readable request to choose/export JPEG/PNG rather than accepting unreadable bytes. Do not add an HTTP abstraction over the Supabase SDK, a second state-management framework, or a custom authentication service.

Package references: [Supabase Flutter](https://pub.dev/packages/supabase_flutter), [GoRouter](https://pub.dev/packages/go_router), [Riverpod](https://pub.dev/packages/flutter_riverpod), [image picker](https://pub.dev/packages/image_picker), [Dart image library](https://pub.dev/packages/image). Check platform SDK minimums during initial device compatibility testing; do not infer support for older devices from the product capacity target.

Proposed structure, to be created during application development:

```text
lib/
  main_resident.dart
  main_staff.dart
  app/                 routing, startup, session and role guards
  theme/               tokens, typography, ThemeExtension, component styles
  shared/              validated value types, widgets, errors, pagination
  features/            auth, admission, stays, payments, operations, services, reports
assets/                fonts + licenses, original 3D illustrations
supabase/
  migrations/          schema, constraints, grants, policies, functions, seed fixtures
  functions/           privileged integrations and delivery workers
test/                  unit and widget checks
integration_test/      resident/staff acceptance journeys
```

Implement feature-local screens/controllers with shared data services for reused operations. Store business rules in the database for authoritative execution; Dart validates for feedback only. Currency uses an integer-paise value type with formatting; never use floating point for money.

### Theme and assets (REQ-23)

Implement the PRD palette and typography as semantic tokens: background, surface, text, muted text, primary, primary label, secondary, divider, focus, success, warning, pending and error. Use the shared `Palette`, `FreshBackdrop`, `SurfaceCard`, `FeatureIcon` and `StatusBadge` components. Avoid per-screen hard-coded color variants.

Bundle Nunito for the rounded wordmark, headings and UI text, with DM Sans available for data typography. Keep licenses with fonts. Do not fetch fonts or decoration from external URLs at runtime. Original generated hostel and house-buddy illustrations are bundled PNG assets; the supplied reference remains documentation-only.

Use `GreetingMascot`, `PropertyHero`, `SurfaceCard`, `FeatureIcon`, `FalimeesArt`, `MoneySummary`, `StatusBadge`, `ApprovalPanel`, `PrivateImageField`, `Timeline`, `SlotPicker`, and `AdaptiveDataTable`. Components expose semantics, loading/error states, focus and disabled states. Use ordinary accessible navigation controls under the floating resident bar. The decorative wordmark gets one readable accessibility label.

At widths below 600, use a single content column. Between 600–1023, use wider cards/two columns only where reading order remains clear. Staff sidebar starts at 1024. Text scaling can force layouts back to a single column; never require fixed-height text containers. Resident bottom navigation remains labelled and visible across tab destinations.

Use short content transitions, 150–200 ms, disabled when reduced motion is requested. Show full amounts and dates. Wide exports do not justify unreadable on-screen tables: prioritize essential columns and open detail views.

## 4. Data model

### Common conventions

- UUID primary keys; `created_at`, `updated_at`, and immutable creator/actor references where applicable.
- `timestamptz` in UTC for events; `date` for billing periods and local operational dates; organization timezone `Asia/Kolkata`.
- `bigint` paise for amounts with checks for permissible signs and bounds; currency fixed to INR.
- Separate `effective_at`/external payment date from server `recorded_at`/approval time. Backdated changes retain both and update affected reports.
- Required `property_id` on property-owned records. Composite foreign keys or trusted command validation prevent cross-property parent/child mismatches.
- Immutable historical property/name snapshots only where needed for receipts and audits. Restrict snapshots like the original record; never use them as a bypass around current authorization.
- Archive referenced configuration; no cascade deletion of financial/stay/audit history from a profile or property deletion.

### Entity groups

| Group | Main tables and fields | Invariants |
|---|---|---|
| Access | `app_users(auth_user_id, role, status)`, `manager_properties`, `invitations(email, property_id, expires_at, state)` | Role is server-controlled; one app role/user; assignments are explicit; protect final admin |
| Admission | `resident_profiles`, `guardian_contacts`, `consent_events`, `identity_submissions` | Resident owns profile; sensitive rows separate; verified ID references immutable reviewed submission |
| Inventory | `properties`, `rooms`, `beds`, `bed_blocks` | Room/bed belongs to exactly one property; unique human labels within parent |
| Accommodation | `booking_requests`, `bed_allocations`, `stay_segments`, `transfer_requests` | One live allocation per bed and per resident; occupied allocation references one open stay segment |
| Billing | `billing_accounts`, `rent_versions`, `charges`, `charge_adjustments` | Billing anchor survives transfers; one recurring charge/account/period/type |
| Payments | `payment_submissions`, `payment_reviews`, `verified_payments`, `payment_allocations`, `payment_reversals` | Unique recipient-account/reference; full verified amount allocated; allocated total cannot exceed remaining charge |
| Deposits | `deposit_events`, `refunds` | Deposit balance derived from approved events; refunds/deductions cannot exceed eligible held amount |
| Expenses | `expenses`, `expense_reviews`, `expense_payment_submissions`, `expense_disbursements` | Admin authorizes expense and confirms cash event; disbursements capped at approved unspent amount |
| Salaries | `staff_payees`, `salary_records`, `salary_disbursements` | Admin-only tables, views, files, and totals; no login required for a payee |
| Operations | `task_templates`, `task_instances`, `task_log_events`, `maintenance_issues` | Unique recurring instance/template/due time; preserve actual and entered timestamps |
| Support | `tickets`, `ticket_messages`, `ticket_events` | Property scope plus `admin_only` visibility; preserve transition history |
| Ratings | `ratings`, `published_feedback` | Unique resident/week; raw table unavailable to managers; published text has no author linkage exposed |
| Laundry | `machines`, `machine_slots`, `laundry_reservations` | Fixed generated slots cannot overlap for a machine; booking starts today or tomorrow in Asia/Kolkata; one active reservation/slot and resident/day |
| Guests/leave | `guest_visits`, `leave_requests`, `leave_events` | Active resident validation; guardian event tied to request version before minor approval |
| Other services | `fingerprint_status_events`, `content_items`, `content_versions` | No fingerprint payload; published content scope and revision retained |
| Infrastructure | `attachments`, `upload_reservations`, `notifications`, `delivery_outbox`, `audit_events`, `command_results`, `deletion_requests`, `deletion_manifest` | Server-only audit/outbox fields; idempotency keys tied to caller + operation |

### Database constraints

Create partial unique indexes on live allocations by bed and by resident. A live allocation is `reserved` or `occupied`; transfer updates/releases both allocations in one transaction. Lock affected beds in stable ID order to avoid deadlock. Reject a bed marked unavailable, already allocated, or belonging to the wrong property.

Use one billing account per continuous resident membership; stay segments record room/property changes. Recurring-charge uniqueness is `(billing_account_id, period_start, charge_type)` for monthly rent. Capture the selected rent version and property attribution on each charge. Preserve the original anniversary day when clamping February/short-month dates.

Payment reference uniqueness applies to recipient account + normalized reference across submitted/verified records; a correction remains a version of the same submission rather than an unrelated duplicate. Validation allows resubmitting a rejected transaction through its original record. Lock charge/payment/deposit rows before allocating or refunding. Do not permit direct updates to posted monetary events.

Slot generation uses configured machine hours and duration. A unique active reservation references a generated slot. Staff changing duration/hours cannot rewrite reserved slots; changes affect future unreserved slots. Treat touching slot boundaries as nonoverlapping.

## 5. Authorization design

### Database policy matrix

| Resource | Resident policy | Manager policy | Admin policy |
|---|---|---|---|
| Current operational profile | Own | Resident currently invited/active at assigned property | All with MFA |
| Historical stay/finance | Own | Record's historical property is assigned; limited snapshot, not full current profile | All with MFA |
| Guardian contact/consent | Own | Current property only; necessary operational fields | All with MFA |
| Identity submission/media | Own | Verification status view only | All with MFA; audited download |
| Tickets | Own | Assigned property AND not admin-only | All with MFA |
| Ratings | Own | No raw-table access; approved aggregate endpoint/redacted publication | Raw data with MFA |
| Salaries | Deny | Deny including derived totals | All with MFA |
| Operational records | Applicable public summary/own service rows | Assigned property | All with MFA |
| Audit/outbox/internal command records | No direct access | No direct access; sanitized timelines only | Sanitized audit endpoint; no write |

All authenticated reads check an active `app_users` record. Resolve current roles/assignments from database tables rather than trusting editable profile metadata or indefinitely cached JWT role claims. Block uninvited/disabled accounts even if they possess a valid Auth token.

Separate resident-editable admission fields from verified birth date and guardian-contact versions. Minor eligibility uses the verified date of birth as of the requested departure date; a missing verified date fails approval rather than defaulting to adult. Changes to a verified birth date require administrator review and reevaluation of pending leave requests. Guardian confirmation references the verified contact version and leave-request version; editing either invalidates prior confirmation for the changed request.

Admin policies require both admin role and `aal2` assurance, except the minimal self-profile and MFA-enrollment operations needed to establish an MFA session. Manager/resident policies must not accidentally grant lower-assurance admin sessions access through a generic authenticated branch. Reset MFA only through the documented recovery workflow, with session revocation and audit.

Enable RLS for each exposed table and private storage metadata. Revoke broad insert/update grants on protected data. Use security-invoker read views where possible. Narrow security-definer RPCs must set a fixed search path, schema-qualify objects, verify `auth.uid()`/active role/assurance/property, and revoke public execution. Do not accept a client-supplied actor or trust a supplied `property_id` without validating the referenced resource.

Manager rating summaries allow completed calendar-week or calendar-month buckets, require at least five distinct residents per visible bucket, and return no identifying dimensions. Avoid arbitrary subset filters that allow differencing to identify a respondent. Admin-redacted comments use a separate publication table without author ID or precise source submission time in manager responses.

Suspension or assignment removal denies subsequent protected database/API requests. An already issued media URL can remain valid for its maximum 60-second lifetime; document this bound rather than claiming instant revocation of downloaded content. Revoke refresh sessions and clear application caches on logout/disable.

## 6. Business command interfaces

Transport: Supabase authenticated RPC for transactional data changes; Edge Function for Auth Admin, media and external services. Use a client-generated UUID `request_id` for retryable mutations. Persist the result in the same transaction as the business write; a repeated identical command returns its original result. Reject key reuse with a different payload.

Responses use a consistent envelope: `data`, or `error { code, message, field_errors?, retryable }`, plus a correlation ID. Never include private database details in errors. Standard codes: `UNAUTHENTICATED`, `FORBIDDEN`, `VALIDATION`, `CONFLICT`, `STALE_VERSION`, `QUOTA_REACHED`, `RATE_LIMITED`, `TEMPORARY_FAILURE`.

| Command | Actor | Minimum input / output | Required checks |
|---|---|---|---|
| `hostel_catalogue` | Public | Published fields and free bed count | Excludes payments, bed labels and private media |
| `api/apply` | Public | Contact, consent, property, move-in, preferences | Edge calls service-only submission with rate limits and request ID |
| `application_response` | Holder of private email code | Confirm offer or withdraw | Locks queue and rotates code |
| `admission_action`, `admission_desk` | Assigned manager or administrator | Referrals and approved contacts | Publishing, review, rejection and resend require admin MFA |
| `api/invite` | Administrator | Staff email, staff role and property | Staff only. Resident invitations use the [admissions worker](docs/ADMISSIONS.md) |
| `submit_admission` | Resident | profile fields, guardian details / completeness | Own invited record; protect staff verification fields |
| `verify_identity` | Admin | submission ID, expected version, decision, reason / status | MFA, reviewed file version, immutable decision event |
| `approve_booking` | Manager/admin | booking ID, bed ID, expiry / reservation | Scope, bed lock, resident uniqueness, admission progress surfaced |
| `check_in` | Manager/admin | allocation ID, confirmed date / active stay and first charge | Verified admission/guardian requirements; dues may remain outstanding |
| `move_within_property` | Manager/admin | resident, destination bed, reason / new segment | Same property; atomic release/allocate; preserve billing account |
| `approve_transfer` | Admin | transfer request, destination bed, effective time / segments | Both properties, MFA; no duplicate residency; next-cycle rent decision explicit |
| `check_out` | Manager/admin | resident, actual date, reason / checkout and settlement summary | Lock stay, end future billing, release bed, cancel future services |
| `submit_payment` | Resident | charge allocation intent, amount, reference, payee, date, payer, optional attachment / pending ID | Own billing account, valid destination snapshot, duplicate reference, positive amount |
| `review_payment` | Manager/admin | submission, version, recommendation, notes / review state | Property scope; no balance write |
| `finalize_payment` | Admin | submission, version, decision, allocations, bank-check confirmation / receipt or rejection | MFA, current outstanding balances, complete allocation, reference uniqueness |
| `adjust_charge`, `reverse_payment`, `record_refund` | Admin | referenced event, amount, effective date, reason, external ref where needed / linked financial event | MFA; money constraints, no history rewrite |
| `submit_expense`, `submit_expense_payment` | Manager/admin | category/amount/evidence or approved expense payment evidence / pending record | Property; salary category disallowed; no cash finalization |
| `approve_expense`, `confirm_disbursement`, `record_salary_payment` | Admin | record, decision/amount/reference / approved event | MFA; authorized remaining amount, duplicate prevention |
| `record_task`, `transition_ticket` | Manager/admin; resident for own reply/reopen | record, version, status/notes / event | Allowed transition, scope, admin-only confidentiality |
| `submit_rating` | Resident | week, score, optional comment / own rating | Active stay; correct property/date; unique resident/week |
| `reserve_laundry`, `cancel_laundry` | Resident or scoped staff | slot/reservation, reason for staff cancellation / reservation | Lock slot, active stay, today/tomorrow in Asia/Kolkata, daily limit, cutoff, maintenance |
| `record_guest_event` | Manager/admin | host, guest details, entry/exit / visit | Active host and property; sensible times |
| `decide_leave`, `record_leave_event` | Manager/admin | request version, decision, guardian confirmation or departure/return / updated state | Minor confirmation matches current times/version; admin cannot bypass |
| `request_upload`, `complete_upload`, `get_media_access` (Edge) | Permitted record owner/staff | parent record/purpose, bytes/type/checksum / reservation or short-lived access | Authorize exact parent; byte reservation, MIME/size validation, ID/salary rules, audit |
| `export_report` (Edge/RPC) | Authorized role | report type, allowed filters / scoped CSV | Apply same source visibility; suppress sensitive fields; audit export |
| `request_deletion` | Resident; public intake with verification | request / tracking number | No immediate anonymous deletion; verify identity before processing |

Operational commands produce the audit and in-app notification/outbox records in the same transaction. API field names and versioned migrations are the source of truth during implementation; changing business semantics requires a PRD revision.

## 7. Key transactions and scheduling

### Payments and deposits (REQ-06–REQ-08)

`finalize_payment` locks the submission and affected charges, rechecks authorization and version, validates bank verification, inserts one verified event and allocations, updates balances/projections, emits the audit/notification, and commits. A failure rolls back the complete operation. No FCM call takes place inside the database transaction.

Use deterministic allocation IDs/constraints and posted-event uniqueness. Treat reversals as compensating events linked to the original. Reject refund amounts greater than unrefunded eligible balances. Closing a stay does not delete its billing account. Pending payment proof does not count as cash or reduce arrears.

Scheduled billing runs daily in local-date terms, selecting all missing periods due through today. Catch up safely after downtime without duplicating a previously generated charge. Clamp against the original anniversary day, not the last generated date. A check-out effective before a period start prevents that period's charge. Staff must separately adjust any already-issued charge. Opening balances never create external-payment events.

### Occupancy and services (REQ-05, REQ-12–REQ-14)

Reservation approval locks the target bed and resident allocation. Check-in converts the same reservation into occupancy. Expiry releases only reservations still pending check-in. Checkout cancels future laundry reservations and future leave requests, ends current stay access, and starts the final-move-out retention clock. Preserve historical guest/leave records; flag an open visit for staff review rather than inventing an exit time.

Cross-hostel transfer locks source/destination beds, closes/opens stay segments in one transaction, updates current property, and cancels incompatible future source-property services. Preserve old charges/payments under their historical property; next-cycle charges use the new property and explicitly approved rent version. Existing deposit remains attributed to its receiving property until an admin records a transfer/settlement event; no hidden cash movement.

### Scheduled jobs

| Job | Schedule / bounds | Recovery |
|---|---|---|
| Rent generation | Daily; batch active accounts by due local date | Missing-period catch-up; unique period keys |
| Task/slot generation | Daily; limited forward horizon | Unique instance/slot keys; skip already generated records |
| Reservation expiry / overdue flags | Every 15 minutes, bounded batch | Recheck current state; late execution cannot overwrite staff action |
| Outbox dispatch | Every minute while backlog exists, bounded rate | Retry with backoff, dedupe delivery key, dead-letter after five failures |
| Media/retention cleanup | Daily bounded batch | Purge only approved-expired records; retries update deletion manifest |
| Quota and backup-age checks | Daily plus transactional upload-byte accounting | Admin alert; never auto-upgrade or delete retained evidence |

Supabase Cron can run database functions or invoke an Edge Function. Bound job execution and avoid unnecessary per-user jobs. [Cron documentation](https://supabase.com/docs/guides/cron).

## 8. Media, retention, and capacity

Create private buckets for identity, resident evidence, operational attachments, and salary evidence. Object paths use opaque attachment IDs, never resident names or document numbers. Do not put identifiers into public URLs. No public image transformations or permanently reusable download tokens.

For identity and salary buckets, deny direct authenticated-client object reads; issue access only through the audited, actor-checked media endpoint. That endpoint creates a URL valid for at most 60 seconds after checking owner/admin permissions. Metadata status views never contain a downloadable path/token. Bound input file dimensions and decoding work to prevent a small compressed file from exhausting server/client memory.

Upload sequence: authorize parent and purpose → atomically reserve bytes → issue short-lived upload permission → client uploads to a pending object → server validates actual size/type/checksum and image decoding → attach verified object → release/reconcile reservation. Delete abandoned pending objects after 24 hours. Reject mismatch and release reservation. File extension/MIME declared by the client is not sufficient validation. Normalize images and strip EXIF/location metadata; prohibit active formats and documents outside the image-only V1 policy.

Client compression targets the PRD caps; server validation enforces them. An unreadable image fails admission review rather than being accepted to save bytes. Preserve previous verified submission until an admin verifies a replacement, then apply the approved superseded-file policy. Record actual bytes and count active plus reserved bytes for the 90% admission threshold. Reconcile ledger versus bucket usage daily.

Do not treat Supabase's shared 1 GB allowance as 1 GB per bucket/property. Database, egress, email, and function limits have separate monitoring. A low user count does not imply low file usage. The 70% warning/90% new-upload stop policy leaves headroom but does not prevent all upstream service limits; handle provider failures explicitly. [Supabase pricing](https://supabase.com/pricing).

Before production, C04 must supply retention durations for unadmitted applicants, superseded IDs, guardian records, guest logs, complaints, payment proofs, financial records, and audit records. Until that approval, use synthetic data and do not enable destructive retention jobs on real data. The settled ID rule is residency plus 90 days after final checkout; a client-authorized hold requires reason, approver and review date.

Account deletion revokes access and removes eligible identity/contact/media data while preserving the minimum authorized business references. Replace direct auth foreign keys with retained internal resident IDs where necessary; avoid cascading deletes. Restoration must apply the latest deletion manifest before exposing restored data.

## 9. Reports, notifications, and errors

Implement the PRD metric formulas with scoped queries over source events. Use local-date windows converted to UTC boundaries. Historical occupancy uses stay segments and bed-block intervals; a current inventory count cannot reconstruct past availability. Label snapshot comparisons and include timestamps/denominators.

Start with indexed SQL views/RPCs. Add aggregate tables only after measured query cost warrants them, with a tested reconciliation job. Manager reports must not derive salary amounts by subtracting other visible totals. Restrict anonymous/manager rating APIs to allowed fixed buckets and privacy thresholds. Escape spreadsheet formula prefixes in CSV cells and strip prohibited data columns server-side.

An outbox worker creates retries independently of the committed business result. Push is a hint to fetch the authenticated record. A failed push must not cause re-approval or re-booking. Remove stale device tokens, bind registration to the logged-in user, and remove binding on logout. Staff queues work without push permission. FCM/APNs configuration uses client-owned accounts. [FCM](https://firebase.google.com/docs/cloud-messaging).

Show actionable errors: "This slot was just reserved. Choose another time", "Your payment is still awaiting verification", or "Document uploads are paused because storage is full. Contact the hostel office." Do not show success until the server confirms. On timeout, query by `request_id` before allowing a duplicate retry. Include sanitized correlation IDs in logs; exclude raw documents, guardian notes, payment proof and secrets.

## 10. Environments, release, and recovery

### Environments and ownership

Use local Supabase for development and automated integration tests; use one staging and one production project only where the free-project allowance permits. Destroy/reset synthetic staging data instead of spending production space. Client owns accounts and secrets; deployment operators receive necessary privileges only. Separate test and production FCM/APNs identifiers. No production data in screenshots, test fixtures, or design demonstrations.

Place database schema, RLS, storage policies, functions, and configuration in migrations/source control. Deploy schema-compatible server changes before client versions. Keep the previous web build and mobile-compatible APIs during rollout. Destructive migrations require a verified backup and a specific rollback/forward-fix plan. Do not automatically roll back posted financial events.

Cloudflare Pages serves the built Flutter web assets and plain public support/privacy/deletion pages. Configure route fallback, HTTPS and environment-specific API settings. Only public Supabase URL/publishable keys belong in the bundle. Domain and store memberships remain separate costs. [Cloudflare Pages limits](https://developers.cloudflare.com/pages/platform/limits/).

### Backups and restoration

Free Supabase projects need separately operated exports; a database backup does not include Storage objects. [Backup documentation](https://supabase.com/docs/guides/platform/backups).

The proposed operator runs daily database dumps and incremental object copies on an existing client-owned machine into encrypted storage. Keep backup credentials out of the app and provide least-privilege access where supported. Record timestamp, schema version, file inventory/checksums, success/failure, and retention/deletion manifest. Verify that Auth identities and required schema metadata are included in the chosen restore procedure; do not assume an application-table export alone restores authentication.

Proposed backup objective: no more than 24 hours of data loss when scheduled backups succeed. Alert after 26 hours without success. A recovery-time commitment requires a timed pilot restore and a named available operator; the free hosting plan does not establish one. C07 must approve backup device availability, destination capacity, retention and responsibility before launch.

Restore drill: create an isolated target → restore schema/configuration/data/Auth mappings → restore permitted files → apply newest deletion manifest/holds → reconfigure secrets and email/push → reconcile charge/payment/occupancy totals → run access tests → obtain client release approval before redirecting clients. Restrict restored data until deletion suppression and RLS checks pass.

## 11. Verification and delivery gates

| Layer | Required checks |
|---|---|
| SQL unit/integration | Constraints, concurrent allocation, financial conservation, anniversary/leap-year billing, refund bounds, idempotent retries |
| RLS and storage | Resident A/B, manager assigned/unassigned/removed, admin aal1/aal2, disabled users, applicant/former-resident states, direct URL/API and report attacks |
| Edge Functions | Scope/role validation despite service role, malformed file uploads, quota races, secret-safe errors, replay handling |
| Flutter unit/widget | Money/date formatting, role-aware routing, disabled controls, navigation semantics, all error/empty states, text scaling |
| End-to-end | PRD AT-01 through AT-24 on Android, iOS, desktop and narrow staff web |
| Design review | Home, Payments, laundry, complaint detail, manager Dashboard, admin payment approval; supplied style with original content |
| Operations | Email throttling, FCM failure, paused/exhausted service behavior, full restore, deletion-after-restore, last-admin/MFA recovery |
| Capacity | Synthetic 10 properties/1,000 residents, realistic charges/tasks/media byte projections, query/index measurements |

Release gates follow PRD M0–M5 and C01–C10. Do not describe this document's test plan as completed test evidence. The current deliverable is the reviewed specification; application validation occurs during development.
