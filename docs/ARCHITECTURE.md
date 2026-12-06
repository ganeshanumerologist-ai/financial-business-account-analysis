# FinIntel — Architecture

| Field | Value |
|---|---|
| Version | 2.2 |
| Date | 2026-11-08 |
| Status | Implemented through Build 0.22 |
| Decision | **Option A** — Next.js (TypeScript) + FastAPI (Python), approved 2026-10-24 (D-001) |

---

## 1. Stack

| Layer | Choice | Version (target) | Why |
|---|---|---|---|
| Frontend | Next.js (App Router) + TypeScript | 15.x / TS 5.x | Component UI, high-DPI vector rendering, future report density, spec §20 fit |
| Styling | Plain CSS modules + design tokens (no heavy UI kit) | — | Full control over the light electric-blue/cyan workspace family and four per-user palettes; avoid licensing and bloat |
| Charts | Apache ECharts | 5.x | Maintained, canvas/SVG, crisp at 4K, large datasets |
| Backend | FastAPI | 0.11x | Typed API, automatic OpenAPI, Python ecosystem for finance logic |
| Validation | Pydantic v2 | 2.x | Strict schemas, decimal support |
| ORM / SQL | SQLAlchemy 2.x + Alembic | 2.x | Explicit transactions, migrations |
| Database | SQLite (Phase 1) → PostgreSQL (production path) | — | Zero-install now; PostgreSQL-ready schema, no SQLite-only SQL |
| Password KDF | Argon2id (`argon2-cffi`) | — | Current best practice, no external service |
| Sessions | Server-side session table + opaque cookie | — | Revocable, no JWT-in-localStorage risk |
| Tests | pytest (+ Hypothesis later), Vitest/Playwright at Phase 6 | — | Deterministic finance tests are the release gate |

Runtime note: `$env:USERPROFILE\node-portable\node-v20.20.2-win-x64` (Node 20.20.2 / npm 10.8.2) and `$env:USERPROFILE\git-portable` (git 2.56.0). Neither is on `PATH`; a `dev.ps1` bootstrap will set it per session.

---

## 2. Component view

```
┌──────────────────────────────────────────────────────────────┐
│  Browser (desktop / tablet / mobile)                          │
│  Next.js UI — server components + client islands              │
└───────────────────────────┬──────────────────────────────────┘
                            │ HTTPS (local: http://localhost)
                            │ credentials: session cookie
┌───────────────────────────▼──────────────────────────────────┐
│  Next.js server (port 3000 in dev)                            │
│  • renders pages, holds no secrets                            │
│  • calls backend with the user's session cookie               │
└───────────────────────────┬──────────────────────────────────┘
                            │ JSON /api/v1
┌───────────────────────────▼──────────────────────────────────┐
│  FastAPI app (port 8000)                                      │
│  ┌────────────┐  ┌──────────────┐  ┌──────────────────────┐   │
│  │ Auth       │  │ Authorisation│  │ Domain services      │   │
│  │ sessions   │→ │ tenant+role  │→ │ (Phase 2+: ledger,   │   │
│  │ CSRF       │  │ policy gate  │  │  invoicing, stock)   │   │
│  └────────────┘  └──────────────┘  └──────────┬───────────┘   │
│         │                                      │              │
│  ┌──────▼──────────────────────────────────────▼───────────┐  │
│  │ Data access layer — every query takes tenant_id         │  │
│  │ SQLAlchemy 2.x · explicit transactions                  │  │
│  └──────────────────────────┬──────────────────────────────┘  │
└─────────────────────────────┼─────────────────────────────────┘
                              │
                   ┌──────────▼───────────┐      ┌──────────────┐
                   │ SQLite (WAL) Phase 1 │      │ Backup store │
                   │ → PostgreSQL prod    │─────▶│ ./backups    │
                   └──────────────────────┘      └──────────────┘
```

---

## 3. Request flow with tenancy enforcement

1. Request arrives with session cookie.
2. `resolve_session()` → user, membership list, active tenant.
3. `require_permission(permission, tenant_scope)` → 403 if not allowed.
4. Handler calls a service with an explicit `TenantContext` object.
5. Repository methods require `TenantContext` and inject `tenant_id` into **every** query — there is no code path that queries a tenant table without it.
6. Response is serialised from a schema that contains no other tenant's identifiers.

Defence in depth: application-level scoping now, **PostgreSQL Row-Level Security planned** for production (`SET LOCAL app.tenant_id`). The file DB cannot enforce RLS, so Phase 1 compensates with a single repository entry point plus tests that attempt cross-tenant reads.

---

## 4. Proposed repository layout

```
/
├── apps/
│   ├── web/                 # Next.js front end
│   │   ├── app/             # routes (App Router)
│   │   ├── components/
│   │   ├── lib/             # api client, auth helpers
│   │   └── styles/          # tokens, modules
│   └── api/                 # FastAPI back end
│       ├── app/
│       │   ├── main.py
│       │   ├── core/        # config, security, tenancy, errors
│       │   ├── models/      # SQLAlchemy
│       │   ├── schemas/     # Pydantic
│       │   ├── services/    # domain logic (no HTTP)
│       │   ├── api/v1/      # routers
│       │   └── db/          # session, repositories
│       ├── migrations/      # Alembic
│       └── tests/
├── docs/
├── scripts/                 # dev.ps1, backup, restore-verify
└── .github/                 # CI later (no auto-push)
```

---

## 5. API conventions

- Base path `/api/v1`, JSON only, UTF-8.
- Error envelope: `{"error": {"code": "TENANT_FORBIDDEN", "message": "...", "fields": {...}, "correlation_id": "..."}}`.
- Never leak stack traces or SQL; log them server-side with the correlation ID.
- Idempotency: `Idempotency-Key` header required on document-creating endpoints (Phase 2+).
- Pagination: cursor-based for ledgers, `limit` + `after`; page-based only for small reference lists.
- Dates: ISO 8601; all timestamps stored UTC; business dates stored as `DATE` in the tenant's timezone context.

---

## 6. Frontend architecture

