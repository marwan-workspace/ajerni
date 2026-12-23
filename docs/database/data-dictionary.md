# Application data dictionary

Local PostgreSQL metadata through migration **202612240070** · catalogue fingerprint b656731238ea.

382 columns in 53 tables. Classification marks the handling concern at rest. An account or operational field can still identify a participant. Publish only through reviewed projections. See [access matrix](rls-policy-matrix.md) for each table’s grants and policies. Column defaults use the PostgreSQL expression. A dash means no default. Composite and conditional keys are defined below each table.

## Enumerated values

Values come from the type catalogue. A stored label does not guarantee an implemented application transition.

- `public.contract_status` — `draft`, `pending_signatures`, `active`, `completed`, `disputed`, `terminated`
- `public.inspection_type` — `check_in`, `check_out`, `routine`
- `public.listing_type` — `rent`, `sale`, `both`
- `public.offer_status` — `pending`, `accepted`, `rejected`, `countered`, `cancelled`
- `public.property_status` — `draft`, `available`, `reserved`, `rented`, `sold`, `archived`
- `public.user_role` — `tenant`, `lessor`, `admin`

## ajerni_internal.agreement_documents

Issued private PDF bytes and verification digest. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `version_id` | `uuid` | No | — | FK, UK | Account / operational |
| `pdf` | `bytea` | Yes | — | — | Restricted |
| `issued_at` | `timestamp with time zone` | Yes | — | — | Account / operational |
| `sha256` | `text` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `agreement_documents_check` — `CHECK (pdf IS NULL AND issued_at IS NULL AND sha256 IS NULL OR pdf IS NOT NULL AND issued_at IS NOT NULL AND sha256 IS NOT NULL)`
- `agreement_documents_pdf_check` — `CHECK (octet_length(pdf) <= 1048576)`
- `agreement_documents_pkey` — `PRIMARY KEY (id)`
- `agreement_documents_sha256_check` — `CHECK (sha256 ~ '^[0-9a-f]{64}$'::text)`
- `agreement_documents_version_id_fkey` — `FOREIGN KEY (version_id) REFERENCES public.contract_review_copies(version_id) ON DELETE CASCADE`
- `agreement_documents_version_id_key` — `UNIQUE (version_id)`

## public.contract_review_copies

