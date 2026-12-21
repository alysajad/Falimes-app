# Falimees V1: Navigation and Workflows

**Status:** Scope approved for implementation; launch decisions remain in the client approval register.
**Version:** 1.0
**Prepared:** 11 December 2026

Requirements and permissions: [PRD](PRD.md). Technical contracts: [Architecture](architecture.md).

This document describes user journeys and state transitions for implementation. It uses the PRD's confirmed scope and labelled proposed defaults. Client policy gates C01–C10 still apply. A visible button never grants permission beyond the backend authorization rules.

## 1. Navigation and screen contracts

### Resident mobile

| Destination | Screens / routes | Primary actions |
|---|---|---|
| Entry | Website → app → search → apply → approval → password → bed request | Accept invitation, verify email, complete profile |
| Home | Animated greeting → curved white stay card with Due / Requests shortcuts → service shortcuts → open requests | Request accommodation, view room/bed, open a pending request |
| Payments | Balance → charges/deposits → payment form → submission/receipt detail | Send payment details, correct requested information, view history |
| Services | Full-screen white service gallery with object illustrations, a curved thumbnail picker and compact Open action | Swipe/scroll or select a thumbnail, then open laundry, support, leave, ratings, guests, rules, fingerprint status or transfers |
| Me | Profile, guardian/emergency contacts, ID status, fingerprint status, settings | Update allowed fields, upload documents, request deletion, sign out |

Before check-in, Home shows admission progress and booking status. Payments can show admin-created admission/deposit charges, but active-resident services remain unavailable. After check-out, the resident sees a former-resident state with own history, outstanding dues, support and deletion access.

Keep the resident bottom navigation at Home / Payments / Services / Me. Use a friendly greeting, original hostel illustrations, actionable summaries and a white curved stay card at the top of Home. Use rounded white surfaces for form fields and financial details. Preserve amounts, dates, labels and reading order when text scales.

### Staff web

| Navigation | Manager content | Administrator additions |
|---|---|---|
| Dashboard | Assigned-property queues, occupancy, operational exceptions | Organization overview, final financial approval queues |
| Properties | Inventory view and permitted maintenance blocks | Create/configure/archive properties, rooms, beds, payment destinations |
| Residents | Current operational details, admission/consent status | ID inspection, sensitive corrections, global resident view |
| Bookings | Reservation/check-in/check-out and within-hostel moves | Cross-hostel transfers |
| Finance | Rent/dues, payment review, expense submission/evidence | Payment approval, adjustments/refunds, salary records, cash reports |
| Operations | Tasks, maintenance, complaints, laundry, guests, leave, fingerprint status | Cross-property oversight and restricted escalations |
| Reports | Permitted property summaries/CSV | Comparisons, consolidated cash, salaries, identified ratings |
| Settings | Property content/schedules within permission | Roles, assignments, privacy/retention, organization policy |

Use a sidebar at 1024+ logical pixels, a drawer below. After a property switch, clear selections and refetch scoped records. A manager with no assigned property sees an access-help screen, not an empty organization dashboard. Administrator MFA enrollment/verification precedes access to privileged screens.

### Shared state presentation

| State | Required UI |
|---|---|
| Loading | Stable content skeleton or progress indicator; no fabricated counts |
| Empty | Explain the state and offer the permitted next action |
| Pending | Name the next actor, such as "Awaiting administrator verification" |
| Conflict | Explain what changed and reload current availability/balance |
| Offline | Keep only safe last-viewed content; disable write completion and show reconnect action |
| Timeout after submit | Check server result using request ID before offering a retry |
| Forbidden/revoked | Remove sensitive cached view and show access/contact guidance |
| Quota reached | Preserve entered text; explain upload pause and contact route |
| Validation failure | Mark fields with readable error text; keep other inputs |
| Success | Reflect the committed server state and provide a receipt/detail link |

## 2. Workflow index

