# Operations and recovery

## Daily ownership

The client names a hostel-operations owner, an administrator who verifies bank entries, and a backup operator. In-app submissions are not bank settlement. Managers review evidence; administrators verify against the recipient bank account before approving collections, refunds or disbursements.

Check pending invitations/admissions, payment review queues, missed cleaning tasks, maintenance, departures/late returns, unresolved complaints, storage usage, worker failures and backup age. Staff can rerun daily reconciliation in Settings; already-created anniversary charges are not duplicated.

## Privacy and retention

Before real uploads, record client approval C04 and configure retention in administrator Settings. No arbitrary business-record durations are activated by default. The ID policy is stay plus 90 days after final checkout; transfers preserve the stay timeline. Applicants who never checked in use the separately approved applicant period.

The implemented policy automatically expires eligible media and redacts operational personal detail, financial free text and old audit detail. It preserves pseudonymous numeric ledger and audit references for reconciliation. If the client's policy requires destruction of entire accounting records, approve and implement that accounting/archive procedure before adopting such a policy; the application does not silently destroy the ledger. Backup-set retention is an operator responsibility, not an Edge Function capability.

A hold records the client-authorized reason and expiry. It prevents eligible resident/object erasure while active. Inspect holds regularly. Actual Storage erasure is confirmed in `deletion_manifest.purged_at`; failed removals are retried. Do not manually set this timestamp to hide errors.

For account deletion, verify the resident's identity, record checkout/cancel outstanding reservations, and explain retained records. Unpaid dues are not a blocker. The administrator action immediately marks the profile deleted and anonymizes it, removes device registration and schedules Auth removal. A failed external Auth deletion remains pending and is retried by the worker. Financial references and in-policy evidence remain; IDs are removed when their approved deadline arrives. The public deletion page directs unauthenticated users to the support email/hostel office. Staff must verify the request; it is not a public unauthenticated erasure endpoint.

## Worker and capacity

Database Cron runs every 15 minutes; the separately configured HTTP worker runs every five. Review `cron.job_run_details`, function logs, pending `deletion_jobs`, unpurged deletion manifests and `delivery_outbox`. Five failed push attempts stop automatic retries; an operator should investigate and requeue the specific job after fixing the provider configuration. The in-app notification remains available even when push fails. No financial/identity detail is sent in push bodies.

Uploads stop below the configured 900 MB application ceiling. This guard is not a provider quota monitor: monitor database size, object storage and egress in the Supabase dashboard. Pause new onboarding if the approved capacity budget is exhausted. Do not delete required evidence to make space. Service limits, pause behavior and free allowances must be rechecked with the providers at deployment.

## Encrypted backups

The client owns the backup destination, encryption key and schedule. A backup must include database records **and** private-media objects; a database-only dump cannot restore uploads. No production backup has been taken or restored during local development.

Use `scripts/backup.mjs` with Node 22, PostgreSQL `pg_dump`, `tar` and `age` installed. Supply `DATABASE_URL`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `BACKUP_AGE_RECIPIENT` and an absolute `BACKUP_DESTINATION` through the operator's secret manager/environment, never committed files. The script writes one encrypted archive, verifies downloaded-object hashes, and removes its restricted temporary plaintext directory on normal completion/failure. The operator must use an encrypted temporary volume to cover machine crashes and must test key recovery.

Run during a controlled quiet window. The Postgres dump is transactionally consistent; object downloads happen afterward. In-flight uploads/deletions require reconciliation, and a failed object download makes the backup fail. Retain the latest deletion manifest separately as an encrypted recovery ledger so an older backup cannot undo later erasures. Delete old encrypted backup sets under the approved schedule, including copies in the destination's trash/version history.

## Restore gate

1. Restore into an isolated, access-restricted recovery project. Keep emails, push and user access disabled. Never test restoration by overwriting production.
2. Decrypt with `age` on the encrypted recovery volume, inspect `backup.json`, validate database/object SHA-256 hashes, and confirm the manifest is newer than the selected backup. Use PostgreSQL tooling compatible with the source server. Managed Supabase schemas require a reviewed restore procedure; do not blindly overwrite hosted Auth/Storage internals.
3. Restore the database and private bucket objects. Apply migrations newer than the backup. Reconcile object references against the archive manifest.
4. Merge the **latest** deletion manifest and hold/policy decisions from the live recovery ledger. Apply `supabase/admin/restore_suppression.sql` while still isolated, remove every manifested object from Storage, rerun retention and pending Auth deletion. Confirm deleted accounts cannot authenticate and expired objects cannot be downloaded.
5. Reconcile sample rent/deposit balances, expense payments, assignments, MFA and file access. Test resident/manager/admin accounts and a second property. Compare counts and checksums with the backup record.
6. Obtain the client's restore sign-off, record operator/time/backup identifiers, and only then enable invitations, the worker and user access. A restore is not proven until this isolated rehearsal succeeds.

## Release and support

Record migration versions and app build number with each release. Back up before schema changes and review forward-fix/rollback SQL; the initial migrations are not reversible migration scripts. Keep debug APKs out of stores. Test iOS on macOS and physical devices before release. Never include IDs, guardian details, tokens or payment screenshots in issue trackers or ordinary CSV exports.
