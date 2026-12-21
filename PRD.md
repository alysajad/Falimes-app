# Falimees V1: Product Requirements Document

**Status:** Scope approved for implementation; launch decisions remain in the client approval register.
**Version:** 1.0
**Prepared:** 11 December 2026
**Product:** Falimees resident apps and staff dashboard

Companion documents: [Architecture](architecture.md) · [Flows](flow.md)

## 1. Purpose and approval basis

Falimees will give residents one place to manage their hostel stay, dues, requests, and shared services. Property managers will record daily operations for assigned hostels. Falimees administrators will control financial approvals, staff access, and organization-wide reporting.

This document records the project owner's choices from requirements discovery. The client must approve this draft before development commitments. Items marked **proposed default** are implementation recommendations, not statements about current hostel policy.

### Sources and precedence

1. Project-owner decisions recorded in this document take precedence over conflicting source material.
2. The [original requirements image](<WhatsApp Image 2026-11-24 at 9.01.12 PM.jpeg>) describes the broader product.
3. `Falimees_App_Cost_Estimate.pdf` (client-supplied source, kept outside Git) describes a narrower original release and its commercial assumptions.
4. The visual reference supplied by the client (kept outside Git) defines the requested design direction. The revised green reference supersedes the original coffee-journal styling; it does not add language-learning or reward functionality.

The travel quotation in this folder is unrelated and is not a requirements source.

**Commercial boundary:** The original ₹8,000 development fee and 8–12 development-week estimate do not cover this expanded V1 by default. Scope, revised price, milestones, support allowance, and delivery dates need a new written agreement. Do not infer unlimited maintenance or guaranteed free hosting from this PRD.

## 2. Product baseline and success

| Item | V1 decision |
|---|---|
| Organization | One Falimees organization; multiple hostels, not a public multi-tenant SaaS |
| Capacity target | Up to 10 hostels and approximately 1,000 resident accounts; validate against actual usage |
| Resident delivery | Flutter Android and iOS apps |
| Staff delivery | Responsive Flutter web dashboard, usable in desktop and phone browsers |
| Language and time | English, INR, DD/MM/YYYY and IST (Asia/Kolkata) |
| Connectivity | Online-first; server confirmation required for mutations |
| Access | Invitations; email/password; email verification/reset; administrator authenticator MFA |
| Roles | Resident, property manager, Falimees administrator |
| Residents | Adults and minors; no guardian or parent account |
| Backend | Supabase Free; Firebase Cloud Messaging for push only |
| Hosting | Free cloud plans; explicit client approval before any paid upgrade |
| Initial data | Staff enter current properties, beds, residents, and admin-approved opening dues/deposits manually |
| Launch | Proposed default: one-hostel pilot before wider rollout |

Success means staff and residents can complete the acceptance scenarios in section 12; authorized financial records reconcile with the client's manual bank verification; occupancy has no conflicting allocations; and each role sees only permitted data. The pilot must prove these outcomes before rollout.

## 3. Source requirement coverage

| Original requirement | V1 interpretation | Requirement IDs |
|---|---|---|
| Resident / manager / administration interfaces | Three roles with property and record scope | REQ-01, REQ-02, REQ-23 |
| Hostel bed booking / occupancy | Requests, manager allocation, check-in, transfer, check-out | REQ-05 |
| Fees / parents sometimes pay rent | Direct UPI, partial payments, staff review, admin verification; no parent login | REQ-06, REQ-07, REQ-08 |
| Waste removal / cleaning rating / rounds | Schedules, completion logs, missed work, optional evidence, ratings | REQ-09, REQ-11 |
| Laundry machine time booking | Free, conflict-free machine slots | REQ-12 |
| Complaint section / customer care | Identified tickets, replies, escalation, contact information | REQ-10, REQ-16 |
| Hostel rules | Property rules and announcements | REQ-16 |
| Chatbot | Deferred; FAQs and support tickets included | REQ-16 |
| Fingerprint registration status | Manual enrollment status; no templates or hardware connection | REQ-15 |
| Early exit / late coming | Temporary leave, guardian confirmation for minors, manual departure/return | REQ-14 |
| Visit marking | Guest entry/exit; manager property-visit tracking excluded | REQ-13 |
| Manager updates | Operational activity and exception feed | REQ-09, REQ-19 |
| Salary updates | Admin-only amounts and payment status; no statutory payroll engine | REQ-18 |
| Property/consolidated financial statements | Operational cash, dues, deposits, expense and salary summaries | REQ-19 |
| Revenue, outstanding payments | Separate billed rent, verified rent collections, arrears | REQ-19 |
| Occupancy / expense comparisons | Defined property and period comparisons | REQ-19 |
| Manager performance / resident satisfaction | Observable operations measures and rating summaries | REQ-11, REQ-19 |
| Maintenance trends / collect cleaning and waste data | Structured issue categories, checklist history, monthly trends | REQ-09, REQ-19 |

