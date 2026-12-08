# Account and message reports

From a connected conversation, use **Report account** to report the other participant or **Report message** beside a message that participant sent. Choose a reason and optionally add context. **Account and message reports** in the account screen shows your own receipts and their status. Reported users cannot read the receipts or the reporter's note.

Explicitly assigned conversation reviewers see a staff queue in the same screen. They can view the reported account ID and, where applicable, the single reported message. A recorded dismissal or escalation includes the reviewer, timestamp, and internal rationale. Reviewers cannot see or decide a case involving their own account. The workflow records escalation and does not suspend an account automatically.

Migration 202612080029 creates independent reviewer assignments and report storage. Assign or revoke a reviewer through the approved backend operations process in ajerni_internal.conversation_report_reviewers. Existing listing-review assignments do not grant access to private conversation reports. The application does not grant reviewer access itself.

Use synthetic accounts and messages for validation. The SQL fixture covers reporter isolation, guest denial, idempotency, exclusion of self-sent messages, reviewer scope, private evidence, and repeat-safe decisions. Confirm staff coverage, evidence retention, and an escalation response process before production use.
