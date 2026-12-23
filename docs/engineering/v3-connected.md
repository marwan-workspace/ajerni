# Connected navigation and listing covers

Applies to FR-01, FR-05–10, FR-17 and FR-28. For local startup follow [the GP1 runbook](gp1-rehearsal.md). The connected build opens the customer shell. Home and Explore share one query and preserve draft input, while Explore exposes advanced filters. Messages and My Rentals load on first visit for a signed-in profile. Leaving the signed-out form clears credentials. Changing profile discards the retained private tabs. A guest attempting a private tab is directed to Profile. A back action from a secondary tab returns home. Existing detail and account links remain routable.

The fixture router requires an explicit debug flag with no configured API. It is kept for regression coverage. The Jordan rental information pilot is the customer-facing Copilot. Qualification of legal content remains external.

## Gallery rollout

Apply 057, then 058 and 059 before the API. Pause writes and check backups as described in [the currency rollout](jod-fils.md). Migration 058 adds an invoker-rights projection over the existing public search and gallery routines. No image data is stored twice. A single request returns the optional first processed photo ID per listing. The media endpoint rechecks availability. Drafts and archived photos stay private. A missing cover leaves the location visible. Migration 059 adjusts the inclusive limit on the underlying query and rejects fractions below one fils.

Run the database group. The gallery fixture checks draft denial, owner ordering, deletion and archival. The price fixture checks the highest sale amount. Regenerate the schema catalogue from the matching local stack. For compatible recovery retain the original RPC and deploy an API using it, while preserving three-place currency handling. Repair permissions or limits through a reviewed forward migration. No hosted migration was run.

## Design and test contract

The Ajerni wordmark, forest primary color and warm neutral surfaces are shared between languages. Maintain the DM Sans and IBM Plex Sans Arabic families. Use directional spacing and icons, concise titles and large interactive targets. Compact navigation keeps accessible labels even when text does not fit. UI review includes 320 logical pixels, doubled text, light and dark modes, English and Arabic, and account changes while private screens are retained.

Run the mobile verifier plus the separate connected suite. Use the synthetic inventory check before changing simulation availability. Verify media and RTL on the emulator, then repeat on hardware. Offline geography provides approximate orientation only. No public address or exact pin should appear in the public response.
