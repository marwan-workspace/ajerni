-- The fixture runner uses one connection per file. Only use the disposable schema.
select 'ajerni_disposable_fixture'::regnamespace;
create table ajerni_disposable_fixture.before_069 as
select oid as original_oid, relacl, relrowsecurity, relforcerowsecurity,
       (select count(*) from pg_policy where polrelid = c.oid) as policies,
       mapping.target
from (values
  ('public.contract_demo_review_copies'::regclass, 'public.contract_review_copies'),
  ('ajerni_internal.demo_agreement_documents'::regclass, 'ajerni_internal.agreement_documents'),
  ('ajerni_internal.demo_identity_cases'::regclass, 'ajerni_internal.identity_cases'),
  ('ajerni_internal.demo_identity_reviewers'::regclass, 'ajerni_internal.identity_reviewers'),
  ('ajerni_internal.demo_ownership_cases'::regclass, 'ajerni_internal.ownership_cases'),
  ('ajerni_internal.demo_ownership_reviewers'::regclass, 'ajerni_internal.ownership_reviewers'),
  ('ajerni_internal.demo_signature_events'::regclass, 'ajerni_internal.signature_events'),
  ('ajerni_internal.demo_signing_challenges'::regclass, 'ajerni_internal.signing_challenges'),
  ('ajerni_internal.demo_tenancy_activations'::regclass, 'ajerni_internal.tenancy_activations')
) as mapping(original, target)
join pg_class c on c.oid = mapping.original;