| Flow | Journey | Requirements | Acceptance |
|---|---|---|---|
| F01 | Invitation, login, MFA, access lifecycle | REQ-01, REQ-02 | AT-01, AT-02 |
| F02 | Admission, guardians, identity | REQ-03, REQ-04, REQ-21 | AT-03, AT-06, AT-19 |
| F03 | Request, reserve, check-in | REQ-05, REQ-06 | AT-05, AT-06 |
| F04 | Recurring rent and payment verification | REQ-06, REQ-07, REQ-20 | AT-07, AT-08, AT-09 |
| F05 | Adjustments, deposits, refunds | REQ-08 | AT-09 |
| F06 | Room changes, transfer, checkout | REQ-05, REQ-06, REQ-21 | AT-10, AT-19 |
| F07 | Tasks, waste, maintenance | REQ-09 | AT-11 |
| F08 | Complaints and support | REQ-10 | AT-12 |
| F09 | Ratings and redacted feedback | REQ-11 | AT-13 |
| F10 | Laundry | REQ-12 | AT-14 |
| F11 | Guests | REQ-13 | AT-15 |
| F12 | Early exit / late return | REQ-14 | AT-15 |
| F13 | Fingerprint status and content | REQ-15, REQ-16 | AT-16 |
| F14 | Expenses and salaries | REQ-17, REQ-18 | AT-17 |
| F15 | Reports, exports, manager updates | REQ-19 | AT-04, AT-13, AT-17, AT-23 |
| F16 | Notifications and deep links | REQ-20 | AT-18 |
| F17 | Deletion, quota failure and recovery | REQ-21, REQ-22 | AT-19, AT-20, AT-22 |
| F18 | Design review, acceptance and rollout | REQ-23, REQ-24 | AT-21, AT-24 |

## 3. F01: Invitation, login and staff access

**Resident entry** — Open the app, browse published Kochi properties and apply. At zero availability, join the property queue. On receiving an offer, use **Application code** to confirm within 24 hours or decline. Confirmation retains the hold during review. A manager may submit a walk-in under Residents → Refer.

**Review** — Open Applications → Pending. Administrator approval routes the contact to that hostel and queues the password invitation. Activation creates the resident profile and one submitted booking. A held bed has a 48-hour activation window. The manager reserves it through Bookings. The existing reservation clock begins at that point.

**Staff entry** — Administrator opens Settings → Invite a staff member.

1. Staff enter the email and property; only admins choose a staff role and assignments.
2. Server validates authority, checks duplicate/pending accounts and mail quota, creates an invitation and sends its link. Show queued/sent status, not "delivered" without provider evidence.
3. Invitee opens the link, verifies ownership, sets a password, and accepts the current privacy notice.
4. Server activates the app membership after required email verification; resident enters admission, manager enters assigned-property dashboard.
5. Admin enrolls/verifies an authenticator before entering the admin dashboard. An admin session without MFA sees only enrollment/recovery screens.

| From | Action / actor | To | Failure handling |
|---|---|---|---|
| Invitation queued | Mail worker sends | Sent | Rate limit → retain queue and explain delay |
| Sent | Invitee accepts valid invitation | Accepted | Expired/revoked → request new invitation |
| Sent | Authorized staff revoke or expiry passes | Revoked / expired | Existing link cannot grant app membership |
| Active account | Admin suspends | Suspended | Protected API denied; revoke refresh sessions |
| Suspended | Admin reactivates | Active | Require new login and existing MFA where applicable |
| Active staff | Admin changes assignment | Active with new scope | Recheck scope on next protected operation |

Reset-password links do not change role/property or bypass MFA. Last-admin removal fails. MFA recovery uses another verified admin or a documented infrastructure-owner procedure with audit. No support agent may reveal invitation/reset secrets through a report or list screen.

## 4. F02: Admission, guardian information and ID review

**Resident sequence:** Me → Profile → Guardian/emergency details → Private ID upload → Admission progress.

