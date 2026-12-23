# Grants, row security and reviewers

Local PostgreSQL metadata through migration **202612240071** · catalogue fingerprint 4a324e5717f1.

## Actor boundaries

| Actor | Permitted workflow | Scope check |
|---|---|---|
| Visitor | Browse available listings and safe media | Public projection excludes exact location and personal details. |
| Signed-in member | Own profile, saved items, inbox and reports | JWT subject and database identity. |
| Owner | Manage owned listings and respond to offers | Ownership, current state and verified lessor where required. |
| Renter | Negotiate their own terms and request viewings | Bidder or conversation membership. |
| Contract party | Review versions, inspect, request maintenance, see ledger | Agreement parties and eligible status. |
| Reviewer | Review only assigned queues | Separate assignment tables for listing reports, conversation reports and each civic simulation. |
| Administrator | Identity and ownership simulation decisions require assignment too | A role alone does not grant every queue. |
| Server | Narrowly authorized document, media and dispatch operations | Backend only. Service role bypasses RLS, so verify actor and purpose before each privileged operation. |

## Direct table access

Actor roles above are application concepts. Owners, renters and staff connect as authenticated. The table below shows schema usage plus direct PostgreSQL grants before RLS. A dash means no direct grant for these operations. Column grants appear in parentheses. When RLS is on and no policy permits an operation, ordinary callers cannot access rows even with a grant. Functions have separate execution privileges below. These are catalogue observations, not tests of business authorization.