Historical-data import, formal accounting statements, statutory payroll, biometric hardware, AI chatbot, live chat, payment gateways, additional staff roles, and parent accounts remain outside V1.

## 4. Roles and permissions

### Scope rules

- **Resident:** own identity, stay history, money, requests, and documents; published content for the current or invited hostel. A resident cannot browse other residents or their bookings.
- **Manager:** assigned properties only. Current residents' operational profiles and property-associated historical transactions are scoped separately, so transfers do not expose another hostel's records.
- **Administrator:** all properties. All administrators have equal app authority, including staff access management. Backend project credentials are separate from app roles.
- **Parent/guardian/payer:** no login. Parents can pay the hostel; staff record guardian contact and confirmations.
- **Former resident:** own receipts, dues, support and deletion request until account deletion; no new laundry, guest, rating, or leave activity.

An invitation alone does not grant active-resident privileges. The first administrator is provisioned during deployment. At least one active administrator must remain. Staff cannot alter role, property scope, verification, or MFA requirements through profile editing.

### Action matrix

`Own` means the actor's records; `property` means assigned-property records. Administrator approvals require MFA. Financial finalization means administrator approval after external verification, not an online money transfer.

| Resource / action | Resident | Property manager | Administrator |
|---|---|---|---|
| Resident access | Apply to one hostel | Refer for assigned property | Approve, reject or resend after review |
| Invite or suspend staff; assign role/property | — | — | Manage; protect last active admin |
| Profile and emergency contacts | Read/update own allowed fields | Read property; propose corrections | Read/correct with audit |
| Guardian consent | View own; submit details | Record verified contact/consent for property | Read/correct with audit |
| ID files | Upload/view own | Read status; request resubmission | View, verify, reject |
| Properties, rooms, beds | View own assignment/published details | Read; block/unblock unallocated beds for maintenance | Create/edit/archive inventory |
| Booking | Create/read/cancel own eligible request | Approve/reject/cancel property request | Same across properties |
| Check-in/out; within-hostel move | View/request through staff | Confirm for property | Confirm for any property |
| Cross-hostel transfer | View/request through staff | Submit transfer request | Approve/execute atomically |
| Rent/deposit configuration and charges | Read own | Read property | Create/change/adjust |
| Payment submission and evidence | Create/read own; withdraw before review | Read, request correction, recommend approval/rejection | Read/finalize/reject |
| Verified payment, refund, waiver | Read own outcome | Request correction/refund | Reverse/adjust/record refund; no silent edit |
| Complaints/support | Create/read/reply/reopen own | Handle property operational tickets | Handle all, including restricted escalation |
| Cleaning/waste/maintenance | Read published summaries | Schedule/log/correct with reason | Configure/oversee all |
| Cleanliness ratings | Submit/read own | Aggregate scores and admin-redacted comments | Read identified responses; redact/publish |
| Laundry | Reserve/view/cancel own eligible slot | Configure machines/schedules; cancel with reason | Same across properties |
| Guests | Read own associated visit record | Record entry/exit/correction | All properties |
| Leave | Submit/read/cancel own eligible request | Record confirmation; approve/reject; log departure/return | Override with reason; guardian requirement still applies |
| Fingerprint status | Read own | Maintain property status | Maintain all |
| Rules/announcements/FAQs | Read applicable published content | Draft/publish property content | Property and organization content |
| Expenses | — | Create/view property drafts/submissions; submit disbursement evidence | Approve/reject; verify disbursement; correct/reverse; report |
| Salaries and salary evidence | — | — | Maintain amounts and external payment records |
| Reports/CSV | Own payment history | Permitted property reports without salaries, ID files, rating identities | Organization reports and permitted exports |
| Audit history | Own user-facing timelines | Property operational history, excluding restricted events | Full application audit history |

ID files and raw feedback are excluded from routine exports. Salary-inclusive totals and organization net cash position remain admin-only. Manager comparisons never reveal other properties' detailed data.

## 5. Functional requirements

### REQ-01: Authentication and access lifecycle

The download website directs visitors to the resident app. The app opens a published Kochi catalogue with search, filters, room details, photos, prices and current availability. Apply without signing up. Managers may refer walk-ins for their assigned hostel. Only an MFA-verified administrator, acting as super admin, may approve an application. Approval immediately shares contact details with assigned managers and queues an invitation to a unique resident-controlled email. Residents accept the invitation, set a password, and verify email ownership. Managers and administrators receive administrator-issued invitations. There is no public registration or self-selected role. Support invitation expiry, resend, reset, logout, and suspended-access screens. Do not share guardian credentials with residents.