- Server components for data-heavy pages; client islands only for interactivity (filters, forms).
- Design tokens live in `THEME_CSS`: page/surface, neutral charcoal ink `#212529`, primary/strong/soft/pale/line/ink, chart colours, success and danger. Four light palettes are available — Ocean Blue (default), Emerald Green, Royal Violet and Warm Sunset. The signed-in `<html>` carries `data-theme`, the topbar is white and no app palette uses navy.
- A user's palette is stored in `user.theme` (additive column, default `ocean`) and changed only from **Settings → Appearance** through `POST /preferences/theme`; the save is CSRF-protected and audited as `user.theme_updated`. A non-sensitive `ui_theme` cookie keeps the chosen palette on the sign-in page. Printed invoices and statements use the same theme tokens through `THEME_CSS` + `PRINT_CSS`. The public landing page has separate `LANDING_THEMES` dark tokens and its own compact picker; it reads the same cookie, sets it through a validated `/home?theme=` redirect, and never reads `user.theme` or tenant data. `Vary: Cookie` and a revalidating cache header keep the themed page correct.
- Typography scale with a minimum 16 px body, 1.5 line-height; contrast checked to WCAG AA.
- Charts: ECharts with `devicePixelRatio` respected → sharp on 4K/8K, no raster backgrounds.
- No city photography, no unverifiable statistics (spec §4, §5; defects B-004, B-005).
- States required on every data view: loading, empty, error, permission-denied, offline/stale.

---

## 7. Security architecture (summary — detail in `docs/SECURITY_PLAN.md`)

| Concern | Approach |
|---|---|
| Passwords | Argon2id, per-user salt, pepper from env, configurable cost |
| Sessions | Opaque 256-bit token, hashed at rest, HttpOnly/Secure/SameSite=Lax, 30 min idle + 12 h absolute |
| CSRF | Double-submit token bound to session, required on mutating requests |
| Authorisation | Permission strings (`ledger.post`, `export.report`) checked server-side |
| Tenancy | `TenantContext` required by repositories + RLS plan |
| Secrets | `.env` (git-ignored) + `.env.example` documented; no defaults for production |
| Audit | Append-only `audit_log` with actor, tenant, action, target, result, IP, UA |
| Backups | Local encrypted archive + restore drill; off-site in Phase 10 |

---

## 8. Environments

| Env | Purpose | Database | Notes |
|---|---|---|---|
| dev | Local development | SQLite file | `dev.ps1` sets `PATH`, starts both apps |
| test | Automated tests | In-memory/temp SQLite or per-test file | Isolated per test, no shared state |
| prod | Not built yet | PostgreSQL | Requires Phase 10 readiness + owner approval |

---

## 9. Key trade-offs (recorded honestly)

| Decision | Benefit | Cost / risk |
|---|---|---|
| SQLite first | Zero install, fast start, real transactions | No RLS, single-writer concurrency; must migrate before multi-user |
| Two languages (TS + Python) | Best UI + best finance libraries | More setup; contract drift risk → mitigated by generated OpenAPI types later |
| No UI kit | Exact brand control, no bloat | More hand-built components; slower Phase 6 |
| Server-side sessions | Revocable, simple to reason about | Needs a session table and cleanup job |
| Python 3.14 | Already installed | Some packages may lag; fallback to a 3.12 portable build if wheels are unavailable |

---

## 10. What is deliberately NOT designed yet

Ledger schema details beyond the outline, tax/GST rules, offline sync protocol, AI grounding pipeline, and reporting query engine. Designing them now would be speculation; they get their own architecture pass in their phase, with tests.

---

## 11. Phase 1 build order (approved scope only)

1. `dev.ps1` bootstrap + repo skeleton (no features).
2. Config + secrets loader + error envelope + correlation IDs.
3. Database models, migrations, tenant/user/membership/role/session/audit tables.
4. Auth: register, login, logout, session rotation, password policy.
5. Authorisation: permission catalog, role matrix, dependency guards.
6. Tenant context plumbing + cross-tenant tests.
7. Audit logging.
8. Backup script + **restore-verify** script + drill.
9. Test suite + evidence in `docs/TEST_RESULTS.md`.
10. Stop, report, wait for owner approval before Phase 2 (accounting core).


---

## 11. Implementation status (current Build 0.22)

| Module | Responsibility | State |
|---|---|---|
| `app/money.py` | integer paise, half-up rounding, largest-remainder allocation | Implemented, tested |
| `app/db.py` | schema, chart of accounts, per-tenant sequences, WAL connection, analytics views | Implemented, tested |
| `app/accounting.py` | posting, reversals, invoicing, ledger, TB, P&L, balance sheet, customer statements | Implemented, tested |
| `app/analytics.py` | read-only metric registry, actuals snapshot, monthly series, breakdowns, API payloads | Implemented, tested |
| `app/opening_import.py` | bulk opening-balance CSV parsing, preview/validation and all-or-nothing posting | Implemented, tested |
| `app/xlsx_import.py` | safe `.xlsx` to neutral CSV conversion for existing import validators | Implemented, tested |
| `app/excel.py` | real `.xlsx` actuals workbook, native charts, KPI paise trace | Implemented, tested |
| `app/bi.py` | static Power BI import ZIP, facts/dimensions, manifest, Power Query starter | Implemented, tested |
| `app/insights.py` | deterministic grounded observations with basis, metric keys and drill-down | Implemented, tested |
| `app/reports.py` | Report Library catalogue and deterministic management reports (cash flow, ratios, comparison, registers, activity, working capital, sales/customer, supplier/return, stock and credit-limit reports) | Implemented, tested |
| `app/budgeting.py` | monthly budget planning, audit-safe upsert/delete and R-901 budget vs actual | Implemented, tested |
| `app/advanced.py` | additive dimension, dimension-budget, batch/expiry and production-order registers with audit events; no journal or stock posting | Implemented, tested |
| `app/security.py` | scrypt hashing, sessions, CSRF token, RBAC, tenant authorisation, lockout | Implemented, tested |
| `app/server.py` | HTTP routing, server-rendered UI, cookie/CSRF handling | Implemented, HTTP-tested |
| `app/demo.py`, `scripts/seed_demo.py` | synthetic demo books | Implemented |
| `dev.ps1` | test → seed → run | Implemented |

### 11.1 Analytics contract (Build 0.11)

`app/analytics.py` is read-only. It exposes 19 actual-only metrics from existing deterministic
functions and the `v_analytics_journal` / `v_analytics_monthly` views. `/api/v1/analytics/catalog`
and `/api/v1/analytics/overview` require a signed-in member with `report.view`, are tenant-scoped
and return `no-store` JSON. `/reports/analytics` is the pilot screen. Build 0.12 adds an Excel
workbook, a static Power BI ZIP, a local ECharts view and deterministic grounded insights, all
consuming the same actuals contract; there is still no cache or second ledger. No generative AI
provider and no Power BI Service dataset are connected. Every future adapter must reconcile to
these totals.

Deviations from the original plan, both recorded in `docs/DECISION_LOG.md`:

1. **D-007** — runtime is the Python standard library plus SQLite, not FastAPI + Next.js,
   because PyPI is unreachable on this machine. The schema and service boundaries are
   framework-neutral so the API can be wrapped later.
