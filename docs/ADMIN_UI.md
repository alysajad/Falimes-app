# Admin workspace

The admin portal follows the resident and manager design: Nunito typography, forest-green text, white surfaces, soft green accents, rounded controls, and bundled property/service illustrations. The dashboard emphasizes review queues and property occupancy. Dense operational facts are disclosed inside records or report sections.

## Navigation

Phone tabs are **Overview**, **Finance**, **People**, and **More**. More provides Bookings, Properties, Reports, Operations, and Settings. The desktop sidebar retains direct access to all existing destinations. The property selector scopes summaries and lists across the staff workspace. Switching demo roles resets the finance category to Payments.

## Overview

The property summary shows occupied and available beds. Approval desk links to payment reviews, expenses, and salaries. Property rows open the selected property's rooms. Identity checks, account requests, and complaints remain reachable, alongside recent payment submissions. Wide screens show the approval desk and property list side by side; narrow screens stack them.

Payment counts use the existing server dashboard count when available. Other queue previews use the current authorized snapshot; this change does not introduce new aggregation endpoints or accounting calculations.

## Administrative controls

Finance keeps payment verification, rejection, reversals, rent/deposit charges, expenses, salaries, and adjustments in their existing workflows. Payment amount and reference are visible above expandable Record details. Bank confirmation and verification notes remain required by the existing payment decision form.

People keeps identity review, attachments, rent settings, guardian consent, and admission controls in resident records. Operations groups house care, resident requests, community, and admin-only account requests/reviewed feedback.

Applications handles referrals, applicant decisions, invitation delivery and the waiting list. Properties → Edit public listing manages publication and public gallery URLs.

Settings groups staff invitations, manager assignments, and a collapsible staff directory under People & access. Notifications and reconciliation are under Housekeeping. Storage and retention controls expand separately, with approval status visible before expansion. Existing reconciliation confirmations, retention policy fields, and retention hold forms are preserved. Sign out stays separate.

Reports show collected rent and outstanding amounts first. Financial breakdown includes deposits, expenses, and admin-only salaries. Occupancy, monthly activity, and manager activity expand independently. Date filtering and CSV export remain available.

## Validation

`flutter test test/widget_test.dart` includes an admin navigation check at 320px with 1.4× text. `npm run test:admin` checks 390px, 320px, and 1440px, opening payment and identity review forms, salary entry, staff assignment, retention controls, admin operations, and report disclosures. These checks cancel review forms; they do not approve transactions or change real accounts. Browser screenshots are saved to `artifacts/screenshots/admin-*`.

This redesign changes presentation and navigation. Existing command handlers and server authorization remain in place. Demo checks do not replace live Auth/Storage and backend deployment validation.

Validated on 21 December 2026: static analysis and all 21 UI tests passed. Admin and manager browser workflow checks passed at 320px, 390px, and 1440px, alongside resident/admin regression flows. Web release and Android debug builds were produced. Per the user's request, device installation was deferred and review continued in the browser.