Require authenticator MFA before administrators access privileged data/actions. Document recovery through another verified administrator or the client-owned infrastructure account; do not offer an unauthenticated bypass. A rejected or expired invitation must not expose hostel data.

### REQ-02: Property and inventory setup

Administrators create properties, rooms, and uniquely labelled beds; assign managers; configure payment destinations and property settings. Managers may block empty beds for maintenance. Archive inventory instead of deleting referenced records. Residents see their room/bed label, hostel contact, rules, and approved move-in details, not a resident directory.

### REQ-03: Admission and guardians

Collect name, date of birth, email, phone, address, emergency contact, guardian contact/relationship where applicable, and admission consent. Treat residents under 18 as minors for the product workflow. Staff verify guardian contact and record who confirmed consent, when, by which method, and any reference. Use the administrator-verified date of birth for eligibility and leave checks. After verification, residents request a birth-date correction rather than changing it directly. A changed guardian contact is a pending revision until staff reverify it; it cannot inherit confirmation from the previous contact.

The client must approve its consent procedure and privacy wording. Staff-recorded confirmation is not a digital signature from a guardian. Store no call recordings. Collect necessary details only. See approval C03.

### REQ-04: Identity verification

Residents upload legible ID images through a private uploader. Administrators mark submissions pending, verified, or rejected with a reason. Managers see verification state and can request a replacement, but cannot open original or thumbnail files. A replacement returns the verification to pending.

Proposed default: completed admission, required guardian consent, and admin ID verification are prerequisites for check-in. Keep documents during residency plus 90 days after final move-out. Cross-hostel transfer does not start the deletion clock. Retention for applicants who never check in is a client approval item, C04.

### REQ-05: Booking and occupancy

A full hostel offers a first-come waiting list. One vacancy holds one bed for the next applicant for 24 hours. Confirmation enters administrator review. Approval grants 48 hours for account activation on that hold. Decline, withdrawal, rejection or expiry releases it to the next applicant. See [admissions](docs/ADMISSIONS.md).

Setting the first password creates one accommodation request at the approved hostel using the preferred move-in date or tomorrow if that date is no longer in the future. Keep the original date on the application and notify the resident of changes. Existing residents without an open booking or live allocation may request accommodation manually. New requests start tomorrow or later in IST. Managers approve or reject, choose an available bed and confirm an arrival date within the reservation period. Approval reserves the bed; check-in starts occupancy. These are distinct events. Future requests do not promise availability or automatically reserve future occupancy.

Proposed default: a reservation expires 48 hours after approval unless staff explicitly extend it. Show expiry before approval. Allow at most one open accommodation request and one live bed allocation (reserved or occupied) per resident; active residents use the transfer workflow rather than a new booking. Block overlapping allocations. Residents cancel pending/reserved requests before check-in. Staff record physical check-in/check-out and move-out reasons.

Managers may check in a resident with outstanding rent/deposit. Managers move residents within their assigned hostel; administrators approve cross-hostel transfers. Transfers preserve history and the rent anniversary. Checkout releases the bed and stops future charge generation; outstanding balances remain collectible. No automatic refund or deposit deduction occurs.

### REQ-06: Rent, deposits, and opening balances

Administrators set the monthly rent and refundable-deposit requirement per resident. Generate the first rent charge on check-in and subsequent charges on the original joining-date anniversary. For day 29–31, use the month's last valid date without changing the original anchor. Store an independent billing account so a room/hostel transfer cannot restart billing.

Proposed default: each charge is due on its period start; no automatic grace-period penalty. Administrators add reasoned prorating, late fees, waivers, and deductions. Future rent changes begin on the next cycle; adjustments correct an already issued charge. Check-out ends future cycles; partial final months require an explicit adjustment.

Manually entered opening dues/deposits require an effective date and administrator approval. Keep them distinct from new bank collections. Do not count imported/entered opening deposits as current-period cash received.

### REQ-07: Direct UPI payments and approval

Show the property's admin-configured payee name, UPI ID, and QR. The resident pays externally and submits amount, reference, payment date, payer name/relationship, and optional image proof. Parent payments use the same flow without a parent login. Returning from a UPI app is not evidence of settlement.

Support partial payment. Managers review and recommend approval/rejection or request correction. Administrators compare against bank records and approve/reject. An admin can finalize directly when manager review is unavailable; record the bypass reason. Only approval changes balances and creates a numbered acknowledgement.

Keep original submissions, review history, reviewer, decision time, and reason. Block a repeated normalized bank/UPI reference for the same recipient account; treat references as strings. Before approval, require allocation of the entire payment to that resident's outstanding rent/deposit/other charges. Unexpected excess or a payment for multiple residents requires staff reconciliation outside this V1 flow; do not silently discard or misallocate money.