1. Resident enters required details and date of birth. For a minor, require guardian relationship/contact; show how staff will confirm consent. Admin verification establishes the birth date used for age checks; subsequent resident corrections require admin review.
2. Manager verifies the guardian contact through the client's approved procedure and records admission consent with actor, time and method.
3. Resident selects/captures ID images. Explain "You and Falimees administrators can view these documents. Your property manager sees verification status."
4. Uploader reserves quota, compresses with readable preview, uploads privately and requests server validation.
5. Admin opens pending ID review, inspects the current submission and verifies or rejects with reason.
6. Resident sees the result; manager sees only status. An approved booking can proceed to check-in once all admission gates pass.

| State | Allowed transition | Actor / guard |
|---|---|---|
| Profile incomplete | Complete profile | Resident; required fields valid |
| Guardian confirmation missing | Confirm admission consent | Manager/admin; verified guardian required for minor |
| ID not submitted | Upload → pending review | Resident; valid private files and quota |
| ID pending review | Verified / rejected | Admin with MFA; audit exact submission version |
| ID rejected | Resubmit → pending review | Resident; display reason and retain history |
| ID verified | Replacement → pending review | Resident; check-in requiring current verification waits for new review |

Managers cannot retrieve files by guessing an attachment ID. Expired upload URLs show retry guidance. If storage is full, preserve profile progress and block check-in requiring a missing ID. If a resident never checks in, apply the client-approved applicant retention policy; do not invent a residency-end date.

## 5. F03: Booking request, reservation and check-in

**Path:** Home → My stay → Request accommodation → Request detail.

1. New applicants receive a bed request on activation. Eligible existing residents can request a bed at their hostel with a preferred move-in date and optional note. Requests do not guarantee availability.
2. Manager reviews admission status and inventory, selects an available bed, and sees the proposed reservation expiry before confirming.
3. Server reserves bed and resident allocation atomically; resident receives the approved bed and expiry.
4. Staff verify actual arrival and admission requirements, then confirm check-in.
5. Server converts reservation to occupancy, records stay start, and creates the first rent charge using the admin's rent/deposit configuration.

| Booking state | Next state | Actor / condition |
|---|---|---|
| Submitted | Reserved | Manager/admin; available bed locked; one live allocation/resident |
| Submitted | Rejected | Manager/admin with reason |
| Submitted / reserved | Cancelled | Resident before check-in, or staff with reason |
| Reserved | Checked in | Manager/admin; identity/guardian requirements pass; unpaid dues allowed |
| Reserved | Expired | Scheduled job after expiry; release only if still reserved |
| Reserved | Reserved with new expiry | Manager/admin explicit extension; retain previous expiry event |

Proposed expiry: 48 hours after approval. If another approval wins the bed first, reload availability and leave the request unapproved. Do not show another resident's identity in the conflict. To reapply after rejection/expiry/cancellation, create a new request referencing the previous one; do not erase history.

## 6. F04: Monthly rent and payment verification

**Charge creation:** Daily job selects missing anniversary periods, snapshots rent/property, creates each charge once, and queues a due notification. Example: 31 January → 28/29 February → 31 March. Checkout suppresses later periods; it does not erase already posted dues.

**Resident path:** Payments → Charge/balance → Pay via UPI → Send payment details → Submission timeline.

1. Resident views charge/deposit breakdown and the configured recipient identity.
2. Resident or parent pays outside Falimees. A UPI return/cancel screen is not a bank verification result.
3. Resident enters amount, reference, date, payer information, intended charge allocation and optional proof; reviews before sending.
4. Manager reviews evidence and either requests correction or forwards a recommendation to the administrator.
5. Administrator verifies the transaction against bank records and chooses explicit final allocations before approving, or rejects with reason.
6. Only approval updates outstanding balances and creates a numbered acknowledgement. Pending/rejected records remain visible in history.