2. **D-008** — accounting features ship in the same slice as the security foundation, but
   every posting still passes tenant authorisation and writes an audit record.

Not yet implemented from Phases 1–6: automated backup + restore drill, payment/receipt
posting, purchases/AP, credit notes in the UI, GST returns, exports, multi-user admin UI,
PostgreSQL deployment, and the React front end.


---

## 12. Implementation status (2026-10-24, Build 0.2)

The transaction model is now complete for the SME bookkeeping loop:

```
customer ?? invoice ??? AR ?? receipt ??? cash/bank
              ?            ?
              ? credit note? (revenue + GST reversed, stock returned at cost)

vendor ?? bill ??? AP ?? vendor payment ??? cash/bank
            ?
            ? inventory in at weighted-average cost (or purchases for non-stock items)
```

| Concern | Implementation |
|---|---|
| Atomicity | Invoice, bill, receipt/payment, credit note and reversal each run in one `BEGIN IMMEDIATE` transaction. `post_journal` detects an open transaction and uses a savepoint instead of nesting. |
| Idempotency | Document tables and journal entries carry `idempotency_key`; lookups happen before validation so replays return the original document. |
| Allocation | `payment_allocation` links a receipt/payment to invoices/bills; outstanding = document total ? allocated ? credit notes. Over-allocation is rejected inside the same transaction. |
| Stock valuation | Perpetual, weighted average: `new_cost = (old_qty*old_cost + taxable*1000) / (old_qty + qty)` in milli-paise, half-up. Only `track_stock` items move. |
| Returns | Credit note reads invoice lines, validates remaining returnable quantity, reverses revenue by item `revenue_code`, reverses output GST by place of supply, and restores stock at current cost. |
| Ageing | Derived from outstanding balances and document dates; buckets current / 31-60 / 61-90 / 90+. |
| GST | Working summary from GST control accounts plus sales/purchase registers. Explicitly not a filed return. |
| Backup | `app/backup.py` online backup + four checks (integrity, foreign keys, balanced journals, row counts) before a run is marked verified. |
| UI | Grouped navigation (Dashboard / Transactions / Entries / Books / Reports / Masters / Settings); the Reports panel uses nested group submenus with a viewport-limited scroll area so its long report list does not overflow the page; the Ledger hub lists every account and opens its full posted ledger, while Cash/Bank/Journal entry pages stay separate; every list links to its source document. A shared `charting.py` helper renders local ECharts from the same actuals shown in the tables; forecast charts use a dashed line and dotted bounds and never mix into actual totals. |

Known architectural limits: single-process HTTP server, SQLite single-writer, no background
jobs, no PDF renderer, no bank-feed integration. These are deployment decisions, not
accounting shortcuts.


## 13. Implementation status (2026-10-24, Build 0.3)

### 13.1 Business profile and additive migration

`tenant` now stores the details a GST invoice needs: legal name, GSTIN, GST state code and
state name, address, city, PIN, phone, email, bank name/account/IFSC and invoice terms.
`customer` stores a billing address. `db.init_db` runs an idempotent `_ensure_columns`
migration (`ALTER TABLE ... ADD COLUMN` only); no table is dropped or rewritten and existing
rows are preserved. Fresh databases get the same columns from the base schema.

Settings are edited at `/settings` and require the `tenant.manage` permission (owner role).
Every change is audited as `tenant.settings_updated`. Validation covers GSTIN, GST state,
PIN code, email and IFSC.

### 13.2 Print-ready tax invoice

`GET /invoices/<id>/print` renders a standalone A4 HTML document (no application shell) with
its own `PRINT_CSS`:

- seller identity/GSTIN/address/contact, buyer identity/GSTIN/state, invoice number/date,
  place of supply, reverse charge
- per-line HSN/SAC, quantity, rate, discount, taxable value, GST rate and CGST/SGST or IGST
- rate-wise totals, round-off, invoice total, amount in words (Indian numbering)
- bank details, terms and signature block
- a `window.print()` button; users choose "Save as PDF" in the browser

Per-line CGST/SGST allocation is derived from the invoice tax total with a largest-remainder
style correction, so `sum(line CGST) + sum(line SGST) == invoice tax` exactly, including
odd-paise invoices. Inter-state invoices put the whole line tax in IGST.

The print view uses the same tenant-scoped invoice query as the detail page, so a foreign
invoice id returns 404.

### 13.3 GSTR-1 style working export

`accounting.gstr1_data(conn, tenant_id, from, to)` prepares:

- **B2B** - registered buyers, one row per invoice per rate; invoice value appears once per
  invoice (first rate row) to avoid double counting
- **B2CS** - unregistered buyers aggregated by place of supply and rate
- **HSN** - item HSN/SAC + rate, quantity, taxable value, CGST/SGST/IGST and total value
- **Credit notes** - `CDNR` (registered) / `CDNUR` (unregistered), with GST split by the note's
  place of supply
- document counts and warnings (missing supplier GSTIN, B2C invoices, missing HSN)

`/export/gstr1.csv` writes one UTF-8-BOM CSV with a `Section` column and `TOTAL` / `CN TOTAL`
rows. `/export/gstr1.json` writes `finintel-gstr1-working-v1` with amounts as exact INR
decimal **strings** (no binary floats) plus `amount_unit`, `note` and `warnings`. Neither file
claims to be an uploaded or filed return.

### 13.4 Deliberate limits

- No PDF library, no GST portal integration, no official GSTR-1 schema claim.
- Settings are owner-only; admin/manager roles can view but not change them.
- Credit notes are reported at document level in GSTR-1 (rate-wise credit-note rows are a
  later refinement).

## 14. Implementation status (2026-10-24, Build 0.4)

### 14.1 Debit notes / purchase returns

`accounting.create_debit_note` mirrors `create_credit_note` on the purchase side:

