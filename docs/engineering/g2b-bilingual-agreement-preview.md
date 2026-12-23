# Bilingual rental agreement preview

A new rental version created from an accepted offer contains Arabic and English simulation wording alongside its exact rent and dates. Open **My Contracts**, select a draft and version, and expand **Bilingual agreement draft** to switch languages. The existing review still records a decision for the selected version.

Migration 040 copies the wording from the predecessor when available. The first version of a rental or a new revision of a legacy draft receives the current simulation template. Versions already stored before the migration keep their original data and review history. The API returns a nullable `agreementPreview` on each version. Participant-only access on contract versions also protects this field.

The sample keeps the reviewed utilities clause, uses the first of the month as the simulation due date and excludes a security deposit from the simulation agreement. Those sample terms leave the separate rent and deposit ledgers as existing product workflows. Complete template review, explicit consent, signer verification, and signed PDF issuance are subsequent steps.