| Submission state | Action / actor | Result |
|---|---|---|
| Draft (local form) | Resident sends valid details | Submitted |
| Submitted | Resident withdraws before staff review | Withdrawn; no balance change |
| Submitted | Manager starts review | Under review |
| Submitted / under review | Staff request correction | Needs correction; resident notified |
| Needs correction | Resident submits corrected version | Submitted; earlier version retained |
| Under review | Manager recommends approval/rejection | Awaiting admin; recommendation visible |
| Submitted / under review / awaiting admin | Admin approves | Verified; audited direct-review reason if bypassing manager |
| Submitted / under review / awaiting admin | Admin rejects | Rejected with reason |
| Rejected | Resident corrects original submission | Submitted as new version, preserving transaction identity |
| Verified | Admin reverses | Linked reversal; never back to an editable draft |

The resident sees "Awaiting administrator verification", not "Paid", after manager recommendation. Manager recommendation to reject is not final rejection. On a stale balance or allocation conflict, the admin refreshes and allocates against current dues. Duplicate recipient/reference fails without revealing another resident's data. Excess or multi-resident payments go to administrator reconciliation outside the V1 allocation flow.

**Notifications:** resident after correction request/final decision; manager/admin dashboard queues after submission/recommendation. Push contains no amount or payer identity. Repeated taps or timeout retries return the original command result.

## 7. F05: Adjustments, deposits and refunds

**Entry:** Manager requests a correction through the resident finance record; administrator opens Finance → Adjustments/refunds.

1. Admin selects the original charge, verified payment or deposit event and views remaining eligible amounts.
2. Admin chooses adjustment/reversal/deduction/refund, enters amount, effective date and reason, and previews resulting balances.
3. For an actual refund, staff first pay externally; admin records reference/date and confirms bank evidence.
4. Server validates available balance and writes linked events atomically. Resident sees original and correcting entries.

| Action | Balance effect | Required distinction |
|---|---|---|
| Rent waiver/credit | Reduces charge | Does not create cash received |
| Payment reversal | Removes original allocation via linked event | Does not claim money was refunded |
| Deposit deduction | Reduces refundable deposit and records approved use | Not new cash received |
| Refund recorded | Reduces eligible held/refundable amount | Requires externally paid amount/reference |
| Opening balance correction | Corrects approved starting position | Does not create current-period bank collection |

Reject over-refunds and duplicated external references. A refund recorded against one property must not silently reduce another property's deposit ledger. Failed operations leave the original state unchanged. Resident checkout can complete before financial settlement.

## 8. F06: Within-hostel move, cross-hostel transfer and checkout

### Within-hostel move

Manager opens resident → Accommodation → Change bed → selects free bed in the same property → confirms reason/effective time. Server closes the old stay segment and opens the new segment atomically. Billing anniversary remains unchanged. If the destination becomes unavailable, retain the old bed/stay.

### Cross-hostel transfer

Manager submits destination/preferred date → administrator reviews destination availability, proposed next-cycle rent and existing balances → administrator confirms → server changes both allocations/stay segments in one transaction.

Preserve old-property charges and payment history. New cycles use the new property. Deposits stay attributed to their original recipient until an explicit admin transfer/settlement entry. Cancel incompatible future laundry/leave requests at the old property and notify the resident. The old manager can see old property transactions but cannot open the new property's profile/documents/services.

### Permanent move-out

Manager confirms actual departure date and reason → server closes stay, releases bed, stops future billing and cancels future services → admin handles outstanding dues/deposit/refund → resident retains own history/support until account deletion.

Open guest visits require staff review, not fabricated exit times. Flag unresolved complaints for routing; checkout does not silently resolve them. Start the 90-day ID-retention clock at final move-out, not an intra-organization transfer.

## 9. F07: Cleaning, waste and maintenance

**Staff path:** Operations → Tasks/maintenance → property/area/date.

1. Manager creates a checklist template with recurrence, due time, category and location.
2. Job creates dated task instances; dashboard separates upcoming, due and missed work.
3. Manager records the performed work, actual completion time, staff reference, notes and optional evidence.
4. Failure or maintenance need creates/links an issue with priority/category.
5. Manager resolves the issue or schedules follow-up. Admin sees history and metrics.