### REQ-08: Corrections, deposits, and refunds

Track refundable deposits independently of rent. An administrator can approve a reasoned deposit deduction or record a refund already made outside the app, with reference and date. A refund cannot exceed the eligible refundable balance. Approved financial events are immutable; corrections create linked reversals and replacement entries. Prevent duplicate refunds and concurrent over-allocation. Receipts remain available after checkout.

### REQ-09: Cleaning, waste, and maintenance

Managers configure property tasks by area, category, due time, and recurrence. Categories include cleaning, toilets, waste collection/disposal, and maintenance. Record completion time, staff name/reference, checklist results, notes, and optional photo. Actual cleaners do not need accounts. Distinguish expected due time, actual completion, and entry time.

Show open/missed tasks and issue history. Corrections require a reason and retain history. Published resident summaries must exclude internal personnel notes. Maintenance issues support category, location, priority, opened/resolved dates, and related expenses. Any waste quantity is optional and must include its unit; do not infer missing quantities.

### REQ-10: Complaints and customer care

Residents create identified tickets with category, description, and optional photos. Managers acknowledge, reply, mark work in progress, and resolve assigned-property tickets. Residents confirm closure or reopen with a reason. A resident can escalate to administrators; an explicit complaint about management is admin-only from creation. Managers must not receive its content in notifications, exports, or search.

Provide property contact details and distinguish the support inbox from an emergency service. Proposed default: flag unacknowledged tickets after 24 hours; this is an operational indicator, not a promised response SLA. Do not auto-close unresolved complaints.

### REQ-11: Cleanliness and satisfaction

Proposed default: one editable 1–5 cleanliness rating per active resident per calendar week, with optional feedback. Administrators see authors. Managers see aggregate ratings with sample size and admin-reviewed, redacted comments. Publish manager aggregates only with at least five distinct respondents for the selected period to reduce identification risk. Show "Insufficient responses" rather than zero. Complaints remain identified separately.

### REQ-12: Laundry

Managers configure machines, operating hours, slot duration, and maintenance blocks. Residents reserve only machines at their current hostel. Proposed defaults: 60-minute slots, today-and-tomorrow booking window (Asia/Kolkata), one active reservation per resident per day, resident cancellation until one hour before start. Managers can cancel later with a reason and notification. Show Today/Tomorrow tabs, one washer selector and an AM/PM clock. Mark available, booked, maintenance and own hours without exposing other residents’ names. Show the one-booking and cancellation rules before booking.

Reserve atomically: one machine/slot can have one active booking. No waiting list, payment, device connection, or automatic proof of machine use. Mark elapsed reservations as elapsed, not proof of usage. Block maintenance overlaps; notify residents when staff cancel affected reservations.

### REQ-13: Guests

Managers record visitor name, resident visited, contact when needed, purpose, arrival, and departure. Validate the host resident's active stay. No visitor ID scan, gate hardware, QR entry, guest login, or GPS tracking. Residents can view their own associated visits. Record corrections with actor/reason. Flag visits left open after the expected departure time.

### REQ-14: Temporary leave

Residents submit early-exit/late-return requests with reason and expected departure/return. Managers approve/reject. For a minor, record verified guardian confirmation for that specific request before approval. Admin override may change a decision with a reason but cannot bypass the minor's guardian-confirmation requirement.

Managers log actual departure and return. Overdue means approved/departed and past expected return; it is an operational exception, not a real-time location claim. Changes to approved times require a new decision; obtain fresh guardian confirmation for minors. Permanent move-out is a separate occupancy workflow.

### REQ-15: Fingerprint registration status

Record pending, registered, or failed status, enrollment date, and staff notes. Residents view their own status. Store no fingerprint image/template, hardware secret, or live entry log. Registration status is not evidence of entry/exit.

### REQ-16: Rules, announcements, FAQs, and contacts

Managers publish property content; administrators publish property or organization content. Retain version history for rules. Residents see applicable published material, publish date, and support contact. FAQs are searchable static content. Chatbot integration is a future phase.

### REQ-17: Expenses

Managers enter property expense drafts with category, date, amount, description, and optional receipt. Submit for administrator approval. Approval authorizes the expense; a separate event records an external disbursement. Managers submit disbursement evidence against an approved expense; administrators verify it before it affects cash reports. Disbursement cannot exceed the remaining approved amount. Reports distinguish submitted, approved-unpaid, payment-pending-review, and paid. Salaries cannot be entered as general expenses to circumvent salary restrictions.

### REQ-18: Salaries