- requires a reason and at least one bill line; the bill must be posted
- reverses the line's taxable value (discount apportioned by quantity) and input GST
  (CGST/SGST for intra-state, IGST for inter-state, using the bill's place of supply)
- debits Accounts Payable and credits Inventory (stock items) or Purchases (non-stock items)
  plus the input GST accounts
- takes stock out at the original bill value and restates the weighted-average cost from the
  remaining inventory value; a negative restatement is blocked with `COST_UNDERFLOW`
- blocks returns above the unreturned quantity (`OVER_DEBIT`) and above available stock
  (`INSUFFICIENT_STOCK`); a paid bill can still be returned, leaving a vendor credit
- is idempotent, uses the `DBN-00001` sequence, and writes `debit_note.create` to the audit log

`bill_outstanding` subtracts posted debit notes, so bill status, AP ageing and vendor balances
agree. The vendor statement reports payments and debit notes separately.

### 14.2 Bank reconciliation

`app/bank.py` adds `bank_import` and `bank_statement_line`. The flow is:

1. parse a CSV (`Date`, `Description`, `Reference`, `Debit`, `Credit`, optional `Balance`;
   or `Amount` + `Dr/Cr`; or `Withdrawal`/`Deposit`), accepting ISO, `DD/MM/YYYY`,
   `DD-MM-YYYY`, dotted and month-name dates
2. import idempotently; the unique key is `(tenant, bank account, SHA-256 row hash)`
3. suggest matches on the bank account's posted journal lines with the exact signed amount
   and a date difference of at most 7 days (reference matches rank first)
4. auto-match only when the best candidate is unique; ties stay for manual review
5. manual match/unmatch; matching validates tenant, account, posted status, amount equality
   and one-to-one use of the ledger line
6. report statement net, ledger net, matched/unmatched amounts, opening/closing ledger
   balance, latest statement balance and the difference

Permissions: `bank.reconcile` (owner/admin/manager/accountant) and `debit_note.create`
(owner/admin/manager/accountant). Audit events: `bank.import`, `bank.match`, `bank.unmatch`,
`bank.auto_match`, `debit_note.create`. Matching never writes a journal entry; the ledger stays
the single source of truth.

### 14.3 Deliberate limits

- No partial-amount or one-to-many bank matching; no auto-posting of bank charges/interest.
- No GSTR-2/2B purchase reconciliation; GSTR-3B was added in §15.
- Manual CSV/`.xlsx` import is implemented; bank API feeds and cheque printing remain future work.

## 15. Implementation status (2026-10-24, Build 0.5)

### 15.1 GSTR-3B working summary

`accounting.gstr3b_data(conn, tenant_id, month)` returns a month-scoped preparation view:

- **3.1 outward supplies** - taxable value and IGST/CGST/SGST from posted invoices, less posted
  credit notes. Gross invoice and credit-note figures are retained separately for reconciliation.
- **4. Eligible ITC** - purchase-bill GST as ITC gross, debit-note GST as ITC reversal, and the
  net. CGST/SGST vs IGST follows the bill's place of supply.
- **5. Payment of tax** - head-wise output tax, ITC available, ITC utilised, cash payable and
  ITC balance. Set-off is head-wise only; a negative head is carried forward, not cross-utilised.
- **Reconciliation checks** - GSTR-1 net taxable/output tax/credit-note tax, document output tax
  vs the output-tax ledger, document ITC vs the input-tax ledger, and bill GST minus debit-note
  GST vs ITC. Every check exposes expected, actual and difference so a mismatch is visible.
- **Warnings** - missing buyer GSTIN/B2C grouping, missing HSN, negative output heads, ITC
  reversal in excess of available ITC, and any failed reconciliation check.

The route is `/reports/gstr3b?month=YYYY-MM`; CSV is `/export/gstr3b.csv?month=YYYY-MM`
(permission `report.export`). The page is explicitly labelled a working aid, not a filed return.

### 15.2 Deliberate limits

- No GST portal upload, official GSTR-3B JSON, challan or acknowledgment.
- No cross-utilisation of IGST credit against CGST/SGST; no RCM, zero-rated, nil/exempt or
  import-ITC modelling. GSTR-3B itself does not consume GSTR-2B; a separate working comparison
  on the GSTR-2B page shows the monthly gap.
- Ledger checks compare document tax with the tax control accounts. A manual GST payment or
  adjustment posted to those accounts will show as a difference for review, not be auto-corrected.

## 16. Implementation status (2026-10-25, Build 0.8)

### 16.1 Team invitations, roles and business switching

`security.py` adds `member_invite`, invite creation/acceptance/revocation, member listing, role
changes and status changes. Invite tokens are random bearer secrets; only SHA-256 hashes are
stored. New emails create a password (12+ characters); existing FinIntel users verify their
current password. Acceptance runs in one `BEGIN IMMEDIATE` transaction so a failed membership
insert cannot leave an orphan user. Suspending/removing a member revokes all that member's
sessions; the owner role is protected and self role/status changes are rejected.

Routes: `GET /users`, `POST /users/invite`, `POST /users/role`, `POST /users/status`,
`POST /users/invite/revoke`, `GET/POST /invite/<token>`, `GET /businesses`, `POST /switch`.
Invite pages are public but token-scoped, `noindex` and `Cache-Control: no-store`. The business
switcher only offers active memberships and changes the session's active tenant after a fresh
membership check.

### 16.2 Shareable statement print views

`sharing.py` creates a share row scoped to tenant, party type, party ID and date range. The
random token is shown once and only its hash is stored. `GET /share/statement/<token>` resolves
the share, rejects revoked/expired/inactive-business links, increments the view count, computes
the current statement from posted journals, and returns a standalone A4 print page. The page has
no authenticated navigation, internal IDs or other-party data; headers are `noindex, nofollow`
and `Cache-Control: no-store`. Owners/admins/managers/accountants can create shares from the
customer/vendor statement page (`statement.share`), choose 7/30/90 days, and revoke any active
link. The page is public by design; possession of the link is the access right.
The public page accepts `?lang=en` or `?lang=hi` and shows a visible English/हिंदी
switch without a login. Hindi mode formats statement money with Devanagari digits
and uses Hindi amount-in-words; the invoice print follows the same language rule.

### 16.3 GSTR-2B working reconciliation

`gstr2b.py` parses a working CSV (with a preamble tolerated), validates GSTIN/date/amounts,
deduplicates by SHA-256, and imports rows in one transaction. A new import for a month marks the
previous import `superseded` but never deletes history. Reconciliation matches 2B lines to posted
purchase bills by supplier GSTIN and normalised invoice number, classifies each line as
`matched`, `mismatch`, `missing_in_books` or `missing_in_2b`, stores the result for review, and
builds warnings for duplicate invoice numbers and multiple matching bills. The page is
`/gstr2b?month=YYYY-MM`; CSV is `/export/gstr2b.csv?month=YYYY-MM`. It never edits bills, posts
ITC or files a return. GSTR-2B is a working aid, not the portal's official schema.

### 16.4 ITC review and GSTR-3B comparison

`gstr2b_review` stores one current review row per 2B line: `open`, `follow_up`, `itc_hold` or
`accepted`, a 500-character note, actor and timestamp. Missing rows read as `open`; only the
active import can be reviewed, and every save is audited with the previous and new state. The
GSTR-2B page shows the review state and an inline form (permission `gst.reconcile`), plus summary
counts and tax by state. `itc_comparison()` reads the month's GSTR-3B working data and compares
its eligible ITC (net of debit notes), gross ITC and debit-note reversal with GSTR-2B ITC. The
difference, matched/mismatch/missing amounts and review holds are displayed and exported; no amount
is posted, netted off or forced to zero. Review states are working-paper annotations only.

### 16.5 Public home page and loopback demo

`server.landing_page()` is a standalone public document served at `GET /` when no session exists
and at `GET /home` always. It uses a dark hero with slightly lighter navy tones, inline SVG
cityscape art and a labelled synthetic dashboard preview. It mirrors the reference layout:
dashboard navigation, hero, six feature cards, five reasons and a trust strip. It does not read
tenant data or include the workspace stylesheet. A compact palette button in the header offers four
**dark** landing variants - Ocean, Emerald, Violet and Sunset - through `/home?theme=<key>`; the
server validates the key, sets the non-sensitive `ui_theme` cookie and redirects, and invalid values
fall back to Ocean. This page-level choice does not write `user.theme`. Signed-in `GET /` renders
the dashboard with a white topbar, neutral charcoal ink and one of the four per-user light palettes;
no signed-in app chrome uses navy. The landing page stays dark in every variant and never follows
the workspace's light palette.

`GET /demo` is gated by `FININTEL_DEMO_AUTOLOGIN=1` and a loopback source check. It creates a
normal server session for `FININTEL_DEMO_EMAIL` through `security.create_session`, writes an
`auth.demo_login` audit event, and redirects to `/`. Disabled or non-loopback requests receive a
plain 404. `dev.ps1 -Demo` sets the flag; without it the runner removes the variable. This is a
local convenience, not a hosted authentication bypass.

### 16.6 Deliberate limits at Build 0.8

- No email delivery: invite and share links are copied and sent manually.
- No ownership transfer, per-permission editor or SSO.
- No official GSTR-2B JSON/portal integration, automated supplier follow-up, exception ageing or
  actual ITC claim/reversal posting. `itc_hold` is a workflow label, not a legal ITC reversal.
- No partial bank matching or auto-posting of bank charges/interest.
- The statement link is a bearer link: anyone with it can view that one statement until it
  expires or is revoked.
- `/demo` is loopback-only and must not be exposed on a public interface. It is a synthetic-data
  convenience, not a hosted demo account, SSO or signup flow.
- The home page follows the supplied visual reference, including its customer/uptime metrics, but
  those figures are marked `*` and footnoted as illustrative marketing values, not verified
  production claims. It has no customer logos or testimonials, and none of the reference metrics
  should be published as fact without evidence.

### 16.7 Account archive and merge (Build 0.11)

`account.status`, `archived_at`, `archived_by` and `merged_into_id` are additive columns. The
posting guard `_assert_accounts` now requires `status='active'`, so every posting path (invoice,
bill, receipt, payment, credit/debit note, manual journal and opening balance) rejects an archived
ledger before writing a line. Account selectors filter archived ledgers out of new postings, Bank
Book, opening import and product revenue choices; the ledger hub keeps them in a separate archived
list so history stays reachable.

`accounting.archive_account()` requires a reason and an all-time zero balance. It refuses system and
control codes, customer/vendor-linked ledgers (including legacy `customer.account_id` /
`vendor.account_id` pointers without an `account_profile` row) and income ledgers referenced by
products. It never posts a journal. `restore_account()` clears the archive metadata and writes
`account.restore`; it does not reverse a merge journal.

`accounting.merge_accounts()` validates active source/target, same accounting type, party
compatibility, bank-to-bank compatibility and no future-dated source activity. It computes the
source's net balance, posts one balanced `source_type='merge'` journal dated today to the target (with
the same `party_id` on both lines when the ledger is party-linked), verifies the source is zero, then
archives it with `merged_into_id`. A merge that needs a journal is blocked by a locked period in the
normal posting path. Products using the source income code and the customer/vendor account pointer
are repointed in the same transaction. The audit row stores the reason, source/target codes, transfer
amount, journal entry and repointing counts. The source's historical lines are never rewritten or
moved, and a merge is not a one-click undo; restore reopens the source but a balance correction
requires an explicit manual journal.