| Record | State progression | Notes |
|---|---|---|
| Task instance | Scheduled → completed | Completion can be late; preserve original deadline |
| Missed task | Scheduled with overdue flag → completed late | Do not erase missed/on-time metric history |
| Cancelled task | Scheduled → cancelled with reason | Keep cancellation counts separate from completed tasks |
| Maintenance issue | Open → in progress → resolved → reopened | Retain resolution/reopening events |
| Correction | Existing log → correction event | Preserve actual time, recorded time, author and reason |

Residents see approved operational summaries and can raise complaints or ratings. Internal staff notes and expense details do not appear in those summaries. Missing waste quantity remains blank rather than zero; display units when recorded.

## 10. F08: Complaints and support

**Resident path:** Services → Complaints & support → New request → Ticket detail.

1. Resident selects category, describes the issue, attaches optional images, and chooses normal property handling or escalation about management.
2. Server routes a normal ticket to assigned managers; an explicit management complaint routes to admins only from creation.
3. Staff acknowledge and reply; work status and user-facing notes appear on the resident timeline.
4. Staff mark resolved with a resolution note. Resident confirms closure or reopens with reason.

| From | To | Actor |
|---|---|---|
| Submitted | Acknowledged | Assigned manager/admin |
| Acknowledged | In progress | Assigned manager/admin |
| In progress / acknowledged | Resolved | Assigned manager/admin; resolution note |
| Resolved | Closed | Resident confirmation |
| Resolved / closed | Reopened | Resident with reason; route back to permitted staff |
| Any active normal ticket | Admin-restricted escalation | Resident/admin; future access removes manager visibility |

Admin restriction cannot erase information already seen by a manager; the UI must not promise retroactive confidentiality. New management complaints start restricted. Flag no acknowledgement after the proposed 24 hours; do not imply an emergency or contractual response guarantee. No automatic closure. Failure to upload a photo does not prevent submitting a text complaint.

## 11. F09: Cleanliness ratings and feedback

Resident opens Services → Cleanliness → rates current week 1–5 and optionally comments → server stores one rating/resident/week → resident can edit that week's own response.

Administrators see identified feedback and can write a redacted publication. Managers see only approved comments without author IDs or precise source timestamps, plus fixed-period aggregates meeting the five-respondent threshold. "Insufficient responses" replaces a suppressed aggregate. Do not expose raw counts by room, bed, age, or custom date subsets that reveal authors.

Empty ratings produce no score, not a zero-star result. Plain operational complaints still identify the resident for follow-up. Explain the different visibility before feedback submission.

## 12. F10: Laundry booking

**Resident path:** Services → Laundry → Today/Tomorrow → washer → AM/PM clock hour → Book this hour → Confirm booking.

1. Load the active property's schedule for today and tomorrow. Show one washer at a time, with available, booked and own hours on the clock. Other residents' names are hidden.
2. Resident chooses an available clock hour. Past and maintenance hours cannot be booked; an occupied hour explains its status.
3. Server validates active stay, day limit, machine availability and conflict in one transaction.
4. Show confirmed machine/date/time; resident can cancel before the cutoff.
5. After slot end, label it elapsed. Do not claim actual machine use or completed washing without evidence.

| State | Transition | Guard |
|---|---|---|
| Available | Reserved | One successful concurrent reservation; own hostel |
| Reserved | Cancelled by resident | Before cutoff; frees slot |
| Reserved | Cancelled by staff | Reason required; notify resident |
| Reserved | Elapsed | Past slot end |
| Available future slot | Maintenance blocked | Manager/admin configuration |
| Reserved slot during new maintenance | Cancelled by staff, then blocked | Staff confirms affected reservations before applying |