Administrators maintain staff payee records, monthly salary amounts, property attribution, adjustments, and externally paid amount/date/reference. An employee record does not imply a login role. Managers cannot read salary rows or salary-inclusive totals. Exclude payroll tax, statutory deductions, payslip compliance, bank transfers, attendance-based calculations, and automatic payroll.

### REQ-19: Reporting and exports

Filter by permitted property and period; show generation time and data freshness. Use the following definitions:

| Metric | Definition |
|---|---|
| Occupancy snapshot | Occupied beds / serviceable beds at the snapshot; reserved beds shown separately; 0 serviceable beds gives N/A |
| Billed rent | Issued rent charges plus/minus approved rent adjustments attributed to the period |
| Rent collected | Verified rent payment allocations, net of linked reversals/refunds; report cash by external payment date and show posting date |
| Outstanding | Posted charges minus valid allocations/waivers as of cutoff; pending proofs do not reduce dues |
| Deposit held | Opening deposit balance + verified deposit receipts − approved deductions − recorded deposit refunds |
| Expense/salary cash | Recorded external disbursements net of reversals, not merely approved requests |
| Operating cash summary | Rent/other operating collections minus paid expenses/salaries; deposits shown separately; not accounting profit |
| Cleaning completion | Completed scheduled tasks / scheduled tasks due in period; also show on-time completion and counts |
| Complaint response/resolution | Time from submission to first staff response/resolution; unresolved count shown separately |
| Satisfaction | Average eligible ratings and respondent count; apply privacy threshold for manager views |
| Maintenance trend | Issues opened/resolved, unresolved backlog, categories, and linked approved/paid expenses by month |

Show manager activity by actor and property assignment history. Do not label property-wide ratings as a causal manager-performance score. Managers receive own-property metrics without salary-derived totals; admins receive comparisons and consolidated reports. CSV exports use the same permissions, safe cell escaping, filters, and an audit event.

### REQ-20: Notifications

Keep an in-app notification history for approval outcomes, payment decisions, laundry cancellation, tickets, announcements, and due/overdue reminders. Mobile push is optional and contains generic text plus a protected deep link. Staff rely on dashboard queues; staff web push is outside V1. Email covers applications, waiting-list offers, invitations and account recovery. Missing push delivery must not lose the underlying event.

### REQ-21: Privacy, retention, and deletion

Offer account-deletion requests in the app and a public request page. An admin verifies identity, explains retained business records, and processes the request. Revoke access promptly after confirmation; don't make clearing dues a prerequisite to requesting deletion. Separate deletable profile/media data from financial/audit references. Client approval C04 defines business-record retention before production.

Purge IDs after the agreed stay-plus-90-day deadline unless a documented, client-authorized retention exception applies. Record a deletion manifest so restoring a backup cannot republish expired data. Remove expired objects from backup sets according to the approved schedule. Never expose private attachments through a public bucket or ordinary CSV export.

### REQ-22: Capacity and recovery

Warn administrators at 70% of a monitored quota. At 90% file capacity, reject new upload reservations with a clear message and leave headroom; text-only operations may continue if other quotas permit. Do not discard retained documents to meet free limits. Pause onboarding that requires an ID upload when no space remains. Monitor database, storage, egress, email, and function quotas separately.

Free hosting cannot guarantee uninterrupted service or unlimited history. Keep an offline operational fallback through client-held exports and a restoration runbook. Back up database and uploaded files separately. See architecture for the backup operator and restore gate.

### REQ-23: Design and accessibility

Implement section 6 across resident and staff interfaces. Honor role visibility, readable text scaling, keyboard/screen-reader use, touch targets, contrast, and reduced motion. Never make an icon or illustration the only label for an action.

### REQ-24: Delivery and ownership

Client owns service accounts, source code, app-store accounts, and business data. Deliver configuration instructions, migrations, tested access policies, operational runbook, and training. Verify platform publishing requirements at submission time. Privacy/support/deletion pages are part of delivery; store approval dates are outside developer control.

## 6. Design specification

### 6.1 Identity and reference

The client requested a visual reset on 11 December 2026 using the supplied Duolingo-inspired language-learning concept. Adapt its lime/mint atmosphere, soft rounded typography, floating navigation, tactile buttons, white cards and forest-green feature panels to hostel living. Original Falimees house-buddy and hostel illustrations replace reference characters. No learning paths, points, streaks or rewards are added to the scope. See [design notes](docs/DESIGN.md).

Resident screens carry the strongest illustration and color. Staff screens share the type and components with calmer surfaces for operational information. V1 remains a light theme.

### 6.2 Tokens