The UI adds one archive/merge page reached from the ledger profile card. It shows the all-time
balance, compatible targets, the archived/merged state and the restore form; existing ledger,
Cash Book, Bank Book and report layouts are otherwise unchanged. `tests/test_account_archive.py` and
`test_web.test_39` cover the service and HTTP paths.


## 17. Build 0.12: Excel, Power BI pack, ECharts and grounded insights (2026-10-28)

### 17.1 Bounded adapters over the ledger

The accounting engine remains the only source of authoritative totals. Build 0.12 adds four
read-only adapters, all fed by the existing deterministic functions and analytics contract:

- `app/excel.py` builds a real `.xlsx` actuals workbook in memory with `openpyxl`. It has 20 sheets,
  three native Excel charts and exact integer-paise KPI source values beside the displayed INR
  amounts. It never writes a journal.
- `app/bi.py` builds a static Power BI import ZIP: actuals facts, account/party dimensions, metric
  catalog, a Power Query starter, README and a manifest with SHA-256 hashes. It is not a `.pbix`,
  Service dataset, RLS model or refresh package.
- `app/insights.py` computes deterministic observations over the actuals snapshot. Each observation
  carries a written basis, metric keys, a drill-down target and a source. The response declares
  `engine=deterministic_rules_v1`, `generative_ai=false`, `actuals_only=true` and
  `forecast_included=false`.
- `app/static/echarts.min.js` is vendored ECharts 5.5.1 with its Apache-2.0 notice. The monthly and expense-composition views
  consume the same actuals series and have fallback tables; there is no runtime CDN call.

### 17.2 `.xlsx` import boundary

`app/xlsx_import.py` converts the first worksheet (or a named sheet) to neutral CSV text using
`openpyxl` in read-only, `data_only=True` mode. It handles real dates and decimals, skips blank rows,
strips trailing empty columns, uses cached formula values only and rejects malformed or oversized
files (8 MB, 50,000 non-empty rows). The converted text is then passed to the existing
opening-balance, bank-statement or GSTR-2B validators. Those validators keep their preview, atomic
posting, duplicate detection and audit rules; the converter never posts and never evaluates formulas.

### 17.3 HTTP and security boundary

- `GET /export/workbook.xlsx` and `GET /export/powerbi.zip` require a signed-in member with
  `report.export`, are tenant-scoped and send `Cache-Control: no-store`.
- `GET /api/v1/analytics/insights` requires `report.view`; invalid dates return JSON `BAD_DATE`/
  `BAD_PERIOD`, unauthenticated requests return `401`.
