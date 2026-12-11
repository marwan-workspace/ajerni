# ADR-001 · Connected mobile app and database authorization

Status · In use at the audited baseline.

Flutter communicates with a versioned NestJS API. Supabase Auth issues user access tokens. The API verifies tokens and passes authorized caller context through to the data layer. Database policies and transactional functions enforce participant, owner, and staff boundaries, including for concurrent writes.

Use explicit, narrowly scoped backend privileges for storage and operational tasks that need them. Test both API boundaries and direct database permission behavior. Feature acceptance needs connected evidence across the mobile, API and database paths.
