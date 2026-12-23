# Database model

Local PostgreSQL metadata through migration **202612240071** · catalogue fingerprint 4a324e5717f1.

Ajerni joins a public inventory to private rental records. Follow the accepted revision from rental_offers to contracts, then inspect a specific version before following signatures or PDF evidence. Inspections, maintenance and payments refer to the tenancy. Public visibility and database schema names are independent. The internal schema holds restricted operations and supporting records.

The complete graph includes every application table and every declared foreign key. The smaller core graph contains the main rental path. Each module graph adds direct parent references. External Auth appears as a key-only stub. Platform-managed schemas are outside the application dictionary.

Crow’s feet mark repeatable references. A circle at the parent allows a missing reference. Unique child references show zero or one child. Dashed lines mean the foreign key is outside the child primary key or only partly in it. See the dictionary for exact PostgreSQL types and composite or partial uniqueness. The compact graphs show keys only. Logical links such as a polymorphic notification resource are intentionally absent.

| View | Tables plus stubs | Physical links |
|---|---:|---:|
| [complete](complete-erd.mmd) | 54 | 102 |
| [core](core-erd.mmd) | 11 | 26 |
| [authentication](authentication-erd.mmd) | 3 | 1 |
| [listings](listings-erd.mmd) | 11 | 13 |
| [communication](communication-erd.mmd) | 6 | 11 |
| [offers](offers-erd.mmd) | 6 | 11 |
| [agreements](agreements-erd.mmd) | 14 | 32 |
| [inspections](inspections-erd.mmd) | 8 | 11 |
| [maintenance](maintenance-erd.mmd) | 7 | 11 |
| [payments](payments-erd.mmd) | 6 | 10 |
| [moderation](moderation-erd.mmd) | 12 | 21 |
| [notifications](notifications-erd.mmd) | 7 | 7 |
| [verification](verification-erd.mmd) | 7 | 9 |
| [administration](administration-erd.mmd) | 10 | 11 |
| [rental-management](rental-management-erd.mmd) | 14 | 34 |
| [intelligence](intelligence-erd.mmd) | 9 | 8 |