- Multipart uploads are parsed in-process without the removed `cgi` module. File parts are held only
  for the request; no upload is written to disk or object storage. CSRF remains required on every
  POST.
- The server's default bind is still `127.0.0.1`; `FININTEL_HOST` is an explicit opt-in.

### 17.4 Deliberate limits

- No generative AI provider, no external prompt, no forecast, no AI-authored workbook.
- No Power BI Service dataset, token API, RLS model, scheduled refresh or `.pbix`.
- `.xlsx` import is limited to the three existing import flows; it is not a general importer and
  does not preserve formatting or multiple-sheet relationships.
- The full 66-report library, saved dashboards, EN/HI labels, full drill-down and ~150-template
  target remain open. ECharts currently powers two actuals views: monthly and expense composition.
- No mobile viewport, screen-reader, contrast, cross-browser, 4K or load test was run for this
  release; the public phone URL is an access check only.

## 18. Build 0.13: Report Library and management reports (2026-11-04)

### 18.1 Report layer

`app/reports.py` is a read-only layer over the same journal, invoice, bill and account tables. It
adds no table, column, index or cached total. Money stays in integer paise; ratios and day counts are
floats and show `n/a` when the denominator is zero. The module provides:

- R-104 cash flow: direct movement classified by the non-cash counterpart plus an indirect bridge
  starting from posted net profit and adjusting for receivables, inventory, payables, net GST, fixed
  assets, equity and other balance-sheet movements. A non-zero difference is displayed, never hidden.
- R-108 ratios: current/quick ratio, gross/net margin, ROE, ROCE, debt-equity, asset turnover and
  working capital, with an inputs table and the balance-sheet check.
- R-109 period comparison: current period versus the immediately preceding equal-length period,
  line by line, with `n/a` for a zero prior value.
- R-202 reversal register, R-203 account activity, R-301 sales register, R-401 purchase register,
  R-903 expense breakdown and R-905 working-capital cycle.
- Build 0.16 adds R-110 trial balance exceptions, R-302 sales summary, R-303 top customers, R-306
  sales returns, R-307 product-wise sales, R-309 discount analysis, R-404 top suppliers, R-406
  purchase returns, R-501 stock summary and R-706 credit-limit utilisation. Each report has a CSV
  export and a formula/reconciliation test.
- `catalog()`: the 66-row report catalogue with group, formula/source and honest delivery state.

### 18.2 Report Library

`/reports/library` lists all 66 catalogued reports, filters by group and status, and shows
**66 working, 0 partial and 0 planned**. Every working row links to a route. No row is filled with
sample data, so a delivery map cannot be mistaken for a finished report.

### 18.3 Export and security boundary

`/export/cash-flow.csv`, `/export/sales-register.csv`, `/export/purchase-register.csv`,
`/export/expense-breakdown.csv`, the ten Build 0.16 report exports, the nineteen Build 0.17 report
exports and the eight Build 0.19 advanced-report exports require `report.export`, are tenant-scoped
and send `no-store`. Amounts are exported as exact decimal strings from integer paise. Quantities in
the stock and advanced operational reports are exported as three-decimal strings.

### 18.4 Deliberate limits

- Cash flow and ratios are management working papers, not statutory statements, forecasts or
  lender/investor opinions.
- The remaining 10 catalogued reports, saved dashboards, full drill-down, EN/HI labels and the
  ~150-template library are not delivered.
- No mobile viewport, screen-reader, contrast, cross-browser or 4K matrix was run for the new pages.

## 19. Build 0.14: first-run setup and offline Windows package (2026-11-04)

### 19.1 First-run setup

`/setup` exists only while the `user` table is empty. `security.create_owner()` creates the tenant,
default chart of accounts, user and owner membership inside one `BEGIN IMMEDIATE` transaction, and
re-checks the empty condition inside the transaction. The route is local-only unless
`FININTEL_ALLOW_REMOTE_SETUP=1` is set, and the POST requires a setup CSRF cookie plus hidden token.
Once one user exists, `/setup` redirects to `/login`; it cannot create a second owner.

### 19.2 Offline package

`scripts/build_windows_portable.py` assembles `dist/FinIntel-Offline` from:

- the official Python 3.14.6 embeddable runtime,
- `app/`, `docs/`, `scripts/`, `README.md` and `requirements.txt`,
- `openpyxl` 3.1.5 and `et_xmlfile` from the local virtual environment,
- Windows Start/Backup/autostart batch files.

The embeddable runtime gets a `python314._pth` listing the stdlib ZIP, `Lib\site-packages` and the
package root. The build runs an embedded import test before reporting success. The launcher sets
`FININTEL_DB`, `FININTEL_BACKUP_DIR` and `FININTEL_LOG_DIR` inside the package, detects an existing
FinIntel instance on the chosen port, and opens the browser.

### 19.3 Backup boundary

`scripts/backup_to_drive.py` uses the existing SQLite online backup API. It verifies the local
backup (integrity, foreign keys, balanced journals, row counts), copies it to the external-drive
folder, compares SHA-256, and opens the copy read-only for a second verification. There is no
one-click destructive restore; `scripts/restore_verify.py` is the supported restore drill.

### 19.4 Deliberate limits

- Single user, local Windows machine. Not a Windows service, MSI, signed binary, cloud sync or
  multi-user LAN hardening.
- No offline-to-online sync; the online version still has no outage entry queue or conflict rules.
- No real phone, screen-reader, contrast, cross-browser, 4K, load, penetration or independent
  accounting review for this build.
- Permanent hosting, automatic updates, UPS integration and real customer data remain outside this
  build.


## 20. Build 0.15: editable manual entries and fresh test books (2026-11-05)

`acct.replace_entry()` corrects a posted manual journal without mutating it. It reverses the
original and posts a replacement inside one transaction. `reverse_entry()` composes inside that
transaction through a savepoint, so a bad replacement rolls the reversal back too. The replacement
is a new `source_type='manual'` journal with `source_id` pointing at the original, and a
`journal.edit` audit row records the original, reversal, replacement, reason and line count.

The ledger, day book, cash book, bank book and entry pages expose Edit/Reverse actions for manual
rows under `journal.post` + `ledger.reverse`. Source documents keep their own correction path and
are not overwritten. `/businesses` adds an owner-only **Start fresh books** flow:
`security.create_business()` creates a separate tenant, standard chart, owner membership and
`business.created` audit, then the session switches to the empty ledger. This is a convenience for
testing fresh entries, not a multi-company consolidation feature.


## 21. Build 0.16: ten report screens (2026-11-05)