| Table | RLS | anon | authenticated | service_role |
|---|---|---|---|---|
| [ajerni_internal.agreement_documents](data-dictionary.md#ajerni_internalagreement_documents) | on | — | — | — |
| [public.contract_review_copies](data-dictionary.md#publiccontract_review_copies) | on | — | SELECT (version_id, frozen_at, sha256) | — |
| [public.contract_version_reviews](data-dictionary.md#publiccontract_version_reviews) | on | — | SELECT | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.contract_versions](data-dictionary.md#publiccontract_versions) | on | — | SELECT | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.contracts](data-dictionary.md#publiccontracts) | on | — | SELECT (id, property_id, lessor_id, tenant_id, offer_id, agreement_type, start_date, end_date, status, created_at, updated_at, monthly_rent, accepted_offer_revision) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.conversation_report_reviewers](data-dictionary.md#ajerni_internalconversation_report_reviewers) | on | — | — | — |
| [ajerni_internal.conversation_reports](data-dictionary.md#ajerni_internalconversation_reports) | on | — | — | — |
| [ajerni_internal.copilot_budgets](data-dictionary.md#ajerni_internalcopilot_budgets) | on | — | — | — |
| [ajerni_internal.favorite_collection_items](data-dictionary.md#ajerni_internalfavorite_collection_items) | off | — | — | — |
| [ajerni_internal.favorite_collections](data-dictionary.md#ajerni_internalfavorite_collections) | off | — | — | — |
| [ajerni_internal.identity_cases](data-dictionary.md#ajerni_internalidentity_cases) | on | — | — | — |
| [ajerni_internal.identity_reviewers](data-dictionary.md#ajerni_internalidentity_reviewers) | on | — | — | — |
| [ajerni_internal.inbox_devices](data-dictionary.md#ajerni_internalinbox_devices) | on | — | — | — |
| [public.inspection_evidence_uploads](data-dictionary.md#publicinspection_evidence_uploads) | on | — | — | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.inspection_findings](data-dictionary.md#publicinspection_findings) | on | — | SELECT | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.inspection_photo_results](data-dictionary.md#ajerni_internalinspection_photo_results) | on | — | — | — |
| [ajerni_internal.inspection_reviews](data-dictionary.md#ajerni_internalinspection_reviews) | on | — | — | — |
| [public.inspections](data-dictionary.md#publicinspections) | on | — | SELECT (id, contract_id, inspector_id, type, inspection_date, summary_notes) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.lease_expiry_deliveries](data-dictionary.md#ajerni_internallease_expiry_deliveries) | on | — | — | — |
| [ajerni_internal.lease_renewal_requests](data-dictionary.md#ajerni_internallease_renewal_requests) | on | — | — | — |
| [public.listing_conversations](data-dictionary.md#publiclisting_conversations) | on | — | SELECT | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.listing_discovery](data-dictionary.md#ajerni_internallisting_discovery) | off | — | — | — |
| [public.listing_messages](data-dictionary.md#publiclisting_messages) | on | — | SELECT (id, conversation_id, sender_id, message_no, message_cursor, body, created_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.listing_photo_uploads](data-dictionary.md#publiclisting_photo_uploads) | on | — | — | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.listing_photos](data-dictionary.md#ajerni_internallisting_photos) | off | — | — | — |
| [ajerni_internal.listing_report_appeal_decisions](data-dictionary.md#ajerni_internallisting_report_appeal_decisions) | off | — | — | — |
| [public.listing_report_appeals](data-dictionary.md#publiclisting_report_appeals) | on | — | SELECT (report_id, status, created_at, updated_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.listing_report_decisions](data-dictionary.md#ajerni_internallisting_report_decisions) | off | — | — | — |
| [ajerni_internal.listing_report_reviewers](data-dictionary.md#ajerni_internallisting_report_reviewers) | off | — | — | — |
| [public.listing_reports](data-dictionary.md#publiclisting_reports) | on | — | SELECT (id, property_id, reason, status, created_at, updated_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.maintenance_assignments](data-dictionary.md#ajerni_internalmaintenance_assignments) | on | — | — | — |
| [public.maintenance_events](data-dictionary.md#publicmaintenance_events) | on | — | SELECT (id, maintenance_id, actor_id, sequence, status, note, scheduled_for, created_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.maintenance_photos](data-dictionary.md#ajerni_internalmaintenance_photos) | on | — | — | — |
| [public.maintenance_requests](data-dictionary.md#publicmaintenance_requests) | on | — | SELECT | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.market_snapshots](data-dictionary.md#ajerni_internalmarket_snapshots) | on | — | — | — |
| [ajerni_internal.notification_preferences](data-dictionary.md#ajerni_internalnotification_preferences) | on | — | — | — |
| [public.notifications](data-dictionary.md#publicnotifications) | on | — | SELECT (id, notification_no, notification_cursor, kind, resource_id, created_at, read_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.offer_events](data-dictionary.md#publicoffer_events) | on | — | — | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.offer_revisions](data-dictionary.md#publicoffer_revisions) | on | — | SELECT | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.ownership_cases](data-dictionary.md#ajerni_internalownership_cases) | on | — | — | — |
| [ajerni_internal.ownership_reviewers](data-dictionary.md#ajerni_internalownership_reviewers) | on | — | — | — |
| [public.profiles](data-dictionary.md#publicprofiles) | on | — | SELECT (id, full_name, role, avatar_url, is_verified, created_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.properties](data-dictionary.md#publicproperties) | on | SELECT (id, title, description, listing_purpose, status, rental_price_monthly, sale_price, city) | INSERT (owner_id, title, description, listing_purpose, rental_price_monthly, sale_price, city, address_line)<br>SELECT (id, title, description, listing_purpose, status, rental_price_monthly, sale_price, city)<br>UPDATE (title, description, listing_purpose, rental_price_monthly, sale_price, city, address_line) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.property_favorites](data-dictionary.md#publicproperty_favorites) | on | — | — | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.rent_charge_events](data-dictionary.md#publicrent_charge_events) | on | — | SELECT (id, charge_id, actor_id, action, created_at, payment_method) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.rent_charges](data-dictionary.md#publicrent_charges) | on | — | SELECT (id, contract_id, created_by, due_on, amount_jod, created_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.rental_offers](data-dictionary.md#publicrental_offers) | on | — | SELECT (id, property_id, bidder_id, status, lessor_id, current_revision, accepted_revision) | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [public.saved_searches](data-dictionary.md#publicsaved_searches) | on | — | — | DELETE<br>INSERT<br>SELECT<br>UPDATE |
| [ajerni_internal.signature_events](data-dictionary.md#ajerni_internalsignature_events) | on | — | — | — |
| [ajerni_internal.signing_challenges](data-dictionary.md#ajerni_internalsigning_challenges) | on | — | — | — |
| [ajerni_internal.simulated_deposit_events](data-dictionary.md#ajerni_internalsimulated_deposit_events) | on | — | — | — |
| [ajerni_internal.tenancy_activations](data-dictionary.md#ajerni_internaltenancy_activations) | on | — | — | — |
| [public.viewing_appointments](data-dictionary.md#publicviewing_appointments) | on | — | SELECT (id, conversation_id, inquirer_id, owner_id, starts_at, duration_minutes, status, changed_by, created_at, updated_at) | DELETE<br>INSERT<br>SELECT<br>UPDATE |

## Row policies

The following includes Storage bucket and object policies. A missing WITH CHECK inherits USING when applicable. Restrictive predicates must also pass.

| Relation | Policy | Mode | Role | Operation | USING | WITH CHECK |
|---|---|---|---|---|---|---|
| public.contract_review_copies | contract_review_copies_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM (public.contract_versions v JOIN public.contracts c ON ((c.id = v.contract_id))) WHERE ((v.id = contract_review_copies.version_id) AND ((( SELECT auth.uid() AS uid) = c.lessor_id) OR (( SELECT auth.uid() AS uid) = c.tenant_id)))))` | — |
| public.contract_version_reviews | contract_version_reviews_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.contract_versions WHERE (contract_versions.id = contract_version_reviews.version_id)))` | — |
| public.contract_versions | contract_versions_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.contracts WHERE (contracts.id = contract_versions.contract_id)))` | — |
| public.contracts | contracts_participants | PERMISSIVE | authenticated | SELECT | `((( SELECT auth.uid() AS uid) = lessor_id) OR (( SELECT auth.uid() AS uid) = tenant_id))` | — |
| public.inspection_findings | inspection_findings_contract_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.inspections WHERE (inspections.id = inspection_findings.inspection_id)))` | — |
| public.inspections | inspections_contract_participants | PERMISSIVE | authenticated | SELECT | `((request_id IS NOT NULL) AND (EXISTS ( SELECT 1 FROM public.contracts WHERE (contracts.id = inspections.contract_id))))` | — |
| public.listing_conversations | listing_conversations_participants | PERMISSIVE | authenticated | SELECT | `((( SELECT auth.uid() AS uid) = inquirer_id) OR (( SELECT auth.uid() AS uid) = owner_id))` | — |
| public.listing_messages | listing_messages_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.listing_conversations WHERE (listing_conversations.id = listing_messages.conversation_id)))` | — |
| public.listing_report_appeals | listing_report_appeals_own | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.listing_reports r WHERE (r.id = listing_report_appeals.report_id)))` | — |
| public.listing_reports | listing_reports_own | PERMISSIVE | authenticated | SELECT | `(reporter_id = ( SELECT auth.uid() AS uid))` | — |
| public.maintenance_events | maintenance_events_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.maintenance_requests r WHERE (r.id = maintenance_events.maintenance_id)))` | — |
| public.maintenance_requests | maintenance_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.contracts c WHERE (c.id = maintenance_requests.contract_id)))` | — |
| public.notifications | notifications_recipient_read | PERMISSIVE | authenticated | SELECT | `(recipient_id = ( SELECT auth.uid() AS uid))` | — |
| public.offer_revisions | offer_revisions_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.rental_offers offer WHERE (offer.id = offer_revisions.offer_id)))` | — |
| public.profiles | profiles_select_self | PERMISSIVE | authenticated | SELECT | `(id = ( SELECT auth.uid() AS uid))` | — |
| public.properties | properties_insert_own_draft | PERMISSIVE | authenticated | INSERT | — | `((owner_id = ( SELECT auth.uid() AS uid)) AND (status = 'draft'::public.property_status) AND (EXISTS ( SELECT 1 FROM public.profiles WHERE ((profiles.id = ( SELECT auth.uid() AS uid)) AND (profiles.role = 'lessor'::public.user_role)))))` |
| public.properties | properties_select_available | PERMISSIVE | anon,authenticated | SELECT | `(status = 'available'::public.property_status)` | — |
| public.properties | properties_select_own_draft | PERMISSIVE | authenticated | SELECT | `((status = 'draft'::public.property_status) AND (owner_id = ( SELECT auth.uid() AS uid)))` | — |
| public.properties | properties_update_own_draft | PERMISSIVE | authenticated | UPDATE | `((owner_id = ( SELECT auth.uid() AS uid)) AND (status = 'draft'::public.property_status) AND (EXISTS ( SELECT 1 FROM public.profiles WHERE ((profiles.id = ( SELECT auth.uid() AS uid)) AND (profiles.role = 'lessor'::public.user_role)))))` | `((owner_id = ( SELECT auth.uid() AS uid)) AND (status = 'draft'::public.property_status))` |
| public.rent_charge_events | rent_charge_events_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.rent_charges r WHERE (r.id = rent_charge_events.charge_id)))` | — |
| public.rent_charges | rent_charges_participants | PERMISSIVE | authenticated | SELECT | `(EXISTS ( SELECT 1 FROM public.contracts c WHERE (c.id = rent_charges.contract_id)))` | — |
| public.rental_offers | rental_offers_participants | PERMISSIVE | authenticated | SELECT | `((( SELECT auth.uid() AS uid) = bidder_id) OR (( SELECT auth.uid() AS uid) = lessor_id))` | — |
| public.viewing_appointments | viewing_appointments_participants | PERMISSIVE | authenticated | SELECT | `((( SELECT auth.uid() AS uid) = inquirer_id) OR (( SELECT auth.uid() AS uid) = owner_id))` | — |
| storage.buckets | inspection_evidence_hide_bucket | RESTRICTIVE | public | ALL | `(id <> 'inspection-evidence-quarantine'::text)` | `(id <> 'inspection-evidence-quarantine'::text)` |
| storage.buckets | listing_photos_hide_bucket | RESTRICTIVE | public | ALL | `(id <> 'listing-photo-quarantine'::text)` | `(id <> 'listing-photo-quarantine'::text)` |
| storage.objects | inspection_evidence_authenticated_upload | PERMISSIVE | authenticated | INSERT | — | `(bucket_id = 'inspection-evidence-quarantine'::text)` |
| storage.objects | inspection_evidence_hide_objects | RESTRICTIVE | public | SELECT | `(bucket_id <> 'inspection-evidence-quarantine'::text)` | — |
| storage.objects | inspection_evidence_no_deletes | RESTRICTIVE | public | DELETE | `(bucket_id <> 'inspection-evidence-quarantine'::text)` | — |
| storage.objects | inspection_evidence_no_overwrites | RESTRICTIVE | public | UPDATE | `(bucket_id <> 'inspection-evidence-quarantine'::text)` | `(bucket_id <> 'inspection-evidence-quarantine'::text)` |
| storage.objects | inspection_evidence_scoped_upload | RESTRICTIVE | public | INSERT | — | `((bucket_id <> 'inspection-evidence-quarantine'::text) OR ajerni_internal.can_upload_inspection_evidence(name))` |
| storage.objects | listing_photos_authenticated_upload | PERMISSIVE | authenticated | INSERT | — | `(bucket_id = 'listing-photo-quarantine'::text)` |
| storage.objects | listing_photos_hide_objects | RESTRICTIVE | public | SELECT | `(bucket_id <> 'listing-photo-quarantine'::text)` | — |
| storage.objects | listing_photos_no_deletes | RESTRICTIVE | public | DELETE | `(bucket_id <> 'listing-photo-quarantine'::text)` | — |
| storage.objects | listing_photos_no_overwrites | RESTRICTIVE | public | UPDATE | `(bucket_id <> 'listing-photo-quarantine'::text)` | `(bucket_id <> 'listing-photo-quarantine'::text)` |
| storage.objects | listing_photos_scoped_upload | RESTRICTIVE | public | INSERT | — | `((bucket_id <> 'listing-photo-quarantine'::text) OR ajerni_internal.can_upload_listing_photo(name))` |

## Function entry points

The caller must have schema usage and EXECUTE. A definer function runs under its owner and may also reject a caller internally. Extension-owned functions are excluded.

| Signature | Runs as | Roles with execute |
|---|---|---|
| `ajerni_internal.apply_notification_preferences()` | Definer | — |
| `ajerni_internal.can_review_demo_identity(uuid)` | Invoker | — |
| `ajerni_internal.can_upload_inspection_evidence(text)` | Definer | — |
| `ajerni_internal.can_upload_listing_photo(text)` | Definer | — |
| `ajerni_internal.check_listing_viewing_can_open()` | Definer | — |
| `ajerni_internal.decimal_deposit_jod(bigint)` | Invoker | — |
| `ajerni_internal.demo_identity_json(ajerni_internal.identity_cases)` | Invoker | — |
| `ajerni_internal.demo_ownership_json(ajerni_internal.ownership_cases)` | Invoker | — |
| `ajerni_internal.discovery_neighborhood_key(text)` | Invoker | — |
| `ajerni_internal.freeze_agreement_review_copy()` | Definer | — |
| `ajerni_internal.guard_renewal_revision()` | Definer | — |
| `ajerni_internal.my_profile_details()` | Definer | — |
| `ajerni_internal.notify_contract_review()` | Definer | — |
| `ajerni_internal.notify_listing_message()` | Definer | — |
| `ajerni_internal.notify_maintenance_event()` | Definer | — |
| `ajerni_internal.notify_offer_event()` | Definer | — |
| `ajerni_internal.notify_renewal_change()` | Definer | — |
| `ajerni_internal.notify_rent_charge_due()` | Definer | — |
| `ajerni_internal.notify_saved_search_match()` | Definer | — |
| `ajerni_internal.notify_viewing_event()` | Definer | — |
| `ajerni_internal.photo_reuse_queue(boolean)` | Definer | — |
| `ajerni_internal.queue_inbox_alert()` | Definer | — |
| `ajerni_internal.record_rent_demo_event(uuid, uuid, text, text)` | Definer | — |
| `ajerni_internal.renewal_json(ajerni_internal.lease_renewal_requests)` | Invoker | — |
| `ajerni_internal.renewal_window(public.contracts)` | Invoker | — |
| `ajerni_internal.require_current_demo_signing_version(uuid, uuid, uuid, text)` | Definer | — |
| `ajerni_internal.require_demo_identity_actor(uuid)` | Invoker | — |
| `ajerni_internal.save_my_profile_details(text, text, text)` | Definer | — |
| `ajerni_internal.simulated_deposit_actions(public.contract_status, boolean, text)` | Invoker | — |
| `ajerni_internal.snapshot_rental_agreement_preview()` | Definer | — |
| `public.activate_demo_tenancy(uuid, uuid, uuid, text)` | Definer | service_role |
| `public.advance_maintenance_request(uuid, uuid, text, timestamp with time zone, text)` | Definer | authenticated, service_role |
| `public.ajerni_market_snapshot()` | Definer | service_role |
| `public.ajerni_reserve_copilot_call(uuid)` | Definer | service_role |
| `public.archive_owned_property(uuid)` | Definer | authenticated, service_role |
| `public.assign_maintenance_coordinator(uuid, uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.claim_inbox_alert()` | Definer | service_role |
| `public.close_stale_inspection_photo_uploads()` | Definer | service_role |
| `public.close_stale_listing_photo_uploads()` | Definer | service_role |
| `public.confirm_demo_signing_challenge(uuid, uuid, uuid, text, uuid, text, boolean)` | Definer | service_role |
| `public.create_rent_charge(uuid, uuid, date)` | Definer | authenticated, service_role |
| `public.decide_conversation_report(uuid, text, text)` | Definer | authenticated, service_role |
| `public.decide_listing_report(uuid, text, text)` | Definer | authenticated, service_role |
| `public.decide_listing_report_appeal(uuid, text, text)` | Definer | authenticated, service_role |
| `public.decide_listing_viewing(uuid, text)` | Definer | authenticated, service_role |
| `public.delete_favorite_collection(uuid)` | Definer | authenticated, service_role |
| `public.delete_listing_photo(uuid, uuid)` | Definer | authenticated, service_role |
| `public.dispatch_lease_expiry_reminders(integer)` | Definer | service_role |
| `public.dispatch_viewing_reminders(integer)` | Definer | service_role |
| `public.draft_contract_from_offer(uuid)` | Definer | authenticated, service_role |
| `public.finish_inbox_alert(uuid, text)` | Definer | service_role |
| `public.finish_inspection_photo(uuid, uuid, uuid, text)` | Definer | service_role |
| `public.finish_listing_photo(uuid, uuid, uuid, text)` | Definer | service_role |
| `public.has_conversation_report_review_access()` | Definer | authenticated, service_role |
| `public.has_listing_moderation_access()` | Definer | authenticated, service_role |
| `public.inspection_evidence_receipt(uuid, uuid)` | Definer | authenticated, service_role |
| `public.issue_demo_agreement_document(uuid, uuid, uuid, text, uuid, text)` | Definer | service_role |
| `public.issue_demo_signing_challenge(uuid, uuid, uuid, text, uuid, text)` | Definer | service_role |
| `public.list_conversation_reports(boolean, text, uuid, integer)` | Definer | authenticated, service_role |
| `public.list_demo_identity_queue(uuid)` | Definer | service_role |
| `public.list_demo_ownership_queue(uuid)` | Definer | service_role |
| `public.list_false_listing_signals()` | Definer | authenticated, service_role |
| `public.list_favorite_collections(uuid)` | Definer | authenticated, service_role |
| `public.list_inspection_photos(uuid)` | Definer | authenticated, service_role |
| `public.list_listing_photo_reuse()` | Definer | authenticated, service_role |
| `public.list_listing_photos(uuid, boolean)` | Definer | anon, authenticated, service_role |
| `public.list_listing_report_appeal_queue(text, uuid, integer)` | Definer | authenticated, service_role |
| `public.list_listing_report_queue(text, uuid, integer)` | Definer | authenticated, service_role |
| `public.list_maintenance_assignments(uuid, integer)` | Definer | authenticated, service_role |
| `public.list_maintenance_photos(uuid)` | Definer | authenticated, service_role |
| `public.listing_photo_receipt(uuid, uuid)` | Definer | authenticated, service_role |
| `public.mark_owned_property_rented(uuid)` | Definer | authenticated, service_role |
| `public.my_profile_details()` | Invoker | authenticated, service_role |
| `public.open_listing_conversation(uuid)` | Definer | authenticated, service_role |
| `public.order_listing_photos(uuid, uuid[])` | Definer | authenticated, service_role |
| `public.prepare_demo_renewal(uuid, uuid, uuid)` | Definer | service_role |
| `public.prepare_maintenance_photo(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.propose_contract_version(uuid, uuid, uuid, text, date, date)` | Definer | authenticated, service_role |
| `public.propose_lease_renewal(uuid, uuid, date, date, date, text)` | Definer | authenticated, service_role |
| `public.provision_my_profile(text)` | Definer | authenticated, service_role |
| `public.publish_property(uuid)` | Definer | authenticated, service_role |
| `public.put_saved_search(uuid, text, text, text, numeric, numeric)` | Definer | authenticated, service_role |
| `public.read_demo_agreement_document(uuid, uuid, uuid)` | Definer | service_role |
| `public.read_demo_identity(uuid)` | Definer | service_role |
| `public.read_demo_ownership(uuid, uuid)` | Definer | service_role |
| `public.read_demo_signing_status(uuid, uuid, uuid)` | Definer | service_role |
| `public.read_favorite_collection(uuid, uuid, integer)` | Definer | authenticated, service_role |
| `public.read_inspection_photo(uuid, uuid)` | Definer | authenticated, service_role |
| `public.read_inspection_review(uuid)` | Definer | authenticated, service_role |
| `public.read_lease_renewal(uuid)` | Definer | authenticated, service_role |
| `public.read_listing_photo(uuid, uuid, boolean)` | Definer | anon, authenticated, service_role |
| `public.read_maintenance_photo(uuid, uuid)` | Definer | authenticated, service_role |
| `public.read_my_notification_preferences()` | Definer | authenticated, service_role |
| `public.read_notification(uuid)` | Definer | authenticated, service_role |
| `public.read_notifications_through(uuid)` | Definer | authenticated, service_role |
| `public.read_owned_listing_discovery(uuid)` | Definer | authenticated, service_role |
| `public.read_owned_listing_specs(uuid)` | Definer | anon, authenticated, service_role |
| `public.read_owned_properties(uuid, uuid, public.property_status, integer)` | Definer | authenticated, service_role |
| `public.read_owned_properties_with_covers(uuid, uuid, public.property_status, integer)` | Invoker | authenticated, service_role |
| `public.read_property_favorites(uuid, integer)` | Definer | authenticated, service_role |
| `public.read_saved_searches(uuid, integer)` | Definer | authenticated, service_role |
| `public.read_simulated_deposit(uuid, integer)` | Definer | authenticated, service_role |
| `public.read_tenancy_property_history(uuid)` | Definer | authenticated, service_role |
| `public.record_cliq_demo_payment(uuid, uuid)` | Definer | authenticated, service_role |
| `public.record_contract_version_review(uuid, uuid, text, text)` | Definer | authenticated, service_role |
| `public.record_simulated_deposit(uuid, uuid, text, uuid, bigint, text)` | Definer | authenticated, service_role |
| `public.record_simulated_rent_event(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.register_inbox_device(uuid, text, text)` | Definer | authenticated |
| `public.remove_inbox_device(uuid)` | Definer | authenticated |
| `public.remove_property_favorite(uuid)` | Definer | authenticated, service_role |
| `public.remove_saved_search(uuid)` | Definer | authenticated, service_role |
| `public.rename_my_profile(text)` | Definer | authenticated, service_role |
| `public.request_listing_viewing(uuid, uuid, timestamp with time zone, smallint)` | Definer | authenticated, service_role |
| `public.reserve_demo_agreement_document(uuid, uuid, uuid, text)` | Definer | service_role |
| `public.reserve_inspection_evidence(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.reserve_listing_photo(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.respond_to_inspection(uuid, text, text)` | Definer | authenticated, service_role |
| `public.respond_to_lease_renewal(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.review_demo_identity(uuid, uuid, text)` | Definer | service_role |
| `public.review_demo_ownership(uuid, uuid, text)` | Definer | service_role |
| `public.save_favorite_collection(uuid, text)` | Definer | authenticated, service_role |
| `public.save_my_profile_details(text, text, text)` | Invoker | authenticated, service_role |
| `public.save_property_favorite(uuid)` | Definer | authenticated, service_role |
| `public.search_available_properties(uuid, uuid, integer, text, text, numeric, numeric, text, text[], integer, integer, integer)` | Definer | anon, authenticated, service_role |
| `public.search_listing_cards(uuid, uuid, integer, text, text, numeric, numeric, text, text[], integer, integer, integer)` | Invoker | anon, authenticated, service_role |
| `public.search_listing_cards_v2(uuid, uuid, integer, text, text, numeric, numeric, text, text[], integer, integer, integer, smallint, smallint, integer, integer, text)` | Definer | anon, authenticated, service_role |
| `public.send_listing_message(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.set_favorite_collection_item(uuid, uuid, boolean)` | Definer | authenticated, service_role |
| `public.set_listing_photo_caption(uuid, uuid, text)` | Definer | authenticated, service_role |
| `public.set_my_notification_preferences(boolean, boolean)` | Definer | authenticated, service_role |
| `public.set_my_notification_preferences(boolean, boolean, boolean)` | Definer | authenticated, service_role |
| `public.set_owned_listing_discovery(uuid, text, text[], integer, integer)` | Definer | authenticated, service_role |
| `public.set_owned_listing_specs(uuid, smallint, smallint, integer, text)` | Definer | anon, authenticated, service_role |
| `public.set_saved_search_alerts(uuid, boolean)` | Definer | authenticated, service_role |
| `public.store_maintenance_photo(uuid, uuid, uuid, text, text)` | Definer | service_role |
| `public.submit_conversation_report(uuid, text, uuid, uuid, text, text)` | Definer | authenticated, service_role |
| `public.submit_demo_identity(uuid, text)` | Definer | service_role |
| `public.submit_demo_ownership(uuid, uuid, text)` | Definer | service_role |
| `public.submit_handover_inspection(uuid, uuid, text, jsonb, text)` | Definer | authenticated, service_role |
| `public.submit_listing_report(uuid, uuid, text, text)` | Definer | authenticated, service_role |
| `public.submit_listing_report_appeal(uuid, text)` | Definer | authenticated, service_role |
| `public.submit_maintenance_request(uuid, uuid, text, text, text)` | Definer | authenticated, service_role |
| `public.unarchive_owned_property(uuid)` | Definer | authenticated, service_role |
| `public.unpublish_owned_property(uuid)` | Definer | authenticated, service_role |
| `public.verify_demo_agreement_document(uuid)` | Definer | service_role |
| `public.write_rental_offer(uuid, text, uuid, uuid, integer, text, date, date, text)` | Definer | authenticated, service_role |