Frozen reviewed text and content hash. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (version_id, frozen_at, sha256).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `version_id` | `uuid` | No | — | PK, FK | Account / operational |
| `frozen_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `snapshot_text` | `text` | No | — | — | Restricted |
| `sha256` | `text` | No | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `contract_review_copies_pkey` — `PRIMARY KEY (version_id)`
- `contract_review_copies_sha256_check` — `CHECK (sha256 ~ '^[0-9a-f]{64}$'::text)`
- `contract_review_copies_version_id_fkey` — `FOREIGN KEY (version_id) REFERENCES public.contract_versions(id) ON DELETE CASCADE`

## public.contract_version_reviews

Participant decisions tied to an exact version. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `version_id` | `uuid` | No | — | FK | Account / operational |
| `reviewer_id` | `uuid` | No | — | FK | Account / operational |
| `decision` | `text` | No | — | — | Account / operational |
| `note` | `text` | Yes | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER contract_version_reviews_freeze_copy AFTER INSERT ON public.contract_version_reviews FOR EACH ROW EXECUTE FUNCTION ajerni_internal.freeze_agreement_review_copy()`
- `CREATE TRIGGER inbox_contract_review AFTER INSERT ON public.contract_version_reviews FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_contract_review()`
- `contract_version_reviews_decision_check` — `CHECK (decision = ANY (ARRAY['approved'::text, 'changes_requested'::text]))`
- `contract_version_reviews_note_check` — `CHECK (note IS NULL OR length(note) <= 1000)`
- `contract_version_reviews_pkey` — `PRIMARY KEY (id)`
- `contract_version_reviews_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `contract_version_reviews_version_id_fkey` — `FOREIGN KEY (version_id) REFERENCES public.contract_versions(id) ON DELETE RESTRICT`
- `contract_version_reviews_version_id_reviewer_id_key` — `UNIQUE (version_id, reviewer_id)`

## public.contract_versions

Immutable rental terms and bilingual preview by version. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `contract_id` | `uuid` | No | — | FK | Account / operational |
| `version_no` | `integer` | No | — | — | Account / operational |
| `source_offer_id` | `uuid` | No | — | FK | Account / operational |
| `source_offer_revision` | `integer` | No | — | FK | Account / operational |
| `monthly_rent` | `numeric` | No | — | — | Financial |
| `start_date` | `date` | No | — | — | Account / operational |
| `end_date` | `date` | Yes | — | — | Account / operational |
| `created_by` | `uuid` | No | — | FK | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `previous_version_id` | `uuid` | Yes | — | FK | Account / operational |
| `author_request_id` | `uuid` | Yes | — | — | Account / operational |
| `agreement_preview` | `jsonb` | Yes | — | — | Restricted |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER contract_versions_guard_renewal BEFORE INSERT ON public.contract_versions FOR EACH ROW EXECUTE FUNCTION ajerni_internal.guard_renewal_revision()`
- `CREATE TRIGGER contract_versions_snapshot_preview BEFORE INSERT ON public.contract_versions FOR EACH ROW EXECUTE FUNCTION ajerni_internal.snapshot_rental_agreement_preview()`
- `contract_versions_authoring_pair` — `CHECK ((previous_version_id IS NULL) = (author_request_id IS NULL))`
- `contract_versions_check` — `CHECK (end_date > start_date)`
- `contract_versions_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE RESTRICT`
- `contract_versions_contract_id_version_no_key` — `UNIQUE (contract_id, version_no)`
- `contract_versions_created_by_fkey` — `FOREIGN KEY (created_by) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `contract_versions_monthly_rent_check` — `CHECK (monthly_rent > 0::numeric)`
- `contract_versions_pkey` — `PRIMARY KEY (id)`
- `contract_versions_predecessor_fk` — `FOREIGN KEY (contract_id, previous_version_id) REFERENCES public.contract_versions(contract_id, id) ON DELETE RESTRICT`
- `contract_versions_predecessor_pair` — `UNIQUE (contract_id, id)`
- `contract_versions_rent_fils` — `CHECK (monthly_rent < '10000000000'::bigint::numeric AND scale(monthly_rent) <= 3)`
- `contract_versions_source_offer_id_source_offer_revision_fkey` — `FOREIGN KEY (source_offer_id, source_offer_revision) REFERENCES public.offer_revisions(offer_id, revision)`
- `contract_versions_version_no_check` — `CHECK (version_no > 0)`
- `CREATE UNIQUE INDEX contract_versions_request_idx ON public.contract_versions USING btree (contract_id, created_by, author_request_id) WHERE (author_request_id IS NOT NULL)`

## public.contracts

Rental agreement, parties, source revision and current tenancy status. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, property_id, lessor_id, tenant_id, offer_id, agreement_type, start_date, end_date, status, created_at, updated_at, monthly_rent, accepted_offer_revision).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `extensions.uuid_generate_v4()` | PK | Account / operational |
| `property_id` | `uuid` | No | — | FK | Account / operational |
| `lessor_id` | `uuid` | No | — | FK | Account / operational |
| `tenant_id` | `uuid` | No | — | FK | Account / operational |
| `offer_id` | `uuid` | Yes | — | FK | Account / operational |
| `agreement_type` | `public.listing_type` | No | — | — | Account / operational |
| `total_agreed_price` | `numeric` | Yes | — | — | Financial |
| `start_date` | `date` | No | — | — | Account / operational |
| `end_date` | `date` | Yes | — | — | Account / operational |
| `status` | `public.contract_status` | No | `'draft'::public.contract_status` | — | Account / operational |
| `contract_pdf_url` | `text` | Yes | — | — | Account / operational |
| `document_hash_sha256` | `character(64)` | Yes | — | — | Account / operational |
| `lessor_signed_at` | `timestamp with time zone` | Yes | — | — | Account / operational |
| `tenant_signed_at` | `timestamp with time zone` | Yes | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `monthly_rent` | `numeric` | Yes | — | — | Financial |
| `accepted_offer_revision` | `integer` | Yes | — | FK | Account / operational |
| `renewal_request_id` | `uuid` | Yes | — | FK, UK | Account / operational |

**Constraints, indexes and application triggers**

- `check_distinct_parties` — `CHECK (lessor_id <> tenant_id)`
- `contracts_accepted_offer_revision_fk` — `FOREIGN KEY (offer_id, accepted_offer_revision) REFERENCES public.offer_revisions(offer_id, revision)`
- `contracts_agreed_pricing` — `CHECK (total_agreed_price IS NOT NULL OR agreement_type = 'rent'::public.listing_type AND monthly_rent IS NOT NULL AND offer_id IS NOT NULL AND accepted_offer_revision IS NOT NULL)`
- `contracts_lessor_id_fkey` — `FOREIGN KEY (lessor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `contracts_monthly_rent_check` — `CHECK (monthly_rent > 0::numeric)`
- `contracts_offer_id_fkey` — `FOREIGN KEY (offer_id) REFERENCES public.rental_offers(id) ON DELETE SET NULL`
- `contracts_pkey` — `PRIMARY KEY (id)`
- `contracts_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE RESTRICT`
- `contracts_renewal_request_id_fkey` — `FOREIGN KEY (renewal_request_id) REFERENCES ajerni_internal.lease_renewal_requests(id) ON DELETE RESTRICT`
- `contracts_renewal_request_id_key` — `UNIQUE (renewal_request_id)`
- `contracts_rent_fils` — `CHECK (monthly_rent < '10000000000'::bigint::numeric AND scale(monthly_rent) <= 3)`
- `contracts_tenant_id_fkey` — `FOREIGN KEY (tenant_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `contracts_total_agreed_price_check` — `CHECK (total_agreed_price > 0::numeric)`
- `contracts_total_fils` — `CHECK (total_agreed_price < '1000000000000'::bigint::numeric AND scale(total_agreed_price) <= 3)`
- `CREATE INDEX contracts_active_property_idx ON public.contracts USING btree (property_id) WHERE (status = 'active'::public.contract_status)`
- `CREATE INDEX contracts_lease_expiry_idx ON public.contracts USING btree (end_date, id) WHERE ((status = 'active'::public.contract_status) AND (agreement_type = 'rent'::public.listing_type) AND (end_date IS NOT NULL))`
- `CREATE INDEX contracts_lessor_idx ON public.contracts USING btree (lessor_id, id)`
- `CREATE INDEX contracts_open_property_idx ON public.contracts USING btree (property_id) WHERE (status = ANY (ARRAY['draft'::public.contract_status, 'pending_signatures'::public.contract_status, 'active'::public.contract_status, 'disputed'::public.contract_status]))`
- `CREATE INDEX contracts_tenant_page_idx ON public.contracts USING btree (tenant_id, id)`
- `CREATE INDEX idx_contracts_tenant ON public.contracts USING btree (tenant_id)`
- `CREATE UNIQUE INDEX contracts_initial_offer_idx ON public.contracts USING btree (offer_id) WHERE (renewal_request_id IS NULL)`

## ajerni_internal.conversation_report_reviewers

Explicit access to conversation report review. See the [moderation model](moderation-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `granted_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `revoked_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `conversation_report_reviewers_pkey` — `PRIMARY KEY (profile_id)`
- `conversation_report_reviewers_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`

## ajerni_internal.conversation_reports

Account and message reports with scoped evidence. See the [moderation model](moderation-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `conversation_id` | `uuid` | No | — | FK | Account / operational |
| `reporter_id` | `uuid` | No | — | FK | Account / operational |
| `subject_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `kind` | `text` | No | — | — | Account / operational |
| `message_id` | `uuid` | Yes | — | FK | Account / operational |
| `evidence` | `text` | Yes | — | — | Restricted |
| `reason` | `text` | No | — | — | Account / operational |
| `details` | `text` | Yes | — | — | Restricted |
| `status` | `text` | No | `'submitted'::text` | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `reviewer_id` | `uuid` | Yes | — | FK | Account / operational |
| `rationale` | `text` | Yes | — | — | Restricted |
| `reviewed_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `conversation_reports_check` — `CHECK (reporter_id <> subject_id)`
- `conversation_reports_check1` — `CHECK ((kind = 'message'::text) = (message_id IS NOT NULL))`
- `conversation_reports_check2` — `CHECK ((kind = 'message'::text) = (evidence IS NOT NULL))`
- `conversation_reports_check3` — `CHECK (status = 'submitted'::text AND reviewer_id IS NULL AND rationale IS NULL AND reviewed_at IS NULL OR status <> 'submitted'::text AND reviewer_id IS NOT NULL AND rationale IS NOT NULL AND reviewed_at IS NOT NULL)`
- `conversation_reports_conversation_id_fkey` — `FOREIGN KEY (conversation_id) REFERENCES public.listing_conversations(id) ON DELETE RESTRICT`
- `conversation_reports_details_check` — `CHECK (char_length(details) <= 1000)`
- `conversation_reports_evidence_check` — `CHECK (char_length(evidence) <= 4000)`
- `conversation_reports_kind_check` — `CHECK (kind = ANY (ARRAY['account'::text, 'message'::text]))`
- `conversation_reports_message_id_fkey` — `FOREIGN KEY (message_id) REFERENCES public.listing_messages(id) ON DELETE RESTRICT`
- `conversation_reports_pkey` — `PRIMARY KEY (id)`
- `conversation_reports_rationale_check` — `CHECK (char_length(rationale) >= 1 AND char_length(rationale) <= 500)`
- `conversation_reports_reason_check` — `CHECK (reason = ANY (ARRAY['suspected_fraud'::text, 'inappropriate_content'::text, 'other'::text]))`
- `conversation_reports_reporter_id_fkey` — `FOREIGN KEY (reporter_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `conversation_reports_reporter_id_request_id_key` — `UNIQUE (reporter_id, request_id)`
- `conversation_reports_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES ajerni_internal.conversation_report_reviewers(profile_id) ON DELETE RESTRICT`
- `conversation_reports_status_check` — `CHECK (status = ANY (ARRAY['submitted'::text, 'dismissed'::text, 'escalated'::text]))`
- `conversation_reports_subject_id_fkey` — `FOREIGN KEY (subject_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `CREATE INDEX conversation_reports_by_author ON ajerni_internal.conversation_reports USING btree (reporter_id, id)`
- `CREATE INDEX conversation_reports_by_status ON ajerni_internal.conversation_reports USING btree (status, id)`

## ajerni_internal.copilot_budgets

Daily pseudonymous and overall Gemini request counts. No questions or responses. See the [authentication model](authentication-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `day_utc` | `date` | No | — | PK | Account / operational |
| `scope` | `text` | No | — | PK | Account / operational |
| `requests` | `integer` | No | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `copilot_budgets_pkey` — `PRIMARY KEY (day_utc, scope)`
- `copilot_budgets_requests_check` — `CHECK (requests >= 1 AND requests <= 100)`

## ajerni_internal.favorite_collection_items

Links favorites to collections without copying listings. See the [listings model](listings-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `collection_id` | `uuid` | No | — | PK, FK | Account / operational |
| `property_id` | `uuid` | No | — | PK, FK | Account / operational |

**Constraints, indexes and application triggers**

- `favorite_collection_items_pkey` — `PRIMARY KEY (profile_id, collection_id, property_id)`
- `favorite_collection_items_profile_id_collection_id_fkey` — `FOREIGN KEY (profile_id, collection_id) REFERENCES ajerni_internal.favorite_collections(profile_id, id) ON DELETE CASCADE`
- `favorite_collection_items_profile_id_property_id_fkey` — `FOREIGN KEY (profile_id, property_id) REFERENCES public.property_favorites(profile_id, property_id) ON DELETE CASCADE`
- `CREATE INDEX favorite_collection_items_favorite_idx ON ajerni_internal.favorite_collection_items USING btree (profile_id, property_id)`

## ajerni_internal.favorite_collections

Named folders for an account’s saved listings. See the [listings model](listings-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `id` | `uuid` | No | — | PK | Account / operational |
| `name` | `text` | No | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `favorite_collections_name_check` — `CHECK (char_length(name) >= 1 AND char_length(name) <= 60)`
- `favorite_collections_pkey` — `PRIMARY KEY (profile_id, id)`
- `favorite_collections_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `CREATE UNIQUE INDEX favorite_collections_name_idx ON ajerni_internal.favorite_collections USING btree (profile_id, lower(name))`

## ajerni_internal.identity_cases

Synthetic identity scenario and human decision. See the [verification model](verification-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `actor_id` | `uuid` | No | — | FK, UK | Account / operational |
| `scenario` | `text` | No | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `clock_timestamp()` | — | Account / operational |
| `decision` | `text` | Yes | — | — | Account / operational |
| `reviewer_id` | `uuid` | Yes | — | FK | Account / operational |
| `reviewed_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `identity_cases_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `identity_cases_actor_id_key` — `UNIQUE (actor_id)`
- `identity_cases_check` — `CHECK (reviewer_id <> actor_id)`
- `identity_cases_check1` — `CHECK (decision IS NULL AND reviewer_id IS NULL AND reviewed_at IS NULL OR decision IS NOT NULL AND reviewer_id IS NOT NULL AND reviewed_at IS NOT NULL)`
- `identity_cases_decision_check` — `CHECK (decision = ANY (ARRAY['demo_approved'::text, 'demo_declined'::text]))`
- `identity_cases_pkey` — `PRIMARY KEY (id)`
- `identity_cases_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `identity_cases_scenario_check` — `CHECK (scenario = ANY (ARRAY['sample_match'::text, 'sample_incomplete'::text]))`

## ajerni_internal.identity_reviewers

Assigned simulation reviewers for identity requests. See the [verification model](verification-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |

**Constraints, indexes and application triggers**

- `identity_reviewers_pkey` — `PRIMARY KEY (profile_id)`
- `identity_reviewers_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`

## ajerni_internal.inbox_devices

Private opt-in registration and coalesced alert lease per installation. See the [notifications model](notifications-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `installation_id` | `uuid` | No | — | PK | Account / operational |
| `profile_id` | `uuid` | No | — | FK | Account / operational |
| `token` | `text` | No | — | UK | Account / operational |
| `platform` | `text` | No | — | — | Account / operational |
| `due_at` | `timestamp with time zone` | Yes | — | — | Account / operational |
| `lease` | `uuid` | Yes | — | — | Account / operational |
| `attempts` | `integer` | No | `0` | — | Account / operational |

**Constraints, indexes and application triggers**

- `inbox_devices_pkey` — `PRIMARY KEY (installation_id)`
- `inbox_devices_platform_check` — `CHECK (platform = ANY (ARRAY['android'::text, 'ios'::text]))`
- `inbox_devices_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `inbox_devices_token_check` — `CHECK (length(token) >= 20 AND length(token) <= 2048 AND token ~ '^[A-Za-z0-9_:.=-]+$'::text)`
- `inbox_devices_token_key` — `UNIQUE (token)`
- `CREATE INDEX inbox_devices_due ON ajerni_internal.inbox_devices USING btree (due_at) WHERE (due_at IS NOT NULL)`
- `CREATE INDEX inbox_devices_owner ON ajerni_internal.inbox_devices USING btree (profile_id)`

## public.inspection_evidence_uploads

Scoped private upload metadata and expiration. See the [inspections model](inspections-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `inspection_id` | `uuid` | No | — | FK | Account / operational |
| `uploader_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `slot` | `smallint` | No | — | — | Account / operational |
| `content_type` | `text` | No | — | — | Account / operational |
| `object_path` | `text` | Yes | `Generated ((((inspection_id)::text &#124;&#124; '/'::text) &#124;&#124; (id)::text) &#124;&#124; CASE WHEN (content_type = 'image/jpeg'::text) THEN '.jpg'::text ELSE '.png'::text END)` | UK | Restricted |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `expires_at` | `timestamp with time zone` | No | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `inspection_evidence_uploads_check` — `CHECK (expires_at > created_at)`
- `inspection_evidence_uploads_content_type_check` — `CHECK (content_type = ANY (ARRAY['image/jpeg'::text, 'image/png'::text]))`
- `inspection_evidence_uploads_inspection_id_fkey` — `FOREIGN KEY (inspection_id) REFERENCES public.inspections(id) ON DELETE RESTRICT`
- `inspection_evidence_uploads_inspection_id_slot_key` — `UNIQUE (inspection_id, slot)`
- `inspection_evidence_uploads_object_path_key` — `UNIQUE (object_path)`
- `inspection_evidence_uploads_pkey` — `PRIMARY KEY (id)`
- `inspection_evidence_uploads_slot_check` — `CHECK (slot >= 1 AND slot <= 8)`
- `inspection_evidence_uploads_uploader_id_fkey` — `FOREIGN KEY (uploader_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `inspection_evidence_uploads_uploader_id_request_id_key` — `UNIQUE (uploader_id, request_id)`

## public.inspection_findings

Ordered observations for rooms and items. See the [inspections model](inspections-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `inspection_id` | `uuid` | No | — | PK, FK | Account / operational |
| `position` | `smallint` | No | — | PK | Account / operational |
| `room` | `text` | No | — | — | Account / operational |
| `item` | `text` | No | — | — | Account / operational |
| `condition` | `text` | No | — | — | Account / operational |
| `note` | `text` | Yes | — | — | Restricted |

**Constraints, indexes and application triggers**

- `inspection_findings_condition_check` — `CHECK (condition = ANY (ARRAY['good'::text, 'wear'::text, 'damage'::text, 'not_checked'::text]))`
- `inspection_findings_inspection_id_fkey` — `FOREIGN KEY (inspection_id) REFERENCES public.inspections(id) ON DELETE RESTRICT`
- `inspection_findings_item_check` — `CHECK (length(item) <= 120 AND item ~ '[^[:space:]]'::text)`
- `inspection_findings_note_check` — `CHECK (note IS NULL OR length(note) <= 1000)`
- `inspection_findings_pkey` — `PRIMARY KEY (inspection_id, "position")`
- `inspection_findings_position_check` — `CHECK ("position" >= 1 AND "position" <= 50)`
- `inspection_findings_room_check` — `CHECK (length(room) <= 80 AND room ~ '[^[:space:]]'::text)`

## ajerni_internal.inspection_photo_results

Processing result and private photo derivative. See the [inspections model](inspections-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `upload_id` | `uuid` | No | — | PK, FK | Account / operational |
| `state` | `text` | No | — | — | Account / operational |
| `webp` | `bytea` | Yes | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `inspection_photo_results_check` — `CHECK ((state = 'processed'::text) = (webp IS NOT NULL))`
- `inspection_photo_results_pkey` — `PRIMARY KEY (upload_id)`
- `inspection_photo_results_state_check` — `CHECK (state = ANY (ARRAY['processed'::text, 'rejected'::text, 'expired'::text]))`
- `inspection_photo_results_upload_id_fkey` — `FOREIGN KEY (upload_id) REFERENCES public.inspection_evidence_uploads(id) ON DELETE CASCADE`
- `inspection_photo_results_webp_check` — `CHECK (webp IS NULL OR octet_length(webp) >= 12 AND octet_length(webp) <= 524288)`

## ajerni_internal.inspection_reviews

Counterpart acknowledgement or dispute. See the [inspections model](inspections-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `inspection_id` | `uuid` | No | — | PK, FK | Account / operational |
| `reviewer_id` | `uuid` | No | — | FK | Account / operational |
| `decision` | `text` | No | — | — | Account / operational |
| `note` | `text` | Yes | — | — | Restricted |
| `recorded_at` | `timestamp with time zone` | No | `statement_timestamp()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `inspection_reviews_check` — `CHECK (decision <> 'disagreed'::text OR note IS NOT NULL)`
- `inspection_reviews_decision_check` — `CHECK (decision = ANY (ARRAY['acknowledged'::text, 'disagreed'::text]))`
- `inspection_reviews_inspection_id_fkey` — `FOREIGN KEY (inspection_id) REFERENCES public.inspections(id) ON DELETE RESTRICT`
- `inspection_reviews_note_check` — `CHECK (note IS NULL OR char_length(note) >= 1 AND char_length(note) <= 1000)`
- `inspection_reviews_pkey` — `PRIMARY KEY (inspection_id)`
- `inspection_reviews_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`

## public.inspections

Inspection event, summary and agreement association. See the [inspections model](inspections-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, contract_id, inspector_id, type, inspection_date, summary_notes).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `extensions.uuid_generate_v4()` | PK | Account / operational |
| `contract_id` | `uuid` | No | — | FK | Account / operational |
| `inspector_id` | `uuid` | No | — | FK | Account / operational |
| `type` | `public.inspection_type` | No | — | — | Account / operational |
| `inspection_date` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `defects_detected` | `jsonb` | No | `'[]'::jsonb` | — | Account / operational |
| `photos` | `jsonb` | No | `'[]'::jsonb` | — | Restricted |
| `summary_notes` | `text` | Yes | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `request_id` | `uuid` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `inspections_author_request_key` — `UNIQUE (inspector_id, request_id)`
- `inspections_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE CASCADE`
- `inspections_inspector_id_fkey` — `FOREIGN KEY (inspector_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `inspections_pkey` — `PRIMARY KEY (id)`
- `CREATE INDEX inspections_contract_page_idx ON public.inspections USING btree (contract_id, id) WHERE (request_id IS NOT NULL)`

## ajerni_internal.lease_expiry_deliveries

Deduplication by contract and lease end date. See the [notifications model](notifications-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `contract_id` | `uuid` | No | — | PK, FK | Account / operational |
| `end_date` | `date` | No | — | PK | Account / operational |

**Constraints, indexes and application triggers**

- `lease_expiry_deliveries_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE CASCADE`
- `lease_expiry_deliveries_pkey` — `PRIMARY KEY (contract_id, end_date)`

## ajerni_internal.lease_renewal_requests

Proposed fixed terms and counterpart response. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `contract_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `proposer_id` | `uuid` | No | — | FK | Account / operational |
| `base_end_date` | `date` | No | — | — | Account / operational |
| `starts_on` | `date` | No | — | — | Account / operational |
| `ends_on` | `date` | No | — | — | Account / operational |
| `monthly_rent` | `numeric` | No | — | — | Financial |
| `created_at` | `timestamp with time zone` | No | `clock_timestamp()` | — | Account / operational |
| `decision` | `text` | Yes | — | — | Account / operational |
| `responded_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER notify_lease_renewal_change AFTER INSERT OR UPDATE OF decision ON ajerni_internal.lease_renewal_requests FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_renewal_change()`
- `lease_renewal_rent_fils` — `CHECK (monthly_rent < '10000000000'::bigint::numeric AND scale(monthly_rent) <= 3)`
- `lease_renewal_requests_check` — `CHECK (starts_on > base_end_date)`
- `lease_renewal_requests_check1` — `CHECK (ends_on > starts_on)`
- `lease_renewal_requests_check2` — `CHECK ((decision IS NULL) = (responded_at IS NULL))`
- `lease_renewal_requests_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE CASCADE`
- `lease_renewal_requests_contract_id_proposer_id_request_id_key` — `UNIQUE (contract_id, proposer_id, request_id)`
- `lease_renewal_requests_decision_check` — `CHECK (decision = ANY (ARRAY['agreed'::text, 'declined'::text]))`
- `lease_renewal_requests_monthly_rent_check` — `CHECK (monthly_rent > 0::numeric)`
- `lease_renewal_requests_pkey` — `PRIMARY KEY (id)`
- `lease_renewal_requests_proposer_id_fkey` — `FOREIGN KEY (proposer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `CREATE UNIQUE INDEX lease_renewal_one_open_per_date ON ajerni_internal.lease_renewal_requests USING btree (contract_id, base_end_date) WHERE (decision IS DISTINCT FROM 'declined'::text)`

## public.listing_conversations

Owner and inquirer thread scoped to a listing. See the [communication model](communication-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `property_id` | `uuid` | No | — | FK | Account / operational |
| `inquirer_id` | `uuid` | No | — | FK | Account / operational |
| `owner_id` | `uuid` | No | — | FK | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_conversations_check` — `CHECK (inquirer_id <> owner_id)`
- `listing_conversations_inquirer_id_fkey` — `FOREIGN KEY (inquirer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `listing_conversations_owner_id_fkey` — `FOREIGN KEY (owner_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `listing_conversations_pkey` — `PRIMARY KEY (id)`
- `listing_conversations_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE RESTRICT`
- `listing_conversations_property_id_inquirer_id_owner_id_key` — `UNIQUE (property_id, inquirer_id, owner_id)`
- `CREATE INDEX listing_conversations_inquirer_idx ON public.listing_conversations USING btree (inquirer_id, id)`
- `CREATE INDEX listing_conversations_owner_idx ON public.listing_conversations USING btree (owner_id, id)`

## ajerni_internal.listing_discovery

Optional coarse map pin and structured discovery filters. See the [listings model](listings-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `property_id` | `uuid` | No | — | PK, FK | Account / operational |
| `neighborhood` | `text` | Yes | — | — | Account / operational |
| `amenities` | `text[]` | No | `'{}'::text[]` | — | Account / operational |
| `latitude_e2` | `integer` | Yes | — | — | Account / operational |
| `longitude_e2` | `integer` | Yes | — | — | Account / operational |
| `bedrooms` | `smallint` | Yes | — | — | Account / operational |
| `bathrooms` | `smallint` | Yes | — | — | Account / operational |
| `area_sqm` | `integer` | Yes | — | — | Account / operational |
| `property_type` | `text` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_discovery_amenities_check` — `CHECK (cardinality(amenities) <= 5 AND array_position(amenities, NULL::text) IS NULL AND amenities <@ ARRAY['parking'::text, 'elevator'::text, 'furnished'::text, 'balcony'::text, 'air_conditioning'::text])`
- `listing_discovery_area_sqm_check` — `CHECK (area_sqm IS NULL OR area_sqm >= 10 AND area_sqm <= 10000)`
- `listing_discovery_bathrooms_check` — `CHECK (bathrooms IS NULL OR bathrooms >= 0 AND bathrooms <= 20)`
- `listing_discovery_bedrooms_check` — `CHECK (bedrooms IS NULL OR bedrooms >= 0 AND bedrooms <= 20)`
- `listing_discovery_check` — `CHECK (latitude_e2 IS NULL AND longitude_e2 IS NULL OR latitude_e2 IS NOT NULL AND longitude_e2 IS NOT NULL AND latitude_e2 >= 2900 AND latitude_e2 <= 3360 AND longitude_e2 >= 3480 AND longitude_e2 <= 3960 AND (latitude_e2 % 2) = 0 AND (longitude_e2 % 2) = 0)`
- `listing_discovery_neighborhood_check` — `CHECK (char_length(neighborhood) >= 1 AND char_length(neighborhood) <= 80)`
- `listing_discovery_pkey` — `PRIMARY KEY (property_id)`
- `listing_discovery_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE CASCADE`
- `listing_discovery_property_type_check` — `CHECK (property_type IS NULL OR (property_type = ANY (ARRAY['apartment'::text, 'studio'::text, 'villa'::text, 'house'::text, 'duplex'::text, 'penthouse'::text, 'office'::text, 'commercial'::text])))`
- `CREATE INDEX listing_discovery_amenities_idx ON ajerni_internal.listing_discovery USING gin (amenities)`
- `CREATE INDEX listing_discovery_area_sqm_idx ON ajerni_internal.listing_discovery USING btree (area_sqm) WHERE (area_sqm IS NOT NULL)`
- `CREATE INDEX listing_discovery_bathrooms_idx ON ajerni_internal.listing_discovery USING btree (bathrooms) WHERE (bathrooms IS NOT NULL)`
- `CREATE INDEX listing_discovery_bedrooms_idx ON ajerni_internal.listing_discovery USING btree (bedrooms) WHERE (bedrooms IS NOT NULL)`
- `CREATE INDEX listing_discovery_neighborhood_idx ON ajerni_internal.listing_discovery USING btree (lower(neighborhood))`
- `CREATE INDEX listing_discovery_neighborhood_key_idx ON ajerni_internal.listing_discovery USING btree (ajerni_internal.discovery_neighborhood_key(neighborhood))`
- `CREATE INDEX listing_discovery_property_type_idx ON ajerni_internal.listing_discovery USING btree (property_type) WHERE (property_type IS NOT NULL)`
- `CREATE INDEX listing_discovery_public_pin_idx ON ajerni_internal.listing_discovery USING btree (latitude_e2, longitude_e2) WHERE (latitude_e2 IS NOT NULL)`

## public.listing_messages

Ordered conversation messages with request replay keys. See the [communication model](communication-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, conversation_id, sender_id, message_no, message_cursor, body, created_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `conversation_id` | `uuid` | No | — | FK | Account / operational |
| `sender_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `message_no` | `bigint` | No | Identity always | — | Account / operational |
| `message_cursor` | `text` | Yes | `Generated (message_no)::text` | — | Account / operational |
| `body` | `text` | No | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER inbox_listing_message AFTER INSERT ON public.listing_messages FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_listing_message()`
- `listing_messages_body_check` — `CHECK (length(body) <= 4000 AND body ~ '[^[:space:]]'::text)`
- `listing_messages_conversation_id_fkey` — `FOREIGN KEY (conversation_id) REFERENCES public.listing_conversations(id) ON DELETE RESTRICT`
- `listing_messages_pkey` — `PRIMARY KEY (id)`
- `listing_messages_sender_id_fkey` — `FOREIGN KEY (sender_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `listing_messages_sender_id_request_id_key` — `UNIQUE (sender_id, request_id)`
- `CREATE INDEX listing_messages_conversation_order_idx ON public.listing_messages USING btree (conversation_id, message_no DESC)`
- `CREATE INDEX listing_messages_sender_created_idx ON public.listing_messages USING btree (sender_id, created_at DESC)`

## public.listing_photo_uploads

Owner upload reservations and quarantine expiry. See the [listings model](listings-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `property_id` | `uuid` | No | — | FK | Account / operational |
| `owner_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `slot` | `smallint` | No | — | — | Account / operational |
| `content_type` | `text` | No | — | — | Account / operational |
| `object_path` | `text` | Yes | `Generated ((((property_id)::text &#124;&#124; '/'::text) &#124;&#124; (id)::text) &#124;&#124; CASE WHEN (content_type = 'image/jpeg'::text) THEN '.jpg'::text ELSE '.png'::text END)` | UK | Restricted |
| `expires_at` | `timestamp with time zone` | No | — | — | Account / operational |
| `closed_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_photo_uploads_content_type_check` — `CHECK (content_type = ANY (ARRAY['image/jpeg'::text, 'image/png'::text]))`
- `listing_photo_uploads_object_path_key` — `UNIQUE (object_path)`
- `listing_photo_uploads_owner_id_fkey` — `FOREIGN KEY (owner_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `listing_photo_uploads_owner_id_request_id_key` — `UNIQUE (owner_id, request_id)`
- `listing_photo_uploads_pkey` — `PRIMARY KEY (id)`
- `listing_photo_uploads_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE RESTRICT`
- `listing_photo_uploads_property_id_slot_key` — `UNIQUE (property_id, slot)`
- `listing_photo_uploads_slot_check` — `CHECK (slot >= 1 AND slot <= 8)`

## ajerni_internal.listing_photos

Ordered, processed gallery derivatives. See the [listings model](listings-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | — | PK, FK | Account / operational |
| `property_id` | `uuid` | No | — | FK | Account / operational |
| `position` | `smallint` | No | — | — | Account / operational |
| `caption` | `text` | No | `''::text` | — | Account / operational |
| `image_bytes` | `bytea` | No | — | — | Restricted |
| `content_sha256` | `bytea` | Yes | `Generated sha256(image_bytes)` | — | Restricted |

**Constraints, indexes and application triggers**

- `listing_photos_caption_check` — `CHECK (char_length(caption) <= 140)`
- `listing_photos_id_fkey` — `FOREIGN KEY (id) REFERENCES public.listing_photo_uploads(id) ON DELETE RESTRICT`
- `listing_photos_image_bytes_check` — `CHECK (octet_length(image_bytes) >= 12 AND octet_length(image_bytes) <= 524288 AND SUBSTRING(image_bytes FROM 1 FOR 4) = decode('52494646'::text, 'hex'::text) AND SUBSTRING(image_bytes FROM 9 FOR 4) = decode('57454250'::text, 'hex'::text))`
- `listing_photos_pkey` — `PRIMARY KEY (id)`
- `listing_photos_position_check` — `CHECK ("position" >= 1 AND "position" <= 8)`
- `listing_photos_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE RESTRICT`
- `listing_photos_property_id_position_key` — `UNIQUE (property_id, "position") DEFERRABLE INITIALLY DEFERRED`

## ajerni_internal.listing_report_appeal_decisions

Private resolution of an appeal. See the [moderation model](moderation-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `report_id` | `uuid` | No | — | PK, FK | Account / operational |
| `reviewer_id` | `uuid` | No | — | FK | Account / operational |
| `decision` | `text` | No | — | — | Account / operational |
| `rationale` | `text` | No | — | — | Restricted |
| `decided_at` | `timestamp with time zone` | No | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_report_appeal_decisions_decision_check` — `CHECK (decision = ANY (ARRAY['dismissal_confirmed'::text, 'escalated'::text]))`
- `listing_report_appeal_decisions_pkey` — `PRIMARY KEY (report_id)`
- `listing_report_appeal_decisions_rationale_check` — `CHECK (char_length(rationale) >= 1 AND char_length(rationale) <= 500)`
- `listing_report_appeal_decisions_report_id_fkey` — `FOREIGN KEY (report_id) REFERENCES public.listing_report_appeals(report_id) ON DELETE RESTRICT`
- `listing_report_appeal_decisions_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES ajerni_internal.listing_report_reviewers(profile_id) ON DELETE RESTRICT`

## public.listing_report_appeals

Reporter challenge to a moderation decision. See the [moderation model](moderation-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (report_id, status, created_at, updated_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `report_id` | `uuid` | No | — | PK, FK | Account / operational |
| `grounds` | `text` | No | — | — | Restricted |
| `status` | `text` | No | `'submitted'::text` | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_report_appeals_grounds_check` — `CHECK (char_length(grounds) >= 1 AND char_length(grounds) <= 1000)`
- `listing_report_appeals_pkey` — `PRIMARY KEY (report_id)`
- `listing_report_appeals_report_id_fkey` — `FOREIGN KEY (report_id) REFERENCES public.listing_reports(id) ON DELETE RESTRICT`
- `listing_report_appeals_status_check` — `CHECK (status = ANY (ARRAY['submitted'::text, 'dismissal_confirmed'::text, 'escalated'::text]))`
- `CREATE INDEX listing_report_appeals_status_idx ON public.listing_report_appeals USING btree (status, report_id)`

## ajerni_internal.listing_report_decisions

Private reviewer action and rationale. See the [moderation model](moderation-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `report_id` | `uuid` | No | — | PK, FK | Account / operational |
| `reviewer_id` | `uuid` | No | — | FK | Account / operational |
| `decision` | `text` | No | — | — | Account / operational |
| `rationale` | `text` | No | — | — | Restricted |
| `decided_at` | `timestamp with time zone` | No | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_report_decisions_decision_check` — `CHECK (decision = ANY (ARRAY['dismissed'::text, 'escalated'::text]))`
- `listing_report_decisions_pkey` — `PRIMARY KEY (report_id)`
- `listing_report_decisions_rationale_check` — `CHECK (char_length(rationale) >= 1 AND char_length(rationale) <= 500)`
- `listing_report_decisions_report_id_fkey` — `FOREIGN KEY (report_id) REFERENCES public.listing_reports(id) ON DELETE RESTRICT`
- `listing_report_decisions_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES ajerni_internal.listing_report_reviewers(profile_id) ON DELETE RESTRICT`

## ajerni_internal.listing_report_reviewers

Explicit moderation assignments and revocation. See the [moderation model](moderation-erd.mmd). RLS disabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `granted_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `revoked_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_report_reviewers_pkey` — `PRIMARY KEY (profile_id)`
- `listing_report_reviewers_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`

## public.listing_reports

Reporter-submitted listing concerns and receipt status. See the [moderation model](moderation-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, property_id, reason, status, created_at, updated_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `property_id` | `uuid` | No | — | FK | Account / operational |
| `reporter_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `reason` | `text` | No | — | — | Account / operational |
| `details` | `text` | Yes | — | — | Restricted |
| `status` | `text` | No | `'submitted'::text` | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `listing_reports_details_check` — `CHECK (char_length(details) <= 1000)`
- `listing_reports_pkey` — `PRIMARY KEY (id)`
- `listing_reports_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE RESTRICT`
- `listing_reports_reason_check` — `CHECK (reason = ANY (ARRAY['suspected_fraud'::text, 'misleading_information'::text, 'inappropriate_content'::text, 'other'::text]))`
- `listing_reports_reporter_id_fkey` — `FOREIGN KEY (reporter_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `listing_reports_reporter_id_request_id_key` — `UNIQUE (reporter_id, request_id)`
- `listing_reports_status_check` — `CHECK (status = ANY (ARRAY['submitted'::text, 'dismissed'::text, 'escalated'::text]))`
- `CREATE INDEX listing_reports_reporter_idx ON public.listing_reports USING btree (reporter_id, id)`
- `CREATE INDEX listing_reports_status_idx ON public.listing_reports USING btree (status, id)`

## ajerni_internal.maintenance_assignments

Coordinator assignments and expected prior assignment. See the [maintenance model](maintenance-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `maintenance_id` | `uuid` | No | — | FK | Account / operational |
| `actor_id` | `uuid` | No | — | FK | Account / operational |
| `request_key` | `uuid` | No | — | — | Account / operational |
| `expected_id` | `uuid` | Yes | — | — | Account / operational |
| `sequence` | `integer` | No | — | — | Account / operational |
| `coordinator` | `text` | Yes | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `statement_timestamp()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `maintenance_assignments_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `maintenance_assignments_actor_id_request_key_key` — `UNIQUE (actor_id, request_key)`
- `maintenance_assignments_coordinator_check` — `CHECK (coordinator = ANY (ARRAY['lessor'::text, 'tenant'::text]))`
- `maintenance_assignments_maintenance_id_fkey` — `FOREIGN KEY (maintenance_id) REFERENCES public.maintenance_requests(id) ON DELETE CASCADE`
- `maintenance_assignments_maintenance_id_sequence_key` — `UNIQUE (maintenance_id, sequence)`
- `maintenance_assignments_pkey` — `PRIMARY KEY (id)`
- `maintenance_assignments_sequence_check` — `CHECK (sequence > 0)`

## public.maintenance_events

Ordered state changes and scheduling notes. See the [maintenance model](maintenance-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, maintenance_id, actor_id, sequence, status, note, scheduled_for, created_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `maintenance_id` | `uuid` | No | — | FK | Account / operational |
| `actor_id` | `uuid` | No | — | FK | Account / operational |
| `request_key` | `uuid` | No | — | — | Account / operational |
| `sequence` | `smallint` | No | — | — | Account / operational |
| `status` | `text` | No | — | — | Account / operational |
| `note` | `text` | Yes | — | — | Restricted |
| `scheduled_for` | `timestamp with time zone` | Yes | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER maintenance_event_inbox AFTER INSERT ON public.maintenance_events FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_maintenance_event()`
- `maintenance_events_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `maintenance_events_actor_id_request_key_key` — `UNIQUE (actor_id, request_key)`
- `maintenance_events_maintenance_id_fkey` — `FOREIGN KEY (maintenance_id) REFERENCES public.maintenance_requests(id) ON DELETE RESTRICT`
- `maintenance_events_maintenance_id_sequence_key` — `UNIQUE (maintenance_id, sequence)`
- `maintenance_events_note_check` — `CHECK (char_length(note) <= 1000)`
- `maintenance_events_pkey` — `PRIMARY KEY (id)`
- `maintenance_events_sequence_check` — `CHECK (sequence >= 1 AND sequence <= 4)`
- `maintenance_events_status_check` — `CHECK (status = ANY (ARRAY['submitted'::text, 'acknowledged'::text, 'scheduled'::text, 'completed'::text]))`

## ajerni_internal.maintenance_photos

Private processed evidence for repair requests. See the [maintenance model](maintenance-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `maintenance_id` | `uuid` | No | — | FK | Account / operational |
| `actor_id` | `uuid` | No | — | FK | Account / operational |
| `request_key` | `uuid` | No | — | — | Account / operational |
| `source_sha256` | `bytea` | No | — | — | Account / operational |
| `position` | `integer` | No | — | — | Account / operational |
| `webp` | `bytea` | No | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `statement_timestamp()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `maintenance_photos_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `maintenance_photos_actor_id_request_key_key` — `UNIQUE (actor_id, request_key)`
- `maintenance_photos_maintenance_id_fkey` — `FOREIGN KEY (maintenance_id) REFERENCES public.maintenance_requests(id) ON DELETE CASCADE`
- `maintenance_photos_maintenance_id_position_key` — `UNIQUE (maintenance_id, "position")`
- `maintenance_photos_pkey` — `PRIMARY KEY (id)`
- `maintenance_photos_position_check` — `CHECK ("position" >= 1 AND "position" <= 8)`
- `maintenance_photos_source_sha256_check` — `CHECK (octet_length(source_sha256) = 32)`
- `maintenance_photos_webp_check` — `CHECK (octet_length(webp) >= 12 AND octet_length(webp) <= 524288)`

## public.maintenance_requests

Participant repair tickets and current schedule. See the [maintenance model](maintenance-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `contract_id` | `uuid` | No | — | FK | Account / operational |
| `reported_by` | `uuid` | No | — | FK | Account / operational |
| `title` | `text` | No | — | — | Account / operational |
| `description` | `text` | No | — | — | Account / operational |
| `priority` | `text` | No | — | — | Account / operational |
| `status` | `text` | No | `'submitted'::text` | — | Account / operational |
| `scheduled_for` | `timestamp with time zone` | Yes | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `maintenance_requests_check` — `CHECK ((status = ANY (ARRAY['scheduled'::text, 'completed'::text])) = (scheduled_for IS NOT NULL))`
- `maintenance_requests_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE RESTRICT`
- `maintenance_requests_description_check` — `CHECK (char_length(description) >= 1 AND char_length(description) <= 2000)`
- `maintenance_requests_pkey` — `PRIMARY KEY (id)`
- `maintenance_requests_priority_check` — `CHECK (priority = ANY (ARRAY['routine'::text, 'urgent'::text]))`
- `maintenance_requests_reported_by_fkey` — `FOREIGN KEY (reported_by) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `maintenance_requests_status_check` — `CHECK (status = ANY (ARRAY['submitted'::text, 'acknowledged'::text, 'scheduled'::text, 'completed'::text]))`
- `maintenance_requests_title_check` — `CHECK (char_length(title) >= 1 AND char_length(title) <= 120)`
- `CREATE INDEX maintenance_requests_contract_idx ON public.maintenance_requests USING btree (contract_id, id)`

## ajerni_internal.market_snapshots

Private aggregate market references and model coefficients. See the [listings model](listings-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `revision` | `text` | No | — | PK | Account / operational |
| `document` | `jsonb` | No | — | — | Account / operational |
| `active` | `boolean` | No | `false` | — | Account / operational |
| `imported_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `market_snapshots_document_check` — `CHECK (jsonb_typeof(document) = 'object'::text AND document @> '{"schema": 1}'::jsonb AND NOT jsonb_typeof(document -> 'models'::text) IS DISTINCT FROM 'object'::text AND octet_length(document::text) < 500000)`
- `market_snapshots_pkey` — `PRIMARY KEY (revision)`
- `market_snapshots_revision_check` — `CHECK (revision ~ '^[a-f0-9]{64}$'::text)`
- `CREATE UNIQUE INDEX market_one_active ON ajerni_internal.market_snapshots USING btree (active) WHERE active`

## ajerni_internal.notification_preferences

Account-level choices for eligible reminders and alerts. See the [notifications model](notifications-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `viewing_reminders` | `boolean` | No | — | — | Account / operational |
| `saved_search_alerts` | `boolean` | No | — | — | Account / operational |
| `payment_due_reminders` | `boolean` | No | `true` | — | Account / operational |

**Constraints, indexes and application triggers**

- `notification_preferences_pkey` — `PRIMARY KEY (profile_id)`
- `notification_preferences_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`

## public.notifications

Private inbox records with event deduplication. See the [notifications model](notifications-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, notification_no, notification_cursor, kind, resource_id, created_at, read_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `notification_no` | `bigint` | No | Identity always | — | Account / operational |
| `notification_cursor` | `text` | Yes | `Generated (notification_no)::text` | — | Account / operational |
| `recipient_id` | `uuid` | No | — | FK | Account / operational |
| `event_key` | `text` | No | — | UK | Account / operational |
| `kind` | `text` | No | — | — | Account / operational |
| `resource_id` | `uuid` | No | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `read_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER inbox_optional_delivery BEFORE INSERT ON public.notifications FOR EACH ROW WHEN (new.kind = ANY (ARRAY['viewing_reminder'::text, 'saved_search_match'::text, 'payment_due_reminder'::text])) EXECUTE FUNCTION ajerni_internal.apply_notification_preferences()`
- `CREATE TRIGGER queue_inbox_alert AFTER INSERT ON public.notifications FOR EACH ROW EXECUTE FUNCTION ajerni_internal.queue_inbox_alert()`
- `notifications_event_key_key` — `UNIQUE (event_key)`
- `notifications_kind_check` — `CHECK (kind = ANY (ARRAY['offer_received'::text, 'offer_countered'::text, 'offer_accepted'::text, 'offer_rejected'::text, 'offer_withdrawn'::text, 'message_received'::text, 'viewing_requested'::text, 'viewing_confirmed'::text, 'viewing_declined'::text, 'viewing_cancelled'::text, 'viewing_reminder'::text, 'contract_version_reviewed'::text, 'maintenance_requested'::text, 'maintenance_acknowledged'::text, 'maintenance_scheduled'::text, 'maintenance_completed'::text, 'saved_search_match'::text, 'lease_expiry_reminder'::text, 'demo_tenancy_active'::text, 'demo_renewal_draft'::text, 'renewal_proposed'::text, 'renewal_responded'::text, 'payment_due_reminder'::text]))`
- `notifications_pkey` — `PRIMARY KEY (id)`
- `notifications_recipient_id_fkey` — `FOREIGN KEY (recipient_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `CREATE INDEX notifications_inbox_idx ON public.notifications USING btree (recipient_id, notification_no DESC)`
- `CREATE INDEX notifications_unread_idx ON public.notifications USING btree (recipient_id, notification_no DESC) WHERE (read_at IS NULL)`

## public.offer_events

Command results for retry-safe negotiations. See the [offers model](offers-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `actor_id` | `uuid` | No | — | PK, FK | Account / operational |
| `request_id` | `uuid` | No | — | PK | Account / operational |
| `offer_id` | `uuid` | No | — | FK | Account / operational |
| `intent` | `jsonb` | No | — | — | Account / operational |
| `result` | `jsonb` | No | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER inbox_offer_event AFTER INSERT ON public.offer_events FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_offer_event()`
- `offer_events_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `offer_events_offer_id_fkey` — `FOREIGN KEY (offer_id) REFERENCES public.rental_offers(id) ON DELETE RESTRICT`
- `offer_events_pkey` — `PRIMARY KEY (actor_id, request_id)`
- `CREATE INDEX offer_events_offer_idx ON public.offer_events USING btree (offer_id, created_at)`

## public.offer_revisions

Historical term proposals by revision. See the [offers model](offers-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `offer_id` | `uuid` | No | — | PK, FK | Account / operational |
| `revision` | `integer` | No | — | PK | Account / operational |
| `proposer_id` | `uuid` | No | — | FK | Account / operational |
| `monthly_rent` | `numeric` | No | — | — | Financial |
| `starts_on` | `date` | No | — | — | Account / operational |
| `ends_on` | `date` | Yes | — | — | Account / operational |
| `notes` | `text` | Yes | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `offer_revision_note_length` — `CHECK (length(notes) <= 2000) NOT VALID`
- `offer_revisions_check` — `CHECK (ends_on > starts_on)`
- `offer_revisions_monthly_rent_check` — `CHECK (monthly_rent > 0::numeric)`
- `offer_revisions_offer_id_fkey` — `FOREIGN KEY (offer_id) REFERENCES public.rental_offers(id) ON DELETE RESTRICT`
- `offer_revisions_pkey` — `PRIMARY KEY (offer_id, revision)`
- `offer_revisions_proposer_id_fkey` — `FOREIGN KEY (proposer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `offer_revisions_rent_fils` — `CHECK (monthly_rent < '10000000000'::bigint::numeric AND scale(monthly_rent) <= 3)`
- `offer_revisions_revision_check` — `CHECK (revision > 0)`

## ajerni_internal.ownership_cases

Owner-submitted simulation and decision per listing. See the [verification model](verification-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `listing_id` | `uuid` | No | — | FK | Account / operational |
| `applicant_id` | `uuid` | No | — | FK | Account / operational |
| `scenario` | `text` | No | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `clock_timestamp()` | — | Account / operational |
| `decision` | `text` | Yes | — | — | Account / operational |
| `reviewer_id` | `uuid` | Yes | — | FK | Account / operational |
| `reviewed_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `ownership_cases_applicant_id_fkey` — `FOREIGN KEY (applicant_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `ownership_cases_check` — `CHECK (reviewer_id <> applicant_id)`
- `ownership_cases_check1` — `CHECK (decision IS DISTINCT FROM 'demo_approved'::text OR scenario = 'sample_match'::text)`
- `ownership_cases_check2` — `CHECK (decision IS NULL AND reviewer_id IS NULL AND reviewed_at IS NULL OR decision IS NOT NULL AND reviewer_id IS NOT NULL AND reviewed_at IS NOT NULL)`
- `ownership_cases_decision_check` — `CHECK (decision = ANY (ARRAY['demo_approved'::text, 'demo_declined'::text]))`
- `ownership_cases_listing_id_applicant_id_key` — `UNIQUE (listing_id, applicant_id)`
- `ownership_cases_listing_id_fkey` — `FOREIGN KEY (listing_id) REFERENCES public.properties(id) ON DELETE CASCADE`
- `ownership_cases_pkey` — `PRIMARY KEY (id)`
- `ownership_cases_reviewer_id_fkey` — `FOREIGN KEY (reviewer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `ownership_cases_scenario_check` — `CHECK (scenario = ANY (ARRAY['sample_match'::text, 'sample_incomplete'::text]))`

## ajerni_internal.ownership_reviewers

Assigned simulation reviewers for ownership requests. See the [verification model](verification-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |

**Constraints, indexes and application triggers**

- `ownership_reviewers_pkey` — `PRIMARY KEY (profile_id)`
- `ownership_reviewers_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`

## public.profiles

Identity, role and verification fields for one Auth user. See the [authentication model](authentication-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, full_name, role, avatar_url, is_verified, created_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | — | PK, FK | Account / operational |
| `full_name` | `character varying(150)` | No | — | — | Personal |
| `phone_number` | `character varying(20)` | Yes | — | UK | Personal |
| `national_id` | `character varying(50)` | Yes | — | UK | Personal |
| `role` | `public.user_role` | No | `'tenant'::public.user_role` | — | Account / operational |
| `avatar_url` | `text` | Yes | — | — | Personal |
| `is_verified` | `boolean` | No | `false` | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `contact_city` | `text` | Yes | — | — | Personal |

**Constraints, indexes and application triggers**

- `profiles_contact_city_check` — `CHECK (contact_city IS NULL OR char_length(contact_city) >= 1 AND char_length(contact_city) <= 80 AND contact_city !~ '[[:cntrl:]]'::text)`
- `profiles_id_fkey` — `FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE`
- `profiles_national_id_key` — `UNIQUE (national_id)`
- `profiles_phone_number_key` — `UNIQUE (phone_number)`
- `profiles_pkey` — `PRIMARY KEY (id)`

## public.properties

Listing details, private address, purpose and availability. See the [listings model](listings-erd.mmd). RLS enabled. Direct authenticated grants before RLS — INSERT (owner_id, title, description, listing_purpose, rental_price_monthly, sale_price, city, address_line)<br>SELECT (id, title, description, listing_purpose, status, rental_price_monthly, sale_price, city)<br>UPDATE (title, description, listing_purpose, rental_price_monthly, sale_price, city, address_line).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `extensions.uuid_generate_v4()` | PK | Account / operational |
| `owner_id` | `uuid` | No | — | FK | Account / operational |
| `title` | `character varying(200)` | No | — | — | Account / operational |
| `description` | `text` | Yes | — | — | Account / operational |
| `listing_purpose` | `public.listing_type` | No | — | — | Account / operational |
| `status` | `public.property_status` | No | `'draft'::public.property_status` | — | Account / operational |
| `rental_price_monthly` | `numeric` | Yes | — | — | Financial |
| `sale_price` | `numeric` | Yes | — | — | Financial |
| `security_deposit` | `numeric` | Yes | `0.00` | — | Financial |
| `city` | `character varying(100)` | No | — | — | Account / operational |
| `address_line` | `text` | No | — | — | Personal |
| `latitude` | `double precision` | Yes | — | — | Personal |
| `longitude` | `double precision` | Yes | — | — | Personal |
| `amenities` | `jsonb` | No | `'{}'::jsonb` | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER inbox_saved_search_match AFTER INSERT OR UPDATE OF status ON public.properties FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_saved_search_match()`
- `check_pricing_rules` — `CHECK (listing_purpose = 'rent'::public.listing_type AND rental_price_monthly IS NOT NULL OR listing_purpose = 'sale'::public.listing_type AND sale_price IS NOT NULL OR listing_purpose = 'both'::public.listing_type AND rental_price_monthly IS NOT NULL AND sale_price IS NOT NULL)`
- `properties_deposit_fils` — `CHECK (security_deposit < '10000000000'::bigint::numeric AND scale(security_deposit) <= 3)`
- `properties_g1_listing_fields` — `CHECK (length(btrim(title::text)) >= 1 AND length(btrim(title::text)) <= 200 AND length(btrim(city::text)) >= 1 AND length(btrim(city::text)) <= 100 AND length(btrim(address_line)) >= 1 AND length(btrim(address_line)) <= 500 AND (description IS NULL OR length(description) <= 4000) AND (listing_purpose = ANY (ARRAY['rent'::public.listing_type, 'both'::public.listing_type])) = (rental_price_monthly IS NOT NULL) AND (listing_purpose = ANY (ARRAY['sale'::public.listing_type, 'both'::public.listing_type])) = (sale_price IS NOT NULL)) NOT VALID`
- `properties_owner_id_fkey` — `FOREIGN KEY (owner_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `properties_pkey` — `PRIMARY KEY (id)`
- `properties_rent_fils` — `CHECK (rental_price_monthly < '10000000000'::bigint::numeric AND scale(rental_price_monthly) <= 3)`
- `properties_rental_price_monthly_check` — `CHECK (rental_price_monthly >= 0::numeric)`
- `properties_sale_fils` — `CHECK (sale_price < '1000000000000'::bigint::numeric AND scale(sale_price) <= 3)`
- `properties_sale_price_check` — `CHECK (sale_price >= 0::numeric)`
- `properties_security_deposit_check` — `CHECK (security_deposit >= 0::numeric)`
- `CREATE INDEX idx_properties_owner ON public.properties USING btree (owner_id)`
- `CREATE INDEX idx_properties_status ON public.properties USING btree (status)`
- `CREATE INDEX properties_available_city_page_idx ON public.properties USING btree (city, id) WHERE (status = 'available'::public.property_status)`
- `CREATE INDEX properties_available_rent_price_idx ON public.properties USING btree (rental_price_monthly, id) WHERE ((status = 'available'::public.property_status) AND (listing_purpose = ANY (ARRAY['rent'::public.listing_type, 'both'::public.listing_type])))`
- `CREATE INDEX properties_available_sale_price_idx ON public.properties USING btree (sale_price, id) WHERE ((status = 'available'::public.property_status) AND (listing_purpose = ANY (ARRAY['sale'::public.listing_type, 'both'::public.listing_type])))`
- `CREATE INDEX properties_owner_page_idx ON public.properties USING btree (owner_id, id)`

## public.property_favorites

Private saved listing membership. See the [listings model](listings-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `property_id` | `uuid` | No | — | PK, FK | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `property_favorites_pkey` — `PRIMARY KEY (profile_id, property_id)`
- `property_favorites_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `property_favorites_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE CASCADE`
- `CREATE INDEX property_favorites_property_idx ON public.property_favorites USING btree (property_id)`

## public.rent_charge_events

Actions against a simulated rent charge. See the [payments model](payments-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, charge_id, actor_id, action, created_at, payment_method).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `charge_id` | `uuid` | No | — | FK | Account / operational |
| `actor_id` | `uuid` | No | — | FK | Account / operational |
| `request_key` | `uuid` | No | — | — | Account / operational |
| `action` | `text` | No | — | — | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `payment_method` | `text` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `rent_charge_event_payment_method_check` — `CHECK ((payment_method = ANY (ARRAY['manual_demo'::text, 'cliq_demo'::text])) AND action = 'payment_simulated'::text OR payment_method IS NULL AND action = 'reconciled'::text)`
- `rent_charge_event_payment_method_required` — `CHECK ((action = 'payment_simulated'::text) = (payment_method IS NOT NULL))`
- `rent_charge_events_action_check` — `CHECK (action = ANY (ARRAY['payment_simulated'::text, 'reconciled'::text]))`
- `rent_charge_events_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `rent_charge_events_actor_id_request_key_key` — `UNIQUE (actor_id, request_key)`
- `rent_charge_events_charge_id_action_key` — `UNIQUE (charge_id, action)`
- `rent_charge_events_charge_id_fkey` — `FOREIGN KEY (charge_id) REFERENCES public.rent_charges(id) ON DELETE RESTRICT`
- `rent_charge_events_pkey` — `PRIMARY KEY (id)`

## public.rent_charges

Simulated monthly obligation and due date. See the [payments model](payments-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, contract_id, created_by, due_on, amount_jod, created_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `contract_id` | `uuid` | No | — | FK | Account / operational |
| `created_by` | `uuid` | No | — | FK | Account / operational |
| `request_key` | `uuid` | No | — | — | Account / operational |
| `due_on` | `date` | No | — | — | Account / operational |
| `due_month` | `date` | Yes | `Generated make_date((EXTRACT(year FROM due_on))::integer, (EXTRACT(month FROM due_on))::integer, 1)` | — | Account / operational |
| `amount_jod` | `numeric` | No | — | — | Financial |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER inbox_rent_charge_due AFTER INSERT ON public.rent_charges FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_rent_charge_due()`
- `rent_charges_amount_fils` — `CHECK (amount_jod < '10000000000'::bigint::numeric AND scale(amount_jod) <= 3)`
- `rent_charges_amount_jod_check` — `CHECK (amount_jod > 0::numeric)`
- `rent_charges_contract_id_due_month_key` — `UNIQUE (contract_id, due_month)`
- `rent_charges_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE RESTRICT`
- `rent_charges_created_by_fkey` — `FOREIGN KEY (created_by) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `rent_charges_created_by_request_key_key` — `UNIQUE (created_by, request_key)`
- `rent_charges_due_on_check` — `CHECK (isfinite(due_on))`
- `rent_charges_pkey` — `PRIMARY KEY (id)`
- `CREATE INDEX rent_charges_contract_idx ON public.rent_charges USING btree (contract_id, id)`

## public.rental_offers

Negotiation participants, current terms and accepted revision. See the [offers model](offers-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, property_id, bidder_id, status, lessor_id, current_revision, accepted_revision).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `extensions.uuid_generate_v4()` | PK, FK | Account / operational |
| `property_id` | `uuid` | No | — | FK | Account / operational |
| `bidder_id` | `uuid` | No | — | FK | Account / operational |
| `offered_price` | `numeric` | No | — | — | Financial |
| `proposed_start_date` | `date` | No | — | — | Account / operational |
| `proposed_end_date` | `date` | Yes | — | — | Account / operational |
| `status` | `public.offer_status` | No | `'pending'::public.offer_status` | — | Account / operational |
| `notes` | `text` | Yes | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `timezone('utc'::text, now())` | — | Account / operational |
| `lessor_id` | `uuid` | No | — | FK | Account / operational |
| `current_revision` | `integer` | No | `1` | FK | Financial |
| `accepted_revision` | `integer` | Yes | — | FK | Account / operational |

**Constraints, indexes and application triggers**

- `check_dates` — `CHECK (proposed_end_date IS NULL OR proposed_end_date > proposed_start_date)`
- `rental_offers_acceptance_consistent` — `CHECK ((status = 'accepted'::public.offer_status) = (accepted_revision IS NOT NULL) AND (accepted_revision IS NULL OR accepted_revision = current_revision))`
- `rental_offers_accepted_revision_fk` — `FOREIGN KEY (id, accepted_revision) REFERENCES public.offer_revisions(offer_id, revision)`
- `rental_offers_bidder_id_fkey` — `FOREIGN KEY (bidder_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `rental_offers_current_revision_check` — `CHECK (current_revision > 0)`
- `rental_offers_current_revision_fk` — `FOREIGN KEY (id, current_revision) REFERENCES public.offer_revisions(offer_id, revision) DEFERRABLE INITIALLY DEFERRED`
- `rental_offers_lessor_id_fkey` — `FOREIGN KEY (lessor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `rental_offers_offered_price_check` — `CHECK (offered_price > 0::numeric)`
- `rental_offers_pkey` — `PRIMARY KEY (id)`
- `rental_offers_price_fils` — `CHECK (offered_price < '10000000000'::bigint::numeric AND scale(offered_price) <= 3)`
- `rental_offers_property_id_fkey` — `FOREIGN KEY (property_id) REFERENCES public.properties(id) ON DELETE CASCADE`
- `CREATE INDEX idx_rental_offers_property ON public.rental_offers USING btree (property_id)`
- `CREATE INDEX rental_offers_bidder_idx ON public.rental_offers USING btree (bidder_id, id)`
- `CREATE INDEX rental_offers_lessor_idx ON public.rental_offers USING btree (lessor_id, id)`
- `CREATE INDEX rental_offers_open_property_idx ON public.rental_offers USING btree (property_id) WHERE (status = ANY (ARRAY['pending'::public.offer_status, 'countered'::public.offer_status]))`

## public.saved_searches

Saved filters and per-search alert choice. See the [listings model](listings-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `profile_id` | `uuid` | No | — | PK, FK | Account / operational |
| `id` | `uuid` | No | — | PK | Account / operational |
| `name` | `text` | No | — | — | Account / operational |
| `city` | `text` | Yes | — | — | Account / operational |
| `purpose` | `text` | Yes | — | — | Account / operational |
| `min_price_jod` | `numeric` | Yes | — | — | Financial |
| `max_price_jod` | `numeric` | Yes | — | — | Financial |
| `alerts_enabled` | `boolean` | No | `false` | — | Account / operational |

**Constraints, indexes and application triggers**

- `saved_searches_check` — `CHECK (purpose IS NOT NULL OR min_price_jod IS NULL AND max_price_jod IS NULL)`
- `saved_searches_check1` — `CHECK (min_price_jod <= max_price_jod)`
- `saved_searches_city_check` — `CHECK (char_length(city) >= 1 AND char_length(city) <= 100 AND city ~ '[^[:space:]]'::text)`
- `saved_searches_max_price_jod_check` — `CHECK (max_price_jod >= 0::numeric AND max_price_jod < '1000000000000'::bigint::numeric AND scale(max_price_jod) <= 3)`
- `saved_searches_min_price_jod_check` — `CHECK (min_price_jod >= 0::numeric AND min_price_jod < '1000000000000'::bigint::numeric AND scale(min_price_jod) <= 3)`
- `saved_searches_name_check` — `CHECK (char_length(name) >= 1 AND char_length(name) <= 70 AND name ~ '[^[:space:]]'::text)`
- `saved_searches_pkey` — `PRIMARY KEY (profile_id, id)`
- `saved_searches_profile_id_fkey` — `FOREIGN KEY (profile_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `saved_searches_purpose_check` — `CHECK (purpose = ANY (ARRAY['rent'::text, 'sale'::text]))`
- `CREATE INDEX saved_searches_alert_filters_idx ON public.saved_searches USING btree (city, purpose) WHERE alerts_enabled`

## ajerni_internal.signature_events

Participant consent and simulated confirmation evidence. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `version_id` | `uuid` | No | — | PK, FK | Account / operational |
| `actor_id` | `uuid` | No | — | PK, FK | Account / operational |
| `challenge_id` | `uuid` | No | — | UK | Account / operational |
| `sha256` | `text` | No | — | — | Account / operational |
| `consent_version` | `text` | No | — | — | Account / operational |
| `signed_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `signature_events_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `signature_events_challenge_id_key` — `UNIQUE (challenge_id)`
- `signature_events_consent_version_check` — `CHECK (consent_version = 'demo-rental-signing-en-ar-v1'::text)`
- `signature_events_pkey` — `PRIMARY KEY (version_id, actor_id)`
- `signature_events_sha256_check` — `CHECK (sha256 ~ '^[0-9a-f]{64}$'::text)`
- `signature_events_version_id_fkey` — `FOREIGN KEY (version_id) REFERENCES public.contract_review_copies(version_id) ON DELETE CASCADE`

## ajerni_internal.signing_challenges

Local code challenges, issue time and attempt limits. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | — | UK | Account / operational |
| `contract_id` | `uuid` | No | — | PK, FK | Account / operational |
| `version_id` | `uuid` | No | — | FK | Account / operational |
| `actor_id` | `uuid` | No | — | PK, FK | Account / operational |
| `code_mac` | `text` | No | — | — | Restricted |
| `issued_at` | `timestamp with time zone` | No | — | — | Account / operational |
| `attempts` | `integer` | No | `0` | — | Account / operational |

**Constraints, indexes and application triggers**

- `signing_challenges_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE CASCADE`
- `signing_challenges_attempts_check` — `CHECK (attempts >= 0 AND attempts <= 5)`
- `signing_challenges_code_mac_check` — `CHECK (code_mac ~ '^[0-9a-f]{64}$'::text)`
- `signing_challenges_contract_id_version_id_fkey` — `FOREIGN KEY (contract_id, version_id) REFERENCES public.contract_versions(contract_id, id) ON DELETE CASCADE`
- `signing_challenges_id_key` — `UNIQUE (id)`
- `signing_challenges_pkey` — `PRIMARY KEY (contract_id, actor_id)`
- `CREATE INDEX signing_challenge_issuer_idx ON ajerni_internal.signing_challenges USING btree (actor_id, issued_at DESC)`

## ajerni_internal.simulated_deposit_events

Deposit and settlement events expressed in fils. See the [payments model](payments-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `gen_random_uuid()` | PK | Account / operational |
| `contract_id` | `uuid` | No | — | FK | Account / operational |
| `sequence` | `integer` | No | — | — | Account / operational |
| `actor_id` | `uuid` | No | — | FK | Account / operational |
| `request_key` | `uuid` | No | — | — | Account / operational |
| `action` | `text` | No | — | — | Account / operational |
| `expected_event_id` | `uuid` | Yes | — | FK | Account / operational |
| `state` | `text` | No | — | — | Account / operational |
| `deposit_fils` | `bigint` | No | — | — | Financial |
| `return_fils` | `bigint` | Yes | — | — | Financial |
| `note` | `text` | Yes | — | — | Restricted |
| `created_at` | `timestamp with time zone` | No | `statement_timestamp()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `simulated_deposit_events_action_check` — `CHECK (action = ANY (ARRAY['propose_hold'::text, 'confirm_hold'::text, 'dispute_hold'::text, 'propose_settlement'::text, 'confirm_settlement'::text, 'dispute_settlement'::text]))`
- `simulated_deposit_events_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `simulated_deposit_events_actor_id_request_key_key` — `UNIQUE (actor_id, request_key)`
- `simulated_deposit_events_check` — `CHECK (return_fils >= 0 AND return_fils <= deposit_fils)`
- `simulated_deposit_events_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE RESTRICT`
- `simulated_deposit_events_contract_id_sequence_key` — `UNIQUE (contract_id, sequence)`
- `simulated_deposit_events_deposit_fils_check` — `CHECK (deposit_fils >= 1 AND deposit_fils <= '9999999999999'::bigint)`
- `simulated_deposit_events_expected_event_id_fkey` — `FOREIGN KEY (expected_event_id) REFERENCES ajerni_internal.simulated_deposit_events(id)`
- `simulated_deposit_events_note_check` — `CHECK (char_length(note) >= 1 AND char_length(note) <= 500)`
- `simulated_deposit_events_pkey` — `PRIMARY KEY (id)`
- `simulated_deposit_events_sequence_check` — `CHECK (sequence > 0)`
- `simulated_deposit_events_state_check` — `CHECK (state = ANY (ARRAY['hold_pending'::text, 'held'::text, 'hold_disputed'::text, 'settlement_pending'::text, 'returned'::text, 'deducted'::text, 'settlement_disputed'::text]))`

## ajerni_internal.tenancy_activations

Evidence of a simulated transition to active tenancy. See the [agreements model](agreements-erd.mmd). RLS enabled. Direct authenticated grants before RLS — —.

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `contract_id` | `uuid` | No | — | PK, FK | Account / operational |
| `version_id` | `uuid` | No | — | FK, UK | Account / operational |
| `actor_id` | `uuid` | No | — | FK | Account / operational |
| `activated_at` | `timestamp with time zone` | No | `clock_timestamp()` | — | Account / operational |

**Constraints, indexes and application triggers**

- `tenancy_activations_actor_id_fkey` — `FOREIGN KEY (actor_id) REFERENCES public.profiles(id)`
- `tenancy_activations_contract_id_fkey` — `FOREIGN KEY (contract_id) REFERENCES public.contracts(id) ON DELETE CASCADE`
- `tenancy_activations_pkey` — `PRIMARY KEY (contract_id)`
- `tenancy_activations_version_id_fkey` — `FOREIGN KEY (version_id) REFERENCES public.contract_versions(id)`
- `tenancy_activations_version_id_key` — `UNIQUE (version_id)`

## public.viewing_appointments

Proposed visits, time bounds and reminder state. See the [communication model](communication-erd.mmd). RLS enabled. Direct authenticated grants before RLS — SELECT (id, conversation_id, inquirer_id, owner_id, starts_at, duration_minutes, status, changed_by, created_at, updated_at).

| Column | SQL type | Nullable | Default / generation | Key | Classification |
|---|---|---|---|---|---|
| `id` | `uuid` | No | `extensions.gen_random_uuid()` | PK | Account / operational |
| `conversation_id` | `uuid` | No | — | FK | Account / operational |
| `request_id` | `uuid` | No | — | — | Account / operational |
| `inquirer_id` | `uuid` | No | — | FK | Account / operational |
| `owner_id` | `uuid` | No | — | FK | Account / operational |
| `starts_at` | `timestamp with time zone` | No | — | — | Account / operational |
| `ends_at` | `timestamp with time zone` | No | — | — | Account / operational |
| `duration_minutes` | `smallint` | No | — | — | Account / operational |
| `status` | `text` | No | `'requested'::text` | — | Account / operational |
| `changed_by` | `uuid` | No | — | FK | Account / operational |
| `created_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `updated_at` | `timestamp with time zone` | No | `now()` | — | Account / operational |
| `reminder_sent_at` | `timestamp with time zone` | Yes | — | — | Account / operational |

**Constraints, indexes and application triggers**

- `CREATE TRIGGER inbox_viewing_event AFTER INSERT OR UPDATE OF status ON public.viewing_appointments FOR EACH ROW EXECUTE FUNCTION ajerni_internal.notify_viewing_event()`
- `CREATE TRIGGER viewing_listing_available BEFORE INSERT OR UPDATE OF status ON public.viewing_appointments FOR EACH ROW EXECUTE FUNCTION ajerni_internal.check_listing_viewing_can_open()`
- `viewing_appointments_changed_by_fkey` — `FOREIGN KEY (changed_by) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `viewing_appointments_check` — `CHECK (ends_at = (starts_at + make_interval(mins => duration_minutes::integer)))`
- `viewing_appointments_conversation_id_fkey` — `FOREIGN KEY (conversation_id) REFERENCES public.listing_conversations(id) ON DELETE RESTRICT`
- `viewing_appointments_duration_minutes_check` — `CHECK (duration_minutes >= 15 AND duration_minutes <= 120)`
- `viewing_appointments_inquirer_id_fkey` — `FOREIGN KEY (inquirer_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `viewing_appointments_inquirer_id_request_id_key` — `UNIQUE (inquirer_id, request_id)`
- `viewing_appointments_owner_id_fkey` — `FOREIGN KEY (owner_id) REFERENCES public.profiles(id) ON DELETE RESTRICT`
- `viewing_appointments_pkey` — `PRIMARY KEY (id)`
- `viewing_appointments_status_check` — `CHECK (status = ANY (ARRAY['requested'::text, 'confirmed'::text, 'declined'::text, 'cancelled'::text]))`
- `viewing_owner_confirmed_no_overlap` — `EXCLUDE USING gist (owner_id WITH =, tstzrange(starts_at, ends_at, '[)'::text) WITH &&) WHERE (status = 'confirmed'::text)`
- `CREATE INDEX viewing_appointments_conversation_idx ON public.viewing_appointments USING btree (conversation_id, id)`
- `CREATE INDEX viewing_appointments_due_reminder_idx ON public.viewing_appointments USING btree (starts_at, id) WHERE ((status = 'confirmed'::text) AND (reminder_sent_at IS NULL))`