`app/reports.py` gains deterministic functions for the first planned-report batch. Sales summary
groups posted invoices by month and compares month-on-month growth. Top customers and top suppliers
rank posted document value with share and cumulative share. Product-wise sales groups invoice lines
by item and shows quantity, taxable revenue and margin at the item master's **current cost**.
Discount analysis groups line-level gross and discount values by invoice. Sales and purchase returns
list posted credit/debit notes and compute a return rate against the matching register. The rate
compares notes and invoices/bills dated in the same selected period, so a note against an older
document can make the rate exceed 100%.

Stock summary uses a CTE over posted invoice, bill, credit-note and debit-note lines. It removes
movements after the selected end date from the item master's current stock, then derives opening
and closing for the period. There is no manual stock-adjustment table in this build, so an external
adjustment would show as a difference. Credit-limit utilisation combines open posted receivables
with the customer master limit and flags customers with exposure but no limit. Trial balance
exceptions read journal entries and report structural failures without repairing them.

All seventeen reports have routes under the existing Reports dropdown, CSV exports under `report.export`,
tenant scoping, empty states and tests in `tests/test_reports.py` and `test_web.test_46`. The
catalogue now shows **38 working, 1 partial and 27 planned**. No new table, column, index or cached
total was added.

## 22. Build 0.17: eighteen more report screens (2026-11-06)

`app/reports.py` gains seventeen deterministic report functions, and `app/budgeting.py` adds R-901 budget vs actual. Opening vs closing
uses signed account balances on the day before the period and on the end date, then reconciles
opening + debit ? credit to closing for every ledger. Locked periods read `period_lock` and the
locking user. Rule version usage groups posted entries by the stored `journal_entry.rule_version`. Salesperson performance groups posted invoices and receipts by the creator of their
journal entry, so the report is a document-creator view rather than a separate salesperson master.
Price variance compares the latest bill price in the period with the previous bill and the current
moving weighted-average item cost.

Stock movement history is a chronological union of posted purchase, sale, credit-note, debit-note and
manual stock-adjustment lines with source document and party; opening stock is not a document line and
is excluded. Inventory valuation reconstructs closing quantity at a date from current item stock and
later movements, then applies the current moving weighted-average cost. Reorder/shortage uses the
new additive `item.reorder_level_milli` column and also surfaces zero/negative stock when no level
is configured. Dead/slow stock finds stocked items whose latest posted movement is older than the
selected number of days. Inventory-to-GL reconciliation compares item-master stock value with the
posted inventory account balance and shows the difference without posting a correction. Receivables
risk combines open receivable ageing with customer credit days and limits, compares overdue value
with a prior date and labels High/Medium/Low risk.

R-506 stock adjustment register records manual quantity corrections in the additive
`stock_adjustment` table. An increase debits Inventory and credits the new `5950 Stock Adjustments`
expense ledger; a decrease reverses those lines. The item quantity changes but its current cost does
not. The register keeps the signed quantity, current-cost value, reason, note, journal id and posting
user; a decrease below available stock, a non-stock item and a zero-cost item are rejected. The
`/stock-adjustments` screen is the entry point and `/reports/stock-adjustments` is the register.
`stock.adjust` gates writes and every adjustment writes a `stock.adjust` audit event. The report is
not an approval workflow and does not create a historical cost layer.

R-901 budget vs actual stores monthly planning amounts per income/expense ledger in the additive
`budget` table and compares them with posted actuals. Variance is actual minus budget; income
above budget and expense below budget are favourable. Rows without a stored budget are marked
"No budget" and never receive a variance percentage. The `/budgets` screen upserts or removes
one ledger-month and writes an audit record; it never posts a journal.

The same batch adds R-705 cash-flow forecast (weekly opening cash plus scheduled collections minus
scheduled payments, explicitly labelled forecast), R-807 tax ledger (output-tax and input-credit
ledgers with net payable), R-904 KPI dashboard pack (actual-only cards from statements, ratios, cash,
ageing and inventory), R-1001 trend explanation (deterministic narrative over monthly actuals),
R-1002 revenue forecast (least-squares line with an indicative band and actual/forecast separation)
and R-1003 anomaly digest (rule-based review prompts, never fraud findings).

All nineteen reports have routes under the existing Reports dropdown, CSV exports under `report.export`,
tenant scoping, empty states and tests in `tests/test_reports.py` and `test_web.test_46`. R-506 also
adds `/stock-adjustments` and an additive `stock_adjustment` register table; each adjustment posts a
balanced inventory journal at the item's current moving weighted-average cost, updates only the item
quantity and writes a `stock.adjust` audit event. The schema changes are additive:
`item.reorder_level_milli` with a zero default, `journal_entry.rule_version` with a `posting-v1`
default, the `budget` table keyed by tenant, ledger and month, and the `stock_adjustment` table. No
table, index, cached total or destructive migration was removed or rewritten. The catalogue now shows
**57 working, 0 partial and 9 planned**.

## 23. Build 0.18: draft sales invoices and R-204 (2026-11-06)

The catalogue describes R-204 as unposted / draft entries from `journal_entry.status=draft`, but the
journal table has no draft state. Build 0.18 uses the existing `invoice.status='draft'` state instead
of creating a parallel unposted ledger.

`save_invoice_draft()` prices and validates lines without checking live stock, assigns a separate
`DRAFT-#####` number from the additive `invoice_draft` sequence, and writes only the invoice and line
rows. A draft has no journal entry, no stock movement, no receivable and no tax-invoice print. It is
excluded from posted invoice counts, dashboard recent invoices, sales and GST totals.

`post_draft_invoice()` re-reads the live item master, aggregates required quantity across duplicate
lines, rejects insufficient stock, builds the same balanced journal as a normal invoice, assigns the
next `INV-#####`, updates the invoice to `posted`, reduces stock and writes an `invoice.post` audit
event in one transaction. `void_draft_invoice()` requires a reason, sets `status='void'` and writes
`invoice.void_draft`; it posts nothing. Posting is idempotent, and receipts cannot allocate to a
draft. R-204 (`/reports/draft-entries`) reads only draft sales invoices, adds age and 0-7 / 8-30 /
31-60 / 60+ buckets, and exports the same rows to CSV. The screen states the remaining limit: there
is still no draft journal-entry or draft-bill workflow.

The only schema-visible addition is the `invoice_draft` number sequence; `invoice.status` already
allowed `draft`. No table, column, index, cached total or destructive migration was removed or
rewritten. The catalogue now shows **58 working, 0 partial and 8 planned**.

## 24. Build 0.19: advanced operational registers and 66/66 reports (2026-11-06)

The final eight catalogue reports needed source data that the accounting core did not capture.
Build 0.19 adds four additive registers and two optional tags rather than inventing a second ledger
or fabricating allocations:

