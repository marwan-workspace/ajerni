# Disposable rental agreement signing demo

Start the local Supabase stack and run `node backend/scripts/local.mjs api --with-demo-signing`. In a Flutter debug or profile build pass `--dart-define=AJERNI_DEMO_SIGNING=true` together with the normal local API and Supabase settings. Use confirmed `@example.test` accounts and open a frozen agreement version in My Contracts. Each participant confirms the bilingual simulation intent and requests their own six-digit code from the local Mailpit inbox at `http://127.0.0.1:54324`.

The challenge is bound to the signed-in participant, contract, current version and digest. The API keeps its HMAC key in process memory. Codes expire after five minutes, allow five attempts, and have a 60-second resend interval per participant. Restarting the API invalidates unconfirmed codes. Use a new code after the resend interval. Signature records retain the exact digest, timestamp and consent version. The participant can retry their successful command without recording a duplicate signature.

The simulation sends to the fixed loopback inbox and is available only with explicit local settings. The signatures use dedicated simulation records. The contract stays in draft so participants can revise it and start over. After both participants sign the same version, they can download the [private simulation PDF and use its QR verifier](g2b-private-agreement-pdf.md). Production signing still requires its own review.

[Supabase local email testing](https://supabase.com/docs/guides/local-development/cli/testing-and-linting) · [Mailpit API](https://mailpit.axllent.org/docs/api-v1/)
