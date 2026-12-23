# Frozen rental agreement review copy

For a new simulation rental version, the second participant approval saves a frozen copy in the same transaction as the review. PostgreSQL stores the exact UTF-8 JSON text and SHA-256 digest. The JSON includes the actual version, accepted-offer reference, parties and property IDs, money, dates, and both languages of the simulation wording.

The contract review API shows the digest and freeze time to the two participants. It uses the existing version access rules and reads reviews and metadata in a single database request. The snapshot text is reserved for issuance work. The review does not record signature consent or change the tenancy status.

Existing versions without a preview do not receive a retroactive snapshot. If either party requests changes, the new version starts without approvals. Replaying an approval preserves the original review copy and digest. Prior versions remain available in contract history.