Defaults: 60 minutes, today and tomorrow only (Asia/Kolkata), one active booking per resident/day, one-hour cancellation cutoff. Timeouts query the same request ID before retry. A newly unavailable slot shows alternatives without revealing the booking resident. No payment step or waitlist.

## 13. F11: Guest entry and exit

Manager opens Operations → Guests → selects active host resident → enters visitor name/contact if needed, purpose and expected departure → records arrival → later records departure.

`Checked in → checked out`; overdue is a flag on an open visit past expected departure. Correct wrong details with an audit event. Reject departure earlier than arrival and visits linked to a nonactive host at entry. A resident views own associated visits but cannot authorize entry or edit gate timestamps.

No visitor ID scans, guest accounts, GPS, or gate hardware. If internet is unavailable, staff follow the client's manual fallback and later enter actual versus recorded times separately.

## 14. F12: Temporary leave and late return

**Resident path:** Services → Leave → Request early exit/late return → expected times and reason → Submit.

| From | To | Actor / requirement |
|---|---|---|
| Submitted | Awaiting guardian | Staff; resident is a minor |
| Awaiting guardian | Ready for decision | Staff records verified guardian confirmation for this request version |
| Submitted (adult) / ready for decision | Approved / rejected | Manager/admin, with decision note |
| Submitted / awaiting guardian / approved before departure | Cancelled | Resident or staff; preserve history |
| Approved | Departed | Manager records actual departure |
| Departed | Returned | Manager records actual return |
| Approved / departed past expected return | Same state with overdue flag | Job; staff follow-up required |

Amending approved times invalidates prior approval and returns to review; a minor requires fresh confirmation. Use verified birth date at the requested departure date, not a resident-editable age field. A changed guardian contact needs re-verification and new confirmation for the changed request. Admin overrides preserve the guardian requirement. Record missed/no-longer-needed requests with a reason instead of fake departure/return events. This flow does not perform permanent checkout or detect physical location.

## 15. F13: Fingerprint status, rules and announcements

Manager opens resident → Fingerprint registration → records pending/registered/failed, date and note → resident sees own status. Correction appends history. No enrollment capture or device permission appears in the app.

Manager drafts property rules/FAQ/announcement → previews → publishes → residents in that property see version/date. Admin can publish organization-wide or property content. Archive replaces deletion for published rules/history. Drafts stay hidden from residents. Announcements may create in-app/push notices without including sensitive resident details.

FAQs link to support-ticket creation or the property contact. No chatbot placeholder should suggest an operational AI service in V1.

## 16. F14: Expenses and salary records

### Expenses

Manager enters draft → submits → admin approves/rejects → staff pays outside the app → manager/admin submits payment evidence → admin verifies → paid amount appears in cash reports.

| State | Next state | Authority |
|---|---|---|
| Draft | Submitted | Manager/admin; editable before submission |
| Submitted | Approved / rejected / needs correction | Admin |
| Needs correction / rejected | Submitted as revised version | Original permitted staff |
| Approved | Payment pending review | Staff submits external payment evidence |
| Payment pending review | Partially paid / paid / evidence rejected | Admin confirms against authorized remaining amount |
| Paid event | Linked reversal/correction | Admin; history preserved |

Approval alone does not mean payment. Reject salary categories in the manager expense form and backend. A duplicate submission/review cannot double-count cash. Approved-unpaid and submitted totals appear separately from verified disbursement totals.

### Salaries

Administrator selects employee record and month/property → records authorized salary amount and adjustments → records an external payment/reference → sees unpaid/partially paid/paid state. Corrections use linked events. Employee records do not create login accounts, and managers cannot see even their own salary through the manager role in V1.

## 17. F15: Reports, exports and manager updates

Staff choose allowed property/period → server returns scoped aggregates using PRD definitions → UI shows filters, sample sizes and generated time → authorized user exports the same permitted data to CSV.

Manager dashboard activity includes tasks, complaints, bookings and payment-review actions by actor. Admin dashboards add final payment approvals, financial exceptions, salaries, identified feedback and property comparisons. Do not expose salary-derived totals through manager report variants.

