# Simulated recurring rent receipts

Open a private recurring charge from an agreement’s **Rent ledger** and expand **Simulated rent receipt** after the lessor reconciles it. Both agreement participants can view the same immutable reconciliation reference, exact JOD amount, due date, simulated payment date, and reconciliation date in Arabic or English.

The receipt is derived from the existing authenticated charge response. It requires both recorded actions and uses the reconciliation event ID as its reference. A due charge or a payment awaiting reconciliation has no final receipt. The screen labels the receipt as simulated and keeps the reference selectable. The feature introduces no new REST route, migration, or payment integration.

Verify the receipt follows reconciliation, preserves the exact amount and event reference, and remains hidden from unrelated accounts through the existing protected charge route. Recipient tests use synthetic data.
