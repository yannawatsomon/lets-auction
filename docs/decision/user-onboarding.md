# User onboarding

**Status:** Superseded (2026-11-29) · the pages and their code are removed

## Context

Every auction in Milestone 1 needs some protection against a winner who never pays, most of
all the invite-only English lots of 20M THB or more. The requirement draft
[`docs/design/user-onboarding.md`](../design/user-onboarding.md) describes a 4-step onboarding:
national ID and phone → occupation, income and experience → credit score → result and confirm.
It replaces the "no KYC" part of [`scope.md`](scope.md) and of
[`bidding.md`](bidding.md) (no deposit still holds there).
Tracked by the User Onboarding milestone (#15–#21, #66).

**2026-11-28:** [`product-direction.md`](product-direction.md) changes who verifies identity and
what unlocks bidding. The score no longer decides who may bid, and since 2026-11-29 the code
follows: bidding asks for the account's right.

## Decisions

- **The 4-step onboarding is removed; nothing below describes the app any more.** What: the pages,
  the score, the national ID handling and the mock answers are gone; a mock identity step and
  right requests replace them. Why: the score decided nothing and the project is a class demo.
  Trade-off: the work is only in git history. If a national ID is ever collected again, the PDPA
  rules below apply to it. Alternative rejected: keeping the score as information for the admin.
  Source: yannawatsomon in chat, 2026-11-29, see
  [`product-direction.md`](product-direction.md).
- **The old pages gate nothing and stay off the live site.** What: `/user-onboarding` opens to any
  signed-in non-admin in development and test and answers 404 in production, until identity and
  asset verification is built on tables. Why: sign-up is public, and the pages keep a national ID
  unencrypted in process memory. Trade-off: nobody can try them on the live URL; this narrows the
  foundation design's "reachable for signed-in users". Alternative rejected: opening them live.
  Source: yannawatsomon approved the PR 3 plan in chat, 2026-11-29.

- ~~**Every buyer completes onboarding; sellers and admins skip it.**~~ **Superseded
  (2026-11-28):** sellers verify identity too; admins have a separate account, see
  [`product-direction.md`](product-direction.md). Original: What: a buyer must reach
  `completed` before registering for a sealed event or being invited to an English lot.
  Browsing stays open. The rules in `bidding.md` still apply on top: register for sealed,
  invite + accept for English. Why: protects sellers on every auction type, not only the 20M THB lots.
  Trade-off: more friction before a buyer's first bid. Alternative rejected: English buyers
  only (sealed sellers stay unprotected); buyers and sellers (sellers don't need a credit
  check to list). Source: eyetanamas-max in chat, 2026-11-11.
- ~~**The credit grade decides which auctions a buyer can join.**~~ **Superseded
  (2026-11-28):** an admin checks proof of assets once and passing allows bidding, with no
  levels, see [`product-direction.md`](product-direction.md). Original: What: A → sealed and English;
  B, C, D → sealed only; E → no auctions yet. The grade decides who can be on the participant
  list: a buyer below the grade can't register (sealed) and the admin can't invite them
  (English, grade A only). It is checked at registration or invite, not on every bid. Why: ties the riskiest lots to the strongest profiles without a deposit.
  Trade-off: a fixed formula can exclude good buyers. Alternative rejected: a per-user bid limit
  (more rules in every bid check), pass/fail only (too coarse for 20M THB lots), admin-only
  information (no automatic protection). Source: eyetanamas-max in chat, 2026-11-11.
- **Score v1 is our own rule-based formula on a 0–100 scale.** What: computed on the server
  from the buyer's own answers, deterministic (same inputs → same score), stored with
  `score_version = 1`, a snapshot of the inputs and the reason for each part (table below).
  Shown to the user as a lets-auction score, never as a bank or bureau score. Why: the National
  Credit Bureau (NCB) only serves member financial institutions, so we can't get real credit
  data. Trade-off: self-declared data can be false. Alternative rejected: displaying on a
  300–900 scale like NCB (users could mistake it for a real NCB score). Source:
  eyetanamas-max in chat, 2026-11-11.
- **Income carries the most weight and tops out at 1M THB a month.** What: income 50,
  occupation 25, total experience 15, verified phone 10. Grade A (≥ 80) needs roughly 500,000
  THB a month or more. Why: English lots are rare items of 20M THB or more, so the top grade
  should mean a high income. Trade-off: steady low-income buyers top out at grade B–D. Source:
  eyetanamas-max in chat, 2026-11-11.
- **No phone OTP in Milestone 1.** What: the phone number is checked for format only;
  `phone_verified_at` stays empty, so the 10 OTP points are never awarded and the highest
  possible score is 90. Why: OTP needs an SMS provider (new gem, paid service, secrets).
  Trade-off: a fake number passes. Source: eyetanamas-max in chat, 2026-11-11.
- **A buyer can edit their answers and recalculate, at most 3 times in 30 days.** What: the
  same limit applies to every grade, including E. Editing step 2 after scoring requires a new
  score before confirming. ~~Editing step 1 also requires a new score.~~ **Changed
  (2026-11-12):** step 1 answers don't feed the score, so editing them never does, see the
  step 1 bullet below. Why: lets a buyer fix a mistake without letting them try answers until
  they reach grade A. Source: eyetanamas-max in chat, 2026-11-11.
- **Step 1 rules: consent first, ID locked after confirming, phone free to change.** What:
  the buyer ticks a consent box in step 1, before the national ID is first stored; consent
  is asked once and its time kept. After `completed` the national ID can't be changed by the
  buyer (an admin fixes mistakes); before that it can. The phone can change at any time and
  keeps the status. Two accounts may share a phone; only the national ID is unique. Step 1
  submits are capped at 10 an hour per buyer, because "used by another account" reveals that
  an ID is registered. Why:
  PDPA wants consent before collecting the ID; locking it stops one account switching
  identities; the phone isn't verified (no OTP) so uniqueness would prove nothing. Trade-off:
  a typo in the ID after confirming needs an admin. Alternative rejected: consent only at
  step 4 (the ID would be stored before consent). Source: eyetanamas-max in chat, 2026-11-12
  (#17).

- ~~**Grade A needs proof of income.**~~ **Superseded (2026-11-28):** everyone who wants to bid
  sends proof of assets for an admin to check, see
  [`product-direction.md`](product-direction.md). Original: What: a buyer whose score reaches grade A must attach
  proof of income before the admin can invite them to English lots. Why: income is
  self-declared and carries the most weight, and English lots are 20M THB or more. Trade-off:
  a file upload and an admin review step. Accepted: one of a salary slip, a 6-month bank
  statement or a salary certificate. Until the admin approves it the buyer is treated as grade
  B (sealed only, cannot be invited to English). Source: eyetanamas-max in chat, 2026-11-11.

- **National ID is handled as sensitive personal data (PDPA).** What: encrypt it with Active
  Record Encryption; keep a one-way digest to enforce one ID per account without decrypting;
  add it to `filter_parameters` so logs show `[FILTERED]`; show only the last 4 digits in the
  UI (buyer and admin); record when the buyer gave consent; tests use generated fake IDs with
  a valid checksum, never a real person's. Why: a leaked ID is costly to the owner, and this
  repo and its tests are public. Trade-off: no search by full ID except through the digest.
  Source: eyetanamas-max in chat, 2026-11-11.
- **Money in satang.** What: store monthly income as satang `bigint`, like bid amounts in
  [`bidding.md`](bidding.md). Why: no rounding errors and one money rule across the app.
  Source: eyetanamas-max in chat, 2026-11-11.
- **Step 2 rules: income typed in baht, both experience fields, score answers reset the score.**
  What: monthly income is typed as a whole number of baht (0–1,000,000,000; commas and spaces
  allowed) and stored as satang; the score bands are applied by the system. Total experience
  is required (0–60 years) and feeds the score; years in the current job are optional and
  can't exceed it. Step 2 needs step 1 first. Changing occupation, income or total experience
  after `scored` or `completed` sends the buyer back to `employment_done`, so they need a new
  score and a new confirm before joining auctions again; changing only the current-job years
  keeps the status. Why: an exact figure can be checked against grade A proof of income.
  Trade-off: a typed figure invites rounding up. Alternative rejected: picking an income
  band (less to check against proof). Source: eyetanamas-max in chat, 2026-11-12 (#18).
- **Step 3: the buyer presses "calculate" on its own page; every calculation counts toward
  the limit.** What: step 3 shows the answers that feed the score and the tries left ("x of 3
  in 30 days", a rolling window counting every calculation, the first one included), then a
  button. Scoring is allowed only at `employment_done`, so an unchanged profile can't burn a
  try; the result shows the score, grade and points per part. The check and the append run
  under one store lock so two clicks can't both pass the limit. Why: the buyer sees what the
  score is based on before spending a try. Trade-off: a buyer who gets the first score
  wrong has 2 retries in that window, not 3. Alternative rejected: scoring automatically when
  step 2 is saved (every step 2 save would use a try). Source: eyetanamas-max in chat,
  2026-11-12 (#19).
- **Step 4: review, declare the answers true, confirm; then a success page.** What: step 4
  shows the score, points per part and what the grade unlocks; the buyer must tick "the
  information I gave is true" before confirming (time kept as `confirmed_at`). Only `scored`
  buyers can confirm; grade E can confirm too, and its success page says it can't bid yet
  and links back to step 2 to re-score. After confirming the same URL shows a success page
  with a link to the catalog. Why: income is self-declared, so the buyer states it is true;
  consent to collect data was already given in step 1. Trade-off: one more click. Source:
  eyetanamas-max in chat, 2026-11-12 (#20).
- **Build on mock data first; no database tables yet.** What: `UserOnboarding` (ActiveModel)
  and `CreditAssessment` (immutable `Data`) live in `OnboardingStore`, an in-memory store
  seeded from `db/mock/user_onboardings.yml` with one fake buyer per grade A–E and one who
  hasn't started. A restart resets it. Encryption and the national ID digest apply when the
  tables land; until then only fake IDs exist. Why: the user wants the flow working before
  touching the database, like bidding's mock users and items. Trade-off: data is lost on
  restart and each process has its own copy. Alternative rejected: storing answers in the
  browser session (the national ID would sit in a cookie). Source: eyetanamas-max in chat,
  2026-11-11 (#16).

## Rules / examples

Score v1 (`score_version = 1`):

| Part | Max | Bands → points |
|---|---|---|
| Monthly income (THB) | 50 | ≥ 1,000,000 → 50 · 500,000–999,999 → 42 · 200,000–499,999 → 34 · 100,000–199,999 → 26 · 50,000–99,999 → 18 · 15,000–49,999 → 10 · 1–14,999 → 4 · 0 → 0 |
| Occupation | 25 | government / state enterprise → 25 · private employee → 21 · business owner → 17 · retired → 13 · freelancer → 10 · student / other → 4 |
| Total work experience | 15 | ≥ 10 years → 15 · 5–9 → 11 · 2–4 → 7 · < 2 → 3 |
| Phone verified by OTP | 10 | 0 in Milestone 1 (no OTP) |

The "Can join" column is superseded (2026-11-28) and describes the earlier code only.

| Grade | Score | Can join |
|---|---|---|
| A | ≥ 80 | sealed + English (needs approved proof of income and an admin invite; before approval: sealed only) |
| B | 65–79 | sealed |
| C | 50–64 | sealed |
| D | 35–49 | sealed |
| E | < 35 | nothing yet; may edit and recalculate |

Examples: private employee, 1,000,000 THB, 10 years → 50 + 21 + 15 = 86 → A. Government
officer, 500,000 THB, 10 years → 42 + 25 + 15 = 82 → A. Private employee, 200,000 THB, 10 years
→ 70 → B. Private employee, 30,000 THB, 3 years → 10 + 21 + 7 = 38 → D.

## Open questions

- Proof of income: file types and size limit, and how long we keep the files.
- Does a score expire (e.g. redo onboarding every 12 months)?
- How long do we keep the national ID after an account is closed (PDPA retention)?
- Do we collect name and date of birth to match the ID card? There is no public DOPA API to
  verify the ID, so only the checksum is checked.
- Deposit for the 20M THB English lots is still open in [`scope.md`](scope.md).