- `dimension` stores project, cost-centre, department and branch masters. `dimension_budget` stores
  monthly cost-centre budgets.
- `inventory_batch` stores a manual batch/lot, expiry date, quantity and batch cost for R-508.
- `production_order` stores input/output items and quantities, standard input quantity, input/output
  cost and status for R-602, R-603 and R-604.
- `journal_line.dimension_id` is an optional tag on **manual journal lines only**.
  `journal_entry.is_intercompany` is an entry-level flag on **manual journal entries only**.
- `app/advanced.py` owns the register CRUD and audit events. `app/reports.py` owns the read-only
  report formulas. `app/server.py` owns the pages, forms and CSV exports.

The reports are explicit about scope. R-601, R-605 and R-902 show an `Unallocated` row for lines
without the relevant tag. R-508, R-602, R-603 and R-604 are operational working papers; they do not
post a journal, move stock or value inventory. R-1004 is a read-only consolidation for businesses
where the user is owner/admin; intercompany-flagged manual journals are excluded from combined
totals and reported separately. There is no automatic matching, elimination, allocation, recharge
or timesheet engine.

Reversals preserve the original dimension tag and intercompany flag, so a reversed tagged entry nets
to zero in the same report scope. `post_journal` validates every non-null dimension against active
tenant dimensions. The schema change is additive: four new tables and two nullable/defaulted columns.
No table, index, cached total or historical row was removed or rewritten. The catalogue now shows
**66 working, 0 partial and 0 planned**. The full suite passes **313 tests, OK**, 30.908 s, Python
3.14.6, Windows, recorded as `RUN-2026-11-06-04`.

## 25. Build 0.20: correction, draft and approval layers (2026-11-08)

Build 0.20 adds the workflow around the ledger without weakening its append-only rules. Posted
documents are corrected by **reversal + replacement**, never by deleting or rewriting a posted row.

- `app/accounting.py` owns `void_posted_invoice`, `replace_posted_invoice`, `void_posted_bill`,
  `replace_posted_bill`, `void_posted_payment`, `replace_posted_payment` and
  `replace_opening_balance`. Each function runs in one transaction, writes the reversal journal,
  restores or undoes the stock effect, marks the original document `void` with a reason, and links
  the replacement through `replaces_id`.
- `app/drafts.py` owns the optional maker-checker queue and the draft-bill/draft-journal lifecycle.
  Drafts live in `bill_draft`, `bill_draft_line`, `journal_draft` and `journal_draft_line`; they
  never touch the ledger, stock, payables, receivables or GST totals before posting.
- Draft posting reuses the existing `create_bill` and `post_journal` paths with idempotency keys
  `bill-draft-{draft_id}` and `journal-draft-{draft_id}`.
- `document.approve` is additive and held by owner/admin. `/approvals` lists pending documents;
  approve, reject with reason, withdraw and void are audited. Approval is optional, not mandatory.
- Replacement guards prevent silent inconsistency: an invoice or bill referenced by posted payments
  or credit/debit notes cannot be replaced; a bill whose stock has already been sold or consumed is
  blocked with `BILL_STOCK_CONSUMED` and must be corrected by a debit note instead.
- Opening-balance correction reverses the old opening journal and posts the replacement in one
  transaction, with audit action `opening_balance.replace`.
- The schema change is additive: four draft tables and additive approval/replacement/void columns.
  No table, index, cached total or historical row is removed or rewritten. The full suite passes
  **331 tests, OK**, 77.525 s, Python 3.14.6, Windows, recorded as `RUN-2026-11-08-01`.

## 26. Build 0.21: public-surface hardening and measured recovery (2026-11-08)

Build 0.21 does not change the accounting engine or the schema. It hardens the HTTP surface and
adds two repeatable operational checks.

- `Handler._security_headers()` is the single source of truth for HTML, JSON, static and export
  responses. It sends CSP, `X-Content-Type-Options`, `Referrer-Policy`, `X-Frame-Options`,
  `Permissions-Policy`, `Cross-Origin-Opener-Policy` and `Cross-Origin-Resource-Policy`.
- `Handler._is_https()` reads `X-Forwarded-Proto` (or `FININTEL_SECURE_COOKIES=1`). HSTS is sent
  only for HTTPS. `Handler._cookie_secure()` adds `Secure` to session, setup and theme cookies
  behind HTTPS; local HTTP login still works.
- `scripts/restore_drill.py` takes an online backup, verifies it, copies it to a scratch database,
  starts a second app process against the copy, logs in and reads a report, then stops. It never
  restores over the live database.
- `scripts/load_test.py` runs read-only concurrent sessions against key pages and one CSV export.
  It does not post financial documents.
- On this machine: backup 0.172 s, total restore + health + login + report 1.44 s; 10 users x 3 page
  loops = 190 requests, 0 errors, 21.1 req/s, p50 83.4 ms, p95 1229.7 ms.
- The full suite passes **332 tests, OK**, 42.347 s, Python 3.14.6, Windows, recorded as
  `RUN-2026-11-08-02`. These are single-machine measurements, not a production capacity or
  penetration test.

## 27. Build 0.22: saved dashboards and the template library (2026-11-08)

Build 0.22 adds a configuration layer on top of the existing analytics semantic layer. It does not
change the accounting engine or any existing report formula.

- `app/dashboards.py` owns the template library, label dictionary, config validation, period
  resolution and CRUD. A dashboard stores only `config_json`; it never stores a computed total.
- `saved_dashboard` is an additive table with `tenant_id`, `name`, `description`, `config_json`,
  `visibility`, `created_by`, `created_at` and `updated_at`. A tenant-wide unique name prevents
  ambiguous links. `visibility` is `private` or `tenant`.
- `Handler.page_dashboards()` renders the list, five template cards and the create form.
  `Handler.page_saved_dashboard()` calls `analytics.overview` for the resolved period and renders
  the selected KPI cards, monthly bar/line chart, expense-composition pie and top customer/vendor
  tables. Each KPI links to its registered `drilldown` report with the same dates.
- English and Hindi labels live in `dashboards.LABELS`. This is a saved-dashboard surface
  translation, not a full application i18n layer.
- Reads and writes always filter by `tenant_id`. Private dashboards are visible only to the creator;
  tenant dashboards are visible to every active member. Deletion is limited to the creator or an
  owner/admin. `dashboard.created` and `dashboard.deleted` are audited.
- The full suite passes **339 tests, OK**, 45.737 s, Python 3.14.6, Windows, recorded as
  `RUN-2026-11-08-03`. A dedicated line-level drill-down page and dimension filters remain planned.
