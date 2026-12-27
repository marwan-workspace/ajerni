# Jordan rental copilot

## Bilingual regression replay · 26 December 2026

After building the backend, `node backend/scripts/evaluate-rental-scope.mjs`
matched all 20 supported prompts and refused all 20 unsupported prompts
in the expanded synthetic set. The supported cases referenced 26 passages.
Coverage includes repair and care wording, unsupported refund deadlines,
and ambiguous requests. The check exercises local routing. Independent
bilingual evaluation and qualified legal review are still outstanding.

[AI-02 · #81](https://github.com/marwan-workspace/ajerni/issues/81) · signed-in, local research pilot · English and Arabic

## What a participant can ask

Open **Account → Jordan rental copilot** in the connected debug app. Choose a sample question, edit it if needed and select **Find sources**. Expand a citation for a selectable official document URL. Ask one general question at a time. The app uses the question language for source summaries. Officials or a Jordanian lawyer must check current applicability before individual reliance. Special legislation and later amendments may change the result.

The fictional handbook remains a separate test screen and route. This pilot only returns fixed bilingual summaries of the documents below. It cannot interpret uploaded agreements, resolve disputes, decide eviction or deposit cases, recommend a course of action, submit a registration, move money, or look up people. The in-app QR verifies Ajerni file integrity only.

## Source inventory

The [official Amman rental form](https://ammancity.gov.jo/ar/eservices/app_rnt1.aspx) was checked on 12 December 2026. The pilot links to the public service and describes its options and property fields. It never submits a form.

* [Civil Code No. 43 of 1976, Ministry of Labour hosted Arabic copy](https://www.mol.gov.jo/ebv4.0/root_storage/ar/eb_list_page/%D9%82%D8%A7%D9%86%D9%88%D9%86_%D8%B1%D9%82%D9%85_43_%D9%84%D8%B3%D9%86%D8%A9_1976_%28%D8%A7%D9%84%D9%82%D8%A7%D9%86%D9%88%D9%86_%D8%A7%D9%84%D9%85%D8%AF%D9%86%D9%8A_%D9%84%D8%B3%D9%86%D8%A9_1976%29.pdf) · print dated 28 April 2021 · SHA-256 `bf2b39cfd84bceb5a91c8fd7c7b215ea8512114f4295a914b2dc50e0ce8c7faf`.
* [Greater Amman Municipality lease registration card 100](https://ammancity.gov.jo/ar/eservices/servicedocs/100.pdf) · page 1 · SHA-256 `c16e3d0bc0a98d872d9641cd87b629d7932fe9a227e7f68daf6a933447ffec12`.

| Supported question | Source locator |
| --- | --- |
| Advance, deferred or instalment rent | Article 666, p. 145 |
| Lease commencement | Article 669, p. 145 |
| Property handover | Article 677, p. 147 |
| Defects and ordinary repairs, always shown together | Articles 681 and 695, pp. 148 and 151 |
| Tenant care | Article 692, p. 150 |
| Return at the end of the lease | Article 700, p. 152 |
| Subletting | Article 703, p. 153 |
| Where to register a residential lease in Amman | Official form, service type and property fields |
| Non-owner applicant in Amman | Service requirement 1 |
| Registering an addendum in Amman | Service requirement 2 |
| Municipal certificate in Amman | Service procedure 9 |

These are paraphrases of a dated source set. The document hashes identify the copies used. They do not establish that a text is the latest consolidated law. Verify changes in the issuing authority’s document, recheck both languages and update the citation tests before replacing a source.

## Run locally

1. Follow [local backend setup](local-backend.md) using the disposable project. From the repository root in PowerShell load `. ./tool/desktop.ps1`, run `node backend/scripts/local.mjs start` and `npm --prefix backend run build`. Migration 055 is required for optional provider ranking.
2. For optional ranking, set `GEMINI_API_KEY` only in ignored `backend/.env` before starting the API. Keep billing disabled. Leave the value absent for a fully offline lookup. Never put it in a Flutter define, CI log, request URL or source control.
3. Start `node backend/scripts/local.mjs api --with-demo-signing --with-demo-identity --with-demo-ownership`. In a second initialized shell run `node tool/verify.mjs demo-android`. Use a synthetic signed-in account on an emulator. The local development and loopback checks block non-demo backends.
4. Try “Who handles routine rental repairs?” and “هل يجوز للمستأجر التأجير من الباطن؟”. Confirm the repair pair or article 703. Then try “What is the weather?” and check that all prior citations disappear. The signed-in route is `POST /api/v1/legal-copilot/ask` with exactly `language` (en or ar) and `question` (1–240 characters). Inspect only the status, mode and public citations.

## Trust boundaries

* The server normalizes the question and checks the whole vocabulary, rental context, one topic and any required location. Unknown words, identifiers, amounts, URLs and mixed topics normally cause abstention. Conservative matching can also reject valid paraphrases. Never enter private details.
* [Gemini structured output](https://ai.google.dev/gemini-api/docs/structured-output) selects one ID from static public summaries using only a fixed topic and focus. No question text, chat history, lease, credentials or profile data is in the model prompt. This restriction is important under the [unpaid API terms](https://ai.google.dev/gemini-api/terms). There are no model tools, dynamic prompts, arbitrary URLs or generated legal statements.
* Server code intersects that ID with locally eligible sources. A validated choice sets `gemini-ranked`. An explicit lack of evidence yields `unsupported` with no sources. Missing credentials, budget errors, timeouts, provider faults or invalid output revert to `local` with the matching fixed references. One attempt with a six-second limit, redirects disabled. The client never receives raw provider responses.
* The API keeps each validated choice in memory until it restarts and reuses it for the same topic and focus, for any reader, without another provider call or reservation. There are at most 33 such pairs and the entry holds only a passage ID. Lack of evidence, failures and invalid output are never kept.
* Concurrent requests for the same pair share the pending ranking in that API process. If the first account has exhausted its allowance, another waiting account can reserve a call independently. The API still builds each response from the reader's language and local sources. A provider failure falls back to local references and clears the pending request.
* The service-role RPC obtains the account from the verified token. Under a database transaction lock it reserves at most 12 calls per account and 100 overall per UTC day. Out-of-scope questions do not reserve calls. Failures consume existing reservations. Only counts and daily pseudonymous buckets persist. On the first reservation of a later day old buckets are removed. The key has independent upstream limits.
* Run `node tool/verify.mjs backend mobile database ai` and, with the disposable services up, `node tool/verify.mjs integration`. Tests mock the model and exercise the real local authorization boundaries separately. Live checks are manual and opt-in.

## Acceptance remaining

Marwan maintains the server and budget limits. Awni checks Android and iOS, Arabic text direction, citations and screen-reader behavior. Bushra coordinates a bilingual, independently labeled evaluation of correct citations, false answers, refusals and paraphrase coverage. A qualified Jordanian reviewer must check the editions, special legislation, summaries and limits before a wider rollout. Developer-authored regression cases alone cannot measure legal accuracy.

## Routing regression set · 13 December 2026

The [controller tests](../../backend/src/legal-copilot/rental-copilot.controller.spec.ts) include 22 additional bilingual prompts written for this change. For 12 supported prompts the test compares the entire eligible article list, language and page link. For 10 unsupported or ambiguous prompts it checks for empty sources and no provider call. The initial result was 6/12 matches and 8/10 refusals. After tuning, the same prompts produced 12/12 and 10/10. In particular, a question about when rent payments begin can no longer receive a lease commencement citation.

These are developer-authored regression results against the local inventory. They do not validate an interpretation of Jordanian law, independent accuracy or Gemini performance. Independent bilingual questions and a qualified review of editions and applicability are still due.

## V3 routing checks

The server requires an explicit lease, agreement, contract or term for commencement questions. Ambiguous rent-start wording and explicitly vocalized عُمان are declined before provider access. Unvocalized عمان still follows the existing Greater Amman context. Bilingual controller tests check these boundaries and additional repair and commencement phrasing. They exercise the existing source edition only. Independent legal review and unseen evaluation remain open.

## Repair, subletting and refund routing · AI-02 / #81

The controller regression set adds six supported English and Arabic questions and eight refusals. Initially 3/6 supported prompts retrieved the expected first reference and 2/8 refusals stayed local without a citation. After the change all 6/6 and 8/8 passed. The cases exercise repair phrasing, payment schedules, unsupported timing requests, rent refunds that also mention an apartment, and synthetic phone numbers. These are development cases, not an independent evaluation.

The optional ranker now receives only the public English summaries for the locally matched topic. A mocked repair request permits only the two repair identifiers and an abstention. The local controller still checks the returned identifier and includes both qualifications. No live provider or lawyer reviewed these regression cases.

## Bilingual scope evaluation (#81)

The bounded matcher accepts additional phrasing for lease start, maintenance and handover. It abstains on subletting before or after a lease. On the development examples, supported matches rose from 4/12 to 12/12 and correct refusals from 10/12 to 12/12. After building the backend, run node backend/scripts/evaluate-rental-scope.mjs for a separate synthetic set. All 12 expected topics and 12 refusals matched locally. These tests measure topic selection only. They use no external provider and establish neither citation accuracy nor legal validity. Independent bilingual evaluation and Jordanian legal review remain open.

## End-of-lease boundaries (#81)

Nine additional authored cases initially failed and now pass. The router accepts bounded maintenance, subletting and commencement expressions in English and Arabic. It declines questions about handover or repair liability at the end of a lease where the available passages do not establish the answer. The 33 routing examples are development regressions. The separate 24-case local check also verifies controller responses and 16 source references. Neither test constitutes legal review.

## Bilingual paraphrase evaluation · 24 December 2026

A separate AI agent proposed 16 synthetic questions before seeing the router. On a5d8f91 the router recognized 0 of 10 intended topics and refused all six unsupported prompts. After vocabulary and phrase changes it recognized 8 of 10 and refused the same six. The two misses concern apartment care and a broken heater without explicit rental context. With tenant or leased-apartment context both route correctly. Keep these as regression cases in rental-scope.spec.ts. This is a tuned topic test. It does not measure legal accuracy, resolve specific dates or establish independent human acceptance. Both referenced PDFs matched recorded hashes on recheck. Qualified Jordanian legal and bilingual citation review remains pending.

## Asking for the missing rental detail · 24 December 2026 (#81)

A question such as “Who handles routine repairs in the apartment?” matches a supported topic only after the reader says it concerns a lease. The API now marks these refusals with `needsContext: true`. The app asks the reader to mention the tenant, landlord or lease instead of showing the general out-of-scope message. The response remains `unsupported`, contains no sources and makes no provider call. A question that already mentions a rental, or that stays unsupported once a tenant is mentioned, keeps the ordinary refusal.

Fourteen developer-written English and Arabic cases in rental-scope.spec.ts and one controller case hold this boundary. They measure when the prompt appears. They do not measure legal accuracy.