For occupancy, distinguish available, reserved, occupied and maintenance-blocked beds. For money, distinguish rent billed, verified collections, deposits held, approved-unpaid expenses and recorded disbursements. Pending proofs do not reduce dues. Empty denominators show N/A; suppressed feedback shows insufficient responses.

Exports apply permissions server-side, omit ID originals/raw feedback from routine CSV, escape spreadsheet formulas, and record actor/filter/time. Recheck role at export generation/download. A property reassignment between page load and export must prevent an unauthorized export.

## 18. F16: Notifications and deep links

Business transaction commits → in-app notification/outbox exists → worker sends optional FCM message → resident opens message → app verifies session/current permission → fetches current record.

Push denied or delivery failed: the record and in-app notification remain available. Retry transport separately; never repeat the business action. Staff queues remain usable without web push. If the linked record is no longer permitted, show access guidance rather than cached sensitive content. On logout, unregister the user's device-token binding and clear private app caches.

Authentication emails use the SMTP allowance. Queued invitations show status; staff do not repeatedly press resend to bypass limits. Reserve mail capacity for verification and password reset.

## 19. F17: Account deletion, quotas and restoration

### Deletion and retention

Resident selects Me → Account → Request deletion, or submits through the public request page → staff verify identity → admin explains retained business records and applies the approved policy → revoke account access → delete/anonymize eligible personal data and private files → record completion and deletion manifest.

Do not require paying outstanding rent before accepting a deletion request. Keep collection/retention decisions separate from access deletion. The request has `submitted → identity verification → processing → completed` states; use `needs information` when verification is incomplete. Each documented retention hold has an owner/reason/review date. Pending client retention decisions block production collection, not completion of this specification.

For normal expiry, the cleanup job checks final move-out + 90 days and any approved hold → purges ID files → preserves the permitted verification metadata → records purge in the manifest and backup cleanup schedule. Transfers and active re-admission require the current policy check before deleting files.

### Quota exhaustion

Usage reaches warning threshold → admin sees an alert → new upload at 90% storage threshold is rejected before bytes are accepted → preserve resident form text and show contact guidance. Continue text-only workflows only if their service quotas permit. Do not skip mandatory identity checks or silently delete older evidence. Client chooses approved archival/policy change or a separately approved paid upgrade.

### Restore

Operator detects incident → restrict production writes as appropriate → restore database plus permitted media into isolated target → apply latest deletion manifest → verify Auth mappings/secrets/RLS → reconcile financial and occupancy totals → client authorizes reopening.

In-app results after restoration must not invent lost payment confirmations. Staff reconcile post-backup bank transactions against the restored dataset using the audited manual process. Record actual data-loss interval and restore duration. A successful database restore alone is insufficient if media or authorization is missing.

## 20. F18: Design review, acceptance and rollout

### Design gate

Review six representative screens with synthetic hostel data:

1. Resident Home with actionable summaries, stay card, shortcuts and open requests.
2. Payments with partial dues and awaiting-admin status.
3. Laundry with available/reserved/maintenance slots.
4. Complaint detail with replies and reopening.
5. Manager dashboard on desktop and phone browser.
6. Administrator payment approval with evidence, allocation and rejection states.

Check the original style adaptation, not a copied coffee interface. Review readable amounts, 200% text, long names, error messages, semantic navigation, contrast and reduced motion. Use original illustrations and bundled fonts.

### Release gate

Client approves C01–C09 → implementation completes M1–M4 → execute AT-01 through AT-24 → reconcile one hostel's inventory/opening balances → train staff → run pilot → resolve critical permission/financial/occupancy defects → client approves C10 → invite other hostels in quota-safe batches.

Record test date, platform/build, actor, expected result, actual result, evidence and reviewer. A table of planned tests is not a passed acceptance report. Store preparation includes privacy/support/deletion pages and checks against the publishing requirements in force at submission.