| Token | Value | Use |
|---|---|---|
| Background | `#EDF7E9` | Mint page base; lime gradient above |
| Surface | `#FCFFF9` | Cards, forms and navigation |
| Ink | `#18351A` | Text |
| Forest | `#193B18` | Feature panels, selected controls |
| Green | `#68C332` | Primary actions with Forest labels |
| Deep green | `#307516` | Text links, focus, icons |
| Lime tint | `#DDF0BA` | Selection and highlights |
| Muted | `#637260` | Supporting text |
| Line | `#DAE6D4` | Dividers and input borders |
| Lavender / peach / blue | `#E9E0FA` / `#FFE8C7` / `#E0EDFF` | Service icon backgrounds |
| Error | `#AD3442` | Error text; always explain recovery |

Status is communicated with readable labels as well as color. Primary buttons use dark labels on bright green; text links use deep green. Verify final contrast, focus and scaling during accessibility acceptance.

### 6.3 Typography and layout

- Bundle licensed **Nunito** for the rounded wordmark, headings, navigation and body. DM Sans remains available for data-specific typography. No runtime font downloads.
- Sentence-case headings: 32 px screen, 26 px feature, 20 px section; body 14–16 px. Wordmark 28–40 px, with constrained scaling in tight layouts.
- Surfaces use 24–28 px corners, inputs/buttons 18 px, soft shadows and generous spacing. Mobile gutters 20 px; desktop 32 px.
- Resident home has a compact greeting with an animated house buddy, a curved white stay panel with dark details and hostel artwork, two actionable summaries (amount due and open requests) inside that panel, four service shortcuts and open requests; notices and FAQs are available under Rules. Values come from existing app data.
- Floating resident navigation retains Home, Payments, Services and Me. Staff retains role-specific sidebar/drawer navigation.
- Controls must support keyboard access and readable semantics. Validate large text and assistive technology before client acceptance; decorative imagery is excluded from semantics.
- The mascot continuously bobs, waves and hops while the home screen is active, with tap-to-replay. The property illustration gently floats and tilts. Disable motion for reduced-motion users and pause it when the app is backgrounded or its ticker is disabled. No paper texture.

### 6.4 Navigation and representative screens

| Interface | Structure | Important behavior |
|---|---|---|
| Resident Home | Compact greeting/house buddy, curved white stay card, actionable summaries, service shortcuts and open requests | Show useful stay/status content above the fold; no large marketing hero |
| Payments | Due/paid/deposit summary; charge list; payment submission and review timeline | Use exact states: Submitted, Under review, Verified, Rejected; avoid a premature Paid badge |
| Services | Swipeable selector for laundry, complaints/support, leave, cleanliness, guest history, rules, fingerprint status and transfers | Full-screen white gallery, object illustrations, a curved thumbnail picker and compact outlined Open action; synchronized slide/fade with touch, mouse and keyboard support |
| Me | Profile, guardian/emergency details, ID upload/status, fingerprint status, preferences/deletion | Explain who can see IDs and feedback |
| Manager dashboard | Property selector; approvals/operations queues; occupancy and collections | Scope all visible counts and actions to assigned properties |
| Admin dashboard | Cross-property filters; payment queue; comparison/report views | Salary-inclusive totals and identified feedback only here |

Resident bottom navigation: **Home / Payments / Services / Me**. Accommodation requests open from My stay. A new applicant sees their admission progress and can complete their profile or view the bed request.

Staff navigation: **Dashboard / Properties / Residents / Bookings / Finance / Operations / Reports / Settings**. Use a sidebar at widths of 1024+ logical pixels and a drawer below. Finance contains role-permitted sections; Salary is admin-only. Mobile staff tables prioritize essential columns, with record detail for the rest; avoid horizontal page scrolling.

Build reusable rounded surface cards, status badges, rent summaries, room cards, machine slots, complaint timelines, approval panels, private upload fields, and responsive tables. Each supports loading, empty, error, offline, permission-denied, and quota states. Button labels describe the action: "Send payment details", "Verify payment", "Approve leave".

## 7. Proposed configurable defaults

These defaults make the draft implementable. Client approval can replace them before development; settings changes apply prospectively.

| Setting | Proposed V1 default | Owner |
|---|---|---|
| Check-in requirements | Verified email, completed profile, admin-verified ID, required guardian admission consent; unpaid dues allowed | Admin policy |
| Reservation expiry | 48 hours after approval; staff can explicitly extend | Manager/admin |
| Due date | Billing anniversary; no automatic fine | Admin |
| Laundry | 60 minutes; today and tomorrow only (Asia/Kolkata); one active booking/day; cancellation until one hour before start | Manager/admin per property |
| Rating | One/resident/week; manager aggregates need five respondents | Admin |
| Unacknowledged complaint flag | 24 hours; no auto-close | Admin |
| Initial media limits | Images only; up to two ID images at 250 KB each; one payment proof at 200 KB; two ticket/task photos at 200 KB each | Admin may lower; increases need capacity review |
| Upload quality | Preserve readable ID/reference text; ask for a cropped/resubmitted image if compression makes it unreadable | Product behavior |
| Quota action | Alert at 70%; stop new file reservations at 90% | System/admin |
| Pilot | One hostel; expand after acceptance | Client |

