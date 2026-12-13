# Property History for rental participants

Open **My contracts**, select an active or completed rental, and choose **Property History**. The timeline lists up to 20 recent acknowledgements of inspections and completed repairs for that agreement. A disputed or unreviewed inspection is excluded.

The signed-in participant is resolved from the verified session. The database restricts the read to the lessor and tenant of that rental. The response contains event types and dates. It omits participant names, notes, addresses, files, and records from other agreements. Demo-signed drafts do not appear as active tenancies.

Property History stays within one agreement. Sharing across tenancies would require a separate privacy decision covering the audience, consent and withdrawal.

Run `node tool/verify.mjs database` to replay [the reviewer and history checks](../../supabase/tests/gp1-reviewer-and-history-boundaries.sql). The fixture checks successive rentals of the same property, the exact event fields, disputed inspections, staff access and reassignment of identity and ownership reviewers.