## 8. Nonfunctional requirements

- Enforce role/property access in the backend, including file downloads, exports, counts, and reports.
- Ensure critical writes are atomic and safe to retry. Offline UI must not claim successful payment verification, booking, or leave approval.
- Load paginated lists; avoid subscribing every user to all realtime tables. Target a usable primary screen within three seconds on the pilot's representative devices/network after authentication; measure and record results, without claiming a hosting SLA.
- Preserve audit actor, timestamp, action, reason, and record links for financial, access, occupancy, guardian, and document operations.
- Keep secrets, raw IDs, UPI evidence, and guardian details out of analytics, push payloads, and application error logs.
- Separate development/test from production. Use fictional test residents and documents.
- Keep a daily encrypted backup/export operation and prove restoration before launch. The client must name the operator and storage destination.

## 9. Delivery milestones

| Milestone | Reviewable output / exit condition |
|---|---|
| M0: Approval | Client signs scope, permissions, design, commercial revision, and operating policies |
| M1: Design and foundation | Six representative screens reviewed; theme/components, authentication, roles and private media access tested |
| M2: Accommodation and finance | Admission, allocations, recurring dues, review/verification, deposit/refund workflows reconcile |
| M3: Operations and services | Cleaning, maintenance, tickets, ratings, laundry, visitors, leave, content, expenses/salaries functional |
| M4: Reports and release readiness | Reporting definitions verified; device/accessibility testing, restore drill, staff training and store preparation complete |
| M5: Pilot and rollout | One-hostel data reconciled, critical defects resolved, client accepts rollout |

Estimate effort and dates after M0 scope/commercial agreement. Source-code handover and client account ownership are required regardless of the chosen support arrangement.

## 10. Approval register

| ID | Client approval / supplied information | Gate |
|---|---|---|
| C01 | Expanded feature scope, revised fee/timeline, milestone payments and maintenance terms | Development commitment |
| C02 | Brand treatment, representative screens, colors, typography and any existing logo rights | Design acceptance |
| C03 | Guardian verification/consent procedure, required admission fields and privacy notices | Admission production launch |
| C04 | Permitted ID types; ID stay-plus-90-day policy; unadmitted-applicant, guardian, guest, complaint, payment-proof and financial/audit retention; any record-hold procedure | Production data collection |
| C05 | Property inventory, rents/deposits, payee UPI/bank destinations, admin verification procedure, configured defaults | Pilot |
| C06 | Free-tier capacity ceilings, upload restrictions, no guaranteed availability, explicit upgrade process | Hosting acceptance |
| C07 | Backup operator, existing encrypted storage, retention and restore responsibilities | Pilot |
| C08 | Client-owned domain/email, app-store/service accounts, support contact and publication text | Release |
| C09 | Manual opening data reconciled and approved; no historical import | Pilot |
| C10 | Acceptance results and authorization to expand beyond pilot | Rollout |

No unresolved C03/C04/C07 policy may be silently chosen by an implementer for production. The draft and development with synthetic data can proceed while the client reviews them.

## 11. Cost and free-service assumptions

The target is zero billed cloud services within available free allowances. App-store fees, domain registration, development, and support remain separate. Supabase currently lists 500 MB database, 1 GB files, free basic MFA, and no included automatic backups; inactive projects may pause. These limits do not promise a full year's capacity at the target population. [Supabase pricing](https://supabase.com/pricing).

At the proposed two × 250 KB ID image cap, 1,000 resident ID sets alone can consume about 500 MB. At 200 KB per proof, 1,000 payment proofs add about 200 MB/month, before complaints or operations photos. Retention approval and capacity monitoring are therefore launch requirements, not optional optimizations.

Configure custom SMTP; Supabase's default mail service is not appropriate for resident onboarding. Use Resend Free, respecting its 100-email/day allowance, and preserve capacity for verification/reset messages. Do not promise same-day onboarding of 1,000 residents. [Supabase SMTP](https://supabase.com/docs/guides/auth/auth-smtp), [Resend pricing](https://resend.com/pricing).

Use Cloudflare Pages Free within its hosting/build limits. [Cloudflare Pages limits](https://developers.cloudflare.com/pages/platform/limits/). Use Firebase only for FCM. Firebase Storage/Functions are outside the chosen design because they require billing-enabled plans. [Firebase Storage requirements](https://firebase.google.com/docs/storage/faq-and-troubleshooting), [Firebase Functions requirements](https://firebase.google.com/docs/functions/faq-and-troubleshooting).

Service references were checked during planning on 11 December 2026; recheck before provisioning and quotation.

## 12. Acceptance checklist

| Test | Required outcome | Requirements |
|---|---|---|
| AT-01 | Expired invitations, public signup, self-assigned roles and unverified access cannot bypass admission | REQ-01, REQ-03 |
| AT-02 | Admin privileged actions require MFA; suspension/reassignment takes effect without waiting for a UI refresh | REQ-01, REQ-02 |
| AT-03 | Resident A cannot read resident B's profile, files, payments, bookings or tickets, even by direct API/object ID | REQ-04, REQ-21 |
| AT-04 | Managers cannot access unassigned properties, original IDs, salaries, raw feedback, or derived salary totals | REQ-02, REQ-04, REQ-11, REQ-18, REQ-19 |
| AT-05 | Concurrent approvals allocate one bed once; expiration/cancellation releases reservations | REQ-05 |
| AT-06 | Check-in permits unpaid dues but enforces admission conditions; checkout stops future cycles | REQ-03, REQ-05, REQ-06 |
| AT-07 | Joining dates 28–31, leap years and repeated scheduled jobs produce correct, unique monthly charges | REQ-06 |
| AT-08 | Partial payment, duplicate reference, stale allocation, rejection/resubmission and double approval preserve totals | REQ-07 |
| AT-09 | Manager review never marks rent paid; reversals/refunds preserve history and prevent negative eligible balances | REQ-07, REQ-08 |
| AT-10 | Same-hostel and cross-hostel moves preserve billing anchor/history and expose only authorized records | REQ-05, REQ-06 |
| AT-11 | Task recurrence, missed work, late completion and corrections appear correctly in operational metrics | REQ-09, REQ-19 |
| AT-12 | Tickets reopen/escalate correctly; complaints about management remain admin-only | REQ-10 |
| AT-13 | Feedback identity and small-sample data cannot leak through manager screens, API, notifications or CSV | REQ-11, REQ-19 |
| AT-14 | Concurrent laundry requests produce one reservation; maintenance cancellations notify affected residents | REQ-12 |
| AT-15 | Guest log validation and minor leave guardian requirements hold, including admin override, time amendments and attempted birth-date/contact edits | REQ-03, REQ-13, REQ-14 |
| AT-16 | Fingerprint status works without biometric storage/device data; applicable content versions display correctly | REQ-15, REQ-16 |
| AT-17 | Expense approval versus payment and salary isolation reconcile with reports; opening balances are not new cash | REQ-06, REQ-17, REQ-18, REQ-19 |
| AT-18 | Lost push does not lose in-app events; logout/reassignment prevents deep-link access | REQ-20 |
| AT-19 | ID expiry, deletion requests, legal/policy holds and restore-time suppression follow the client-approved policy | REQ-21 |
| AT-20 | Quota/full-storage, compression failure, denied camera/push, offline and upload retry states have usable recovery | REQ-22, REQ-23 |
| AT-21 | Android/iOS/staff web support long content, 200% text, keyboard/screen reader, visible focus and tested contrast | REQ-23 |
| AT-22 | Database plus media restore succeeds, expired data remains suppressed, and backup age is visible | REQ-22, REQ-24 |
| AT-23 | Seeded 10-hostel/1,000-resident workload meets agreed pilot performance and quota expectations | REQ-19, REQ-22 |
| AT-24 | Client receives accounts/source/runbook/training and approves pilot reconciliation and rollout | REQ-24 |

## 13. Sign-off

| Field | Client completion |
|---|---|
| Client representative / role | |
| Approved document version | |
| Approved changes or exceptions | |
| Approval register completion / attachments | |
| Revised commercial agreement reference | |
| Approval date / signature | |

Approval covers the named version and written exceptions. Subsequent scope, financial-policy, or access changes require a documented revision.
# Profile personalization revision — 12 December 2026

Residents can choose a gender (Female, Male, Non-binary, Prefer not to say), select a 3D avatar or upload a profile photo, and edit their own contact information. Gender suggests avatar ordering without restricting selection. A photo replaces an avatar; Cancel discards local choices. Profile uploads are separate from identity evidence and capped at 150 KB after normalization. Residents may read their own photos; administrators retain authorized private-media access, and managers cannot read these photos. Standard profile fields follow the existing resident/property access rules. International phone format with an explicit country code is required for resident and emergency numbers, and for a guardian number when supplied. Format validation does not verify ownership or number allocation.

Me shows a compact stay tile beside the resident details, keeps Sign out separate, and places the red account-deletion request last. Fingerprint remains in Services. Payment summaries emphasize amounts and actions, with explanations and original charge details available on demand. Existing payment-verification and deletion-request processes remain unchanged.
