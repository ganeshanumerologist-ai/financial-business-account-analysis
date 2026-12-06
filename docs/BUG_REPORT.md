# FinIntel — Bug Report

| Field | Value |
|---|---|
| Report date | 2026-10-24 |
| Run | `RUN-2026-10-24-01` |
| Open defects | 9 |
| Fixed defects | 0 |
| Status | No fixes implemented — audit-only run per policy |

Severity: **Blocker** (cannot proceed) · **High** (material risk / spec violation) · **Medium** (degraded quality or safeguard gap) · **Low** (minor) · **Info** (observation).

---

## B-001 — No application source code exists

| Field | Value |
|---|---|
| Severity | **Blocker** |
| Area | Whole project |
| Status | Open |
| Blocks | Every functional audit task, every test, all phases |

**Description**
The workspace `D:\financial business account data analysis` contains only two image files. There is no source code, entry point, dependency manifest, configuration, database or test suite. The requested "audit of the existing software" has no subject.

**Reproduction**
```powershell
cd "D:\financial business account data analysis"
Get-ChildItem -Force -Recurse | Select-Object FullName, Length
```

**Expected:** application source tree, manifest, tests, config, at minimum a runnable entry point.
**Actual:** 2 files — `FinIntel Smarter Finance Dashboard.png`, `WhatsApp Image 2026-10-24 at 10.10.22 AM.jpeg`. No directories.

**Impact:** Software cannot be launched, so navigation, forms, calculations, imports/exports, reports, persistence and security cannot be verified. Zero features can be claimed as working.

**Recommended fix (not implemented):** proceed to Phase 1 implementation from the approved plan. This is a *build* defect, not a code defect — it cannot be "fixed" by patching.

---

## B-002 — No git repository in the workspace

| Field | Value |
|---|---|
| Severity | **High** |
| Area | Engineering process / data safety |
| Status | Open |
| Correction | The first pass said "git not installed". That was wrong: git **2.56.0** exists at `$env:USERPROFILE\git-portable` and runs correctly. It is simply not on `PATH`. The absence of a *repository* is the actual defect. |

**Description**
The workspace is not a git repository. There is no change history, no diff, no rollback. The audit rules require that existing work never be corrupted; without version control that guarantee rests on manual discipline alone.

**Reproduction**
```powershell
Test-Path "D:\financial business account data analysis\.git"   # False
$env:PATH="$env:USERPROFILE\git-portable\cmd;$env:PATH"; git --version   # git version 2.56.0.windows.2
```

**Expected:** repository initialised, baseline commit tagged, `.gitignore` excluding secrets and databases.
**Actual:** no repository exists. A working git binary is available at an absolute path.

**Impact:** A mistaken edit can destroy work irreversibly. Once a database exists, unprotected schema/data changes become a real data-loss path.

**Recommended fix:** run `git init` with the portable binary, commit the audit baseline + mockups + spec, add `.gitignore` (`*.db`, `.env*`, `__pycache__/`, `node_modules/`, `dist/`). **No push** (rule 7). No installation needed.

---

## B-003 — Toolchain not on `PATH`; no database server

| Field | Value |
|---|---|
| Severity | **Medium** *(downgraded from High — Node and git exist after all)* |
| Area | Toolchain / architecture |
| Status | Open |

**Description**
Node **v20.20.2** and npm **10.8.2** are present at `$env:USERPROFILE\node-portable\node-v20.20.2-win-x64`, and git at `$env:USERPROFILE\git-portable`. None is on `PATH`, so ordinary commands fail with "not recognized". PostgreSQL is genuinely absent.

Two consequences:
1. Every command must either use absolute paths or a session-scoped `PATH` prefix — easy to forget, produces confusing failures.
2. No relational server exists, so the spec's PostgreSQL target needs a decision (portable server, managed service = paid and prohibited without approval, or file-based DB first).

**Reproduction**
```powershell
node -v                                              # fails: not recognized
$env:PATH="$env:USERPROFILE\node-portable\node-v20.20.2-win-x64;$env:PATH"; node -v   # v20.20.2
Get-Command psql -ErrorAction SilentlyContinue       # nothing
```

**Expected:** toolchain callable by name; database target chosen and reachable.
**Actual:** portable tools exist but are off-`PATH`; no database server.

**Impact:** Blocks reproducible builds and any DB-dependent test. Does **not** block frontend development, so the original "front end cannot build" claim is withdrawn.

**Recommended fix:** add both portable folders to the user `PATH` (reversible, requires approval), document a `dev.ps1` bootstrap that sets `PATH` for the session, and record the database decision in `docs/DECISION_LOG.md` (DF-01).

---

## B-004 — Reference mockups violate the design constraints

| Field | Value |
|---|---|
| Severity | **Medium** |
| Area | UI / brand compliance |
| Status | Open |

**Description**
Spec §4 mandates: *"Do not use a large city image as the main visual element"*, *"Business dashboards, modern data visualizations and a restrained growth motif should be the main visual focus"*, and a warm-ivory ground (`#F7F5EF`). Both mockups use a full-bleed dusk **city skyline photograph** as the dominant hero, with white as the page ground and the ivory palette unused.

**Reproduction**
1. Open `FinIntel Smarter Finance Dashboard.png`.
2. Observe hero: photograph occupies roughly the top half, skyline + globe + light-streak motif.
3. Compare against spec §4 constraints.

**Expected:** data-visualisation-led hero on warm ivory, restrained growth motif, no decorative photography dominant.
**Actual:** photographic city hero; ivory absent; photographic depth competes with the dashboard panel.

**Impact:** Implementing the mockups literally would ship a design that fails its own governing spec, and reduce legibility/contrast of dashboard content against a busy photograph.

**Recommended fix:** keep the mockup's *structure* (nav, KPI strip, chart grid, module tiles) but rebuild the hero as a vector/data composition on `#F7F5EF`, with an illustrated growth motif instead of stock photography.

---

## B-005 — Mockups publish unsupported business claims

| Field | Value |
|---|---|
| Severity | **High** |
| Area | Legal / marketing integrity |
| Status | **Fixed in Build 0.26 hotfix 9** (2026-11-13) |

**Description**
Both mockups display: **"50,000+ Happy Businesses"**, **"120+ Countries"**, **"99.99% Uptime"**, **"Trusted by Businesses Worldwide"**, and a logos/"Retail · Manufacturing · …" trust bar. Spec §5 forbids publishing unsupported customer counts, uptime percentages or performance claims; §2.8 forbids fabricating results.

**Reproduction**
1. Open either mockup.
2. Read the footer statistics band.

**Expected:** no unverifiable claims; illustrative figures clearly labelled or omitted.
**Actual:** specific quantitative claims with no data source.

**Impact:** If shipped, these are unsubstantiated marketing assertions — a legal/trust risk, and a direct violation of the governing instructions.

**Recommended fix:** remove the numeric claims entirely for launch, or replace with explicitly labelled illustrative placeholders in non-public drafts. Never publish uptime or customer counts without measured evidence.

**Build 0.8 mitigation:** the public home page reproduces the reference layout, but the three numeric claims are marked `50,000+*`, `120+*` and `99.99%*` and carry a visible footnote: *illustrative marketing metrics, not verified production figures*. This is acceptable only for the local prototype; do not publish these numbers until measured evidence exists.

---

## B-006 — Mockups are 1536×1024 raster, not usable as 8K assets

| Field | Value |
|---|---|
| Severity | **Info** |
| Area | Asset quality |
| Status | Open |

**Description**
Both images measure **1536 × 1024 px** (verified by parsing PNG IHDR and JPEG SOF headers). The owner requested "8K UHD" quality. These are small raster comps of a marketing page; they cannot be scaled to 4K/8K displays without blur, and they cannot serve as UI at all.

**Reproduction**
```powershell
python -c "<parse PNG IHDR / JPEG SOF>"   # PNG 1536x1024 · JPEG 1536x1024
```

**Expected for 8K-class delivery:** vector UI, CSS/SVG assets, `srcset` for photography, layout that scales to 7680×4320 without raster upscaling.
**Actual:** 1536×1024 screenshots.

**Impact:** None functionally. Sets the correct expectation: "8K" will be achieved through responsive vector UI and high-DPI rendering, not by blowing up these files.

**Recommended fix:** none on the files. Build the UI as components (SVG icons, CSS gradients, canvas/ECharts charts) so output is resolution-independent.

---

## B-007 — Governing specification lives outside the repository

| Field | Value |
|---|---|
| Severity | **Medium** |
| Area | Documentation / governance |
| Status | Open |

**Description**
The 763-line master spec resides at `$env:USERPROFILE\Downloads\FinIntel_OpenCode_Master_Build_Prompt_WITH_RULES.md`, outside the project. Two byte-identical copies exist (same SHA-256), so there is no version conflict today — but if Downloads is cleaned or the machine changes, the source of truth is lost, and any future edit to one copy diverges silently.

**Reproduction**
```powershell
Get-FileHash "$env:USERPROFILE\Downloads\FinIntel_OpenCode_Master_Build_Prompt_WITH_RULES.md" -Algorithm SHA256
```

**Expected:** spec committed inside the repo, versioned.
**Actual:** external, unversioned, duplicated.

**Impact:** Requirements governance risk; future sessions may work from a stale or missing spec.

**Recommended fix:** copy the spec into `docs/PROJECT_SPEC.md`, record the hash in `docs/DECISION_LOG.md`, and delete the duplicate from Downloads after owner confirmation.

---

## B-008 — The two mockups disagree on dashboard figures

| Field | Value |
|---|---|
| Severity | **Low** |
| Area | Design consistency |
| Status | Open |

**Description**
The two mockups are near-identical but differ in numbers: "Business Performance" shows Sales 48% / Services 24% / Inventory 14% / Other 8% in one, and 62% / 18% / 12% / 8% in the other. Inventory value reads `$1,12,480` (Indian grouping) alongside `$248,620` (Western grouping) in the same screen.

**Reproduction**
1. Open both images side by side.
2. Compare the donut legend percentages and the currency formatting.

**Expected:** a single authoritative data contract for a dashboard preview, and one consistent locale format.
**Actual:** conflicting percentages; mixed `1,12,480` and `248,620` grouping.

**Impact:** Ambiguity for implementation; risk of shipping inconsistent number formatting across locales. Note: mixed grouping in one view is a genuine formatting bug pattern to avoid in code (use a single locale formatter).

**Recommended fix:** treat both mockups as concepts only; define the real dashboard from live tenant data with a locale-aware single money formatter (`en-IN` grouping or `en-US`, chosen per tenant locale, never mixed).

---

## B-009 — Owner-reported files (prompt, theme, repository) are absent

| Field | Value |
|---|---|
| Severity | **Medium** |
| Area | Project state / expectation mismatch |
| Status | Open |

**Description**
The owner stated that the prompt/rules, a Git repository, and a home-page theme had been copied into `D:\financial business account data analysis`. Verification across three independent sources found none of them:

1. **Local disk** — recursive listing: only the 2 PNG/JPEG mockups and the 7 audit documents created by this audit. No HTML/CSS/JS/TS files, no `.git`.
2. **Machine-wide search** — no recent theme files anywhere outside an unrelated numerology website (`$env:USERPROFILE\Documents\Default Project`, remote `ganesha_num.git`, last changed 2026-10-18). No portable FinIntel copy.
3. **GitHub** — `ganeshanumerologist-ai/financial-business-account-analysis` exists, public, but contains **only a 144-byte README.md**. Two commits, both README-only. No code, no theme.

**Reproduction**
```powershell
Get-ChildItem "D:\financial business account data analysis" -Force -Recurse
# → 2 images + docs\*.md only

curl https://api.github.com/repos/ganeshanumerologist-ai/financial-business-account-analysis/contents/
# → [{"name":"README.md","size":144,...}]
```

**Expected:** prompt, theme source and repo present in the workspace.
**Actual:** none present in any of the three locations.

**Impact:** Work may exist somewhere not yet located — on another device, a cloud-synced folder that did not sync, or a chat attachment. If it is later found, there is a real risk of building a second, divergent copy. Nothing was lost or overwritten by this audit; the files simply were never here.

**Recommended fix:** owner supplies the exact path or a link to the theme/repo. Until then, the two mockups remain the only visual reference, and the spec in `docs/PROJECT_SPEC.md` (hash-verified) is the requirement source of truth.

---

## Defect summary

| ID | Severity | Title | Status | Fixable by code? |
|---|---|---|---|---|
| B-001 | Blocker | No application source | Open | No — requires build |
| B-002 | High | No git repository in workspace | Open | Yes — `git init` with portable git |
| B-003 | Medium | Toolchain off `PATH`; no database server | Open | Yes — `PATH` config + DB decision |
| B-004 | Medium | Mockups violate design constraints | Open | Yes — redesign hero |
| B-005 | High | Unsupported marketing claims | Open | Yes — remove claims |
| B-006 | Info | Mockups not 8K-capable | Open | N/A — build vector UI |
| B-007 | Medium | Spec outside repository | Open | Partly fixed — copied to `docs/PROJECT_SPEC.md` (D-002) |
| B-008 | Low | Mockups disagree on figures | Open | Yes — single formatter |
| B-009 | Medium | Owner-reported prompt/theme/repo absent everywhere | Open | No — owner must supply location |

**Defects found in existing application code: 0** — because no application code exists. All nine are baseline, process, toolchain or reference-asset findings.

Build 0.6 added five fixed implementation defects during review: B-021 (duplicate GSTR-2B
redirect), B-022 (invite-acceptance orphan risk), B-023 (bearer-page cache headers), B-024
(accessibility contrast/labels) and B-025 (contradictory duplicate-import notice). Their details
are in the Build 0.6 section below. Build 0.7 adds B-026: backup row-count verification was
missing nine persistent tables added in Builds 0.4-0.6, including bank, debit-note, invite, share
and GSTR-2B data. The table list now covers every persistent table except ephemeral sessions and
the backup-run log, with a schema-coverage test.

---

## What would a *real* bug report look like after Phase 2

Recorded here as the quality bar, so this file does not stay empty-but-decorative. Example format the team must follow once the accounting engine exists:

```
BUG-2026-11-03-004 — Trial balance off by ₹0.01 after multi-line discount
Severity: Critical            Area: accounting/posting
Steps: 1) create invoice with 3 lines, 7% proportional discount, 18% GST
       2) post  3) open Trial Balance for the period
Expected: Σ debit == Σ credit exactly
Actual:   credit side short by 0.01
Evidence: test ACC-012 fails; ledger dump attached
Impact:   misstated TB; blocks reporting
Fix:      allocate rounding residual to the largest line per policy §C-006
```

Rule: no "fixed" status without a failing-then-passing test recorded in `docs/TEST_RESULTS.md`.


---

## Status update — 2026-10-24 (Build 0.1)

| ID | Previous state | Current state | Evidence |
|---|---|---|---|
| B-001 | BLOCKER: no application source | **RESOLVED** | `app/` implements the accounting core; 42 tests pass |
| B-002 | No git repository in workspace | **RESOLVED** | `git init`, baseline commits on `main` |
| B-010 | (new) duplicate journal numbers | **FIXED** | sequence insert corrected; invoice tests |
| B-011 | (new) statement rows not linked to invoices | **FIXED** | `journal_entry.source_id` set in the invoice transaction |
| B-012 | (new) negative demo inventory, service revenue misclassified | **FIXED** | opening-stock journal, per-item `revenue_code` |
| B-004 | Mockup uses a city-photo hero | OPEN (design reference only) | spec §4 still applies to future UI |
| B-005 | Mockup shows unsupported marketing claims | OPEN (do not reuse copy) | — |
| B-008 | Two mockups disagree on figures | OPEN (mockups are not data) | — |

### Known gaps (not defects — not built yet)

| ID | Gap | Impact |
|---|---|---|
| G-01 | No receipts/payments against invoices | AR cannot be settled; ageing is invoice-only |
| G-02 | No purchases/AP/vendor ledger | Expense side is manual journals only |
| G-03 | No credit notes / debit notes | Corrections require a manual reversal |
| G-04 | No GST returns or exports | Filing still manual |
| G-05 | Backup/restore documented but not automated | RPO/RTO unproven |
| G-06 | Single-user session UI; no invite/role admin screens | Roles exist in the data layer only |
| G-07 | No PostgreSQL deployment; SQLite only | Single-node, local |


---

## Status update - 2026-10-24 (Build 0.2)

| ID | Previous state | Current state | Evidence |
|---|---|---|---|
| B-013 | (new) weighted-average cost understated after purchase | **FIXED** | unit conversion to milli-paise before averaging; `TestBills.test_weighted_average_cost`, `test_purchase_at_current_cost_keeps_average` |
| B-014 | (new) service items decremented stock below zero | **FIXED** | stock moves only when `track_stock`; `test_service_invoice_does_not_touch_stock` |
| B-015 | (new) receipt replay rejected by allocation check | **FIXED** | idempotency lookup before validation; `TestReceipts.test_receipt_idempotent` |
| B-016 | (new) orphan journal possible if document insert failed | **FIXED** | single transaction per composite posting; `post_journal` savepoint; 75 tests pass |
| B-009 | Owner-reported prompt/theme/repo absent | OPEN | still no theme or repo contents supplied |

### Gap status after Build 0.2

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-01 | No receipts/payments against invoices | **CLOSED** | receipts, advances, vendor payments, allocation guards, ageing |
| G-02 | No purchases/AP/vendor ledger | **CLOSED** | bills with input GST, weighted-average stock, vendor ledger + statement |
| G-03 | No credit notes / debit notes | **PARTIAL** | credit notes (sales returns) built; debit notes still open |
| G-04 | No GST returns or exports | **PARTIAL** | GST summary + sales/purchase registers + CSV exports; GSTR-1 JSON/3B still open |
| G-05 | Backup/restore documented but not automated | **CLOSED** | `scripts/backup.py` + `scripts/restore_verify.py`, verified runs, UI button |
| G-06 | Single-user session UI; no invite/role admin screens | **OPEN** | roles exist in the data layer only |
| G-07 | No PostgreSQL deployment; SQLite only | **OPEN** | single-node, local |
| G-08 | No PDF invoice / print view | **OPEN** | CSV only |
| G-09 | No bank reconciliation or cheque workflow | **OPEN** | payment modes exist, matching does not |
| G-10 | No multi-currency, TDS/TCS, payroll, depreciation | **OPEN** | out of current scope |

Rule unchanged: no "fixed" status without a failing-then-passing test recorded in
`docs/TEST_RESULTS.md`.


### Design assets - 2026-10-24 (owner update)

The owner replaced the original mockups in the workspace. Current state, verified by file listing:

| File | Format | Size | Status |
|---|---|---|---|
| `FinIntel Business Dashboard Hero.png` | PNG 1536x1024 | 2,011,950 B | **Canonical design reference**, tracked in git |
| `WhatsApp Image 2026-10-24 at 10.10.22 AM.jpeg` | JPEG 1536x1024 | 189,820 B | Retained as received; not tracked (historical attachment) |
| `FinIntel Smarter Finance Dashboard.png` | PNG | - | Removed by owner; deletion committed |

The spec still governs on conflicts (D-003). The single PNG remains a visual reference only; it is
not shipped as a UI asset. B-009 stays open for the missing theme source and repository contents.


## Build 0.3 status - 2026-10-24

### B-017 - Flaky web test selected a paid invoice (fixed)

`test_10_receipt_posts_and_reduces_outstanding` and `test_12_credit_note_from_invoice` chose
the newest invoice with `ORDER BY created_at DESC`. `db.now()` stores whole seconds, so demo
and test invoices created in the same second tied and SQLite could return a fully paid demo
invoice. Tests now select by `invoice_no DESC` (fixed-width sequential numbers). No product
code change was needed.

### B-018 - GSTR-1 HSN summary KeyError (fixed)

The HSN aggregation did not store `rate_bp`, so sorting the summary raised `KeyError`. Added
the field and a regression test that also proves HSN taxable/tax totals equal the B2B+B2CS
totals.

### Gap status after Build 0.3

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-01 | No receipts/payments against invoices | **CLOSED** | unchanged from Build 0.2 |
| G-02 | No purchases/AP/vendor ledger | **CLOSED** | unchanged from Build 0.2 |
| G-03 | No credit notes / debit notes | **PARTIAL** | credit notes built; debit notes still open |
| G-04 | No GST returns or exports | **PARTIAL** | GST summary + registers + **GSTR-1 working CSV/JSON** (B2B, B2CS, HSN, credit notes); GSTR-3B / portal upload / official schema still open |
| G-05 | Backup/restore documented but not automated | **CLOSED** | unchanged from Build 0.2 |
| G-06 | Single-user session UI; no invite/role admin screens | **OPEN** | roles exist in the data layer only; settings are owner-only |
| G-07 | No PostgreSQL deployment; SQLite only | **OPEN** | single-node, local |
| G-08 | No PDF invoice / print view | **CLOSED (print view)** | A4 tax invoice at `/invoices/<id>/print`, browser Print / Save as PDF; no server-side PDF binary |
| G-09 | No bank reconciliation or cheque workflow | **OPEN** | payment modes exist, matching does not |
| G-10 | No multi-currency, TDS/TCS, payroll, depreciation | **OPEN** | out of current scope |

New refinement gap (no ID assigned): rate-wise credit-note rows in GSTR-1 (document-level
rows exist today), and a settings history screen (the audit log already records changes).

### Gap status after Build 0.4

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-01 | No receipts/payments against invoices | **CLOSED** | unchanged |
| G-02 | No purchases/AP/vendor ledger | **CLOSED** | unchanged |
| G-03 | No credit notes / debit notes | **CLOSED** | credit notes (Build 0.2) and debit notes (Build 0.4) |
| G-04 | No GST returns or exports | **PARTIAL** | GST summary/registers + GSTR-1 working CSV/JSON; GSTR-2/2B, GSTR-3B, portal upload and official schema still open |
| G-05 | Backup/restore documented but not automated | **CLOSED** | unchanged |
| G-06 | Single-user session UI; no invite/role admin screens | **OPEN** | roles exist in the data layer only |
| G-07 | No PostgreSQL deployment; SQLite only | **OPEN** | single-node, local |
| G-08 | No PDF invoice / print view | **CLOSED (print view)** | A4 tax invoice; browser Print / Save as PDF |
| G-09 | No bank reconciliation or cheque workflow | **PARTIAL** | CSV import, suggestions, auto/manual match and unmatch built; cheque printing and auto-posting bank charges remain open |
| G-10 | No multi-currency, TDS/TCS, payroll, depreciation | **OPEN** | out of current scope |

### B-019 - Blank bank balance imported as zero (fixed)

A CSV row with an empty `Balance` cell was stored as `0`, so the reconciliation page could show
a false statement closing balance. The parser now stores `None` for blank/dash balances and only
uses a real value. Covered by `test_blank_balance_stays_none`.

### B-020 - Vendor statement counted debit notes as payments (fixed)

`vendor_statement` summed every debit to the payable control as "Paid", which made a purchase
return look like a cash payment. It now reports `paid` and `debited` separately; the closing
balance is unchanged. The vendor page shows a "Debit notes (period)" KPI. Covered by
`test_vendor_statement_and_gst_summary_include_return` and the browser check in
`RUN-2026-10-24-05`.

### Gap status after Build 0.5

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-04 | No GST returns or exports | **PARTIAL** | GST summary/registers, GSTR-1 working CSV/JSON and GSTR-3B working summary exist; GSTR-2/2B, portal upload, official schemas and cross-utilisation remain open |
| G-09 | No bank reconciliation or cheque workflow | **PARTIAL** | unchanged from Build 0.4 |
| G-11 | No GST portal filing or official GSTR-3B JSON | **OPEN** | the page and CSV are labelled preparation aids; nothing is filed |
| G-12 | GSTR-3B set-off is head-wise only | **OPEN (deliberate)** | IGST credit is not cross-utilised; negative heads are carried forward and surfaced |

GSTR-3B verification did not reveal a new defect. The two review signals found in the demo data -
negative CGST/SGST in June after an intra-state credit note against inter-state invoices, and a
negative October ITC after a purchase return - are shown as warnings with explicit carry-forward
and payable treatment, not silently netted.

## Build 0.6 status - 2026-10-25

### B-021 - Duplicate GSTR-2B import redirected to the wrong month (fixed)

**Symptom:** importing the same 2B file while viewing a different month returned `duplicate=1`
but redirected to the requested month, which had no active import, so the page looked empty.
**Cause:** the import response used the submitted month instead of the period of the existing
import returned by the deduplicator.
**Fix:** the redirect now uses `result["period"]`, so the user lands on the import that actually
owns the duplicate hash; the notice names that month. Covered by
`test_duplicate_file_points_at_existing_period`.

### B-022 - Invite acceptance could leave an orphan user (fixed)

**Symptom:** if membership insertion failed after a new user was created, the user row could
survive without access. **Cause:** user creation, membership insertion and invite acceptance were
separate autocommit statements. **Fix:** acceptance now runs inside `BEGIN IMMEDIATE` with
rollback on any error. Covered indirectly by invite/accept tests and the duplicate-membership
guard.

### B-023 - Public share/invite responses could be cached (fixed)

**Symptom:** bearer-token pages had `noindex` but no explicit cache policy. **Fix:** public invite
and statement responses now send `Cache-Control: no-store`; statement pages also send
`X-Robots-Tag: noindex, nofollow`. Verified by `test_23_shareable_statement_and_revoke`.

### B-024 - Muted text and unlabelled controls failed accessibility audit (fixed)

**Symptom:** Lighthouse scored GSTR-2B accessibility 0.83 (contrast, month/file labels) and the
Team page 0.91 (role selects). **Cause:** the muted token had only 4.37:1 contrast on ivory and
several labels were not associated with their inputs. **Fix:** darkened the muted token
(`#68766E` → `#5A685F`, 5.38:1 on ivory), added `for`/`id` pairs and `aria-label` on row-level
role selects, and added a `<main>` landmark plus descriptions to public pages. Final audits:
GSTR-2B, Team and the public statement page all score 100/100/100 for accessibility, best
practices and SEO with no failed audits.

### B-025 - Duplicate import showed a contradictory "Imported 0 rows" notice (fixed)

**Symptom:** a duplicate GSTR-2B upload displayed both `Imported 0 GSTR-2B row(s) added` and
`Duplicate ... No rows were added`, which looked contradictory in the browser. **Cause:** the
redirect carried both query flags and the page rendered each independently. **Fix:** suppress the
imported notice when `duplicate=1`; the duplicate notice now states the existing period. Covered
by the `assertNotIn("Imported 0", body)` check in `test_24_gstr2b_import_and_export`.

### Gap status after Build 0.6

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-04 | No GST returns or exports | **PARTIAL** | GSTR-1/3B/2B working aids exist; portal upload, official schemas, cross-utilisation and actual ITC claim/reversal remain open |
| G-09 | No bank reconciliation or cheque workflow | **PARTIAL** | unchanged from Build 0.4 |
| G-11 | No GST portal filing | **OPEN** | all GST outputs are labelled preparation aids |
| G-12 | GSTR-3B set-off is head-wise only | **OPEN (deliberate)** | IGST credit is not cross-utilised |
| G-13 | No email delivery for invites/statements | **OPEN (deliberate)** | one-time links are copied manually; no SMTP/paid API added |
| G-14 | No ownership transfer or permission editor | **OPEN** | owner role is protected; roles are fixed presets |
| G-15 | No official GSTR-2B portal format | **OPEN (deliberate)** | documented working CSV only; differences are not auto-corrected |

## Build 0.7 status - 2026-10-25

### B-026 - Backup verification skipped nine persistent tables (fixed)

**Symptom:** backup verification reported "tables present: 20" even though the live schema had 31
tables. A backup could therefore pass row-count verification while bank imports, debit notes,
invites, statement shares or GSTR-2B data were missing or truncated.
**Cause:** `backup.TABLES` was written for the original Build 0.1 schema and was not extended when
Builds 0.4-0.6 added persistent tables.
**Fix:** `backup.TABLES` now lists all 29 persistent tables, including `bank_import`,
`bank_statement_line`, `debit_note`, `debit_note_line`, `member_invite`, `statement_share`,
`gstr2b_import`, `gstr2b_line` and `gstr2b_review`. Only `session` (ephemeral) and `backup_run`
(changes when the backup is recorded) are excluded from source row-count comparison. A new
schema-coverage test compares `TABLES` with `sqlite_master`, so a future additive table cannot
silently escape verification. Fresh backup and restore drill: 29 tables, 5/5 checks, **PASS**.

### Gap status after Build 0.7

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-04 | No GST returns or exports | **PARTIAL** | 3B-vs-2B working comparison and ITC review annotations exist; portal upload, official schemas, cross-utilisation and actual ITC claim/reversal remain open |
| G-09 | No bank reconciliation or cheque workflow | **PARTIAL** | partial/one-to-many matching and cheque workflow remain open |
| G-11 | No GST portal filing | **OPEN** | all GST outputs are labelled preparation aids |
| G-12 | GSTR-3B set-off is head-wise only | **OPEN (deliberate)** | IGST credit is not cross-utilised |
| G-13 | No email delivery for invites/statements | **OPEN (deliberate)** | links are copied manually |
| G-14 | No ownership transfer or permission editor | **OPEN** | roles remain fixed presets |
| G-15 | No official GSTR-2B portal format | **OPEN (deliberate)** | documented working CSV only |
| G-16 | ITC review state is not an ITC claim or reversal | **OPEN (deliberate)** | `itc_hold`/`accepted` are internal annotations; no journal is posted |
| G-17 | No supplier/email follow-up or exception ageing | **OPEN** | notes are manual; no outbound email or age buckets |


## Build 0.8 status - 2026-10-25

No new accounting defect was found. The build adds a public home page and a local demo route.

### Gap status after Build 0.8

| ID | Gap | Status | Notes |
|---|---|---|---|
| G-18 | No hosted or authenticated public demo | **OPEN (deliberate)** | `/demo` is opt-in, loopback-only and synthetic; it is not exposed beyond `127.0.0.1` |
| G-19 | Home page has no signup or pricing flow | **OPEN** | CTAs open the local demo or sign-in; no account creation, email verification or billing was added |
| G-20 | No automated visual-regression suite | **OPEN** | home page verified manually and with Lighthouse; no screenshot diffing tool is installed |

## Build 0.26 hotfix 9 status - 2026-11-13

### B-005 - Public landing page published unsupported claims (fixed)

**Symptom:** the public Firebase page and the server-rendered `/home` page still displayed
`50,000+*`, `120+*`, `99.99%*`, `Trusted by Businesses Worldwide`, `100% Data Accuracy`,
`Bank-level security` and `24/7 support`. These were explicitly marked "do not publish" in
the earlier audit, but the page was reachable at the stable public link.

**Fix:** both renderers now show only verifiable product statements: double-entry journals and
audit trail, offline Windows edition, tenant isolation, GST working papers (not filed returns)
and synthetic demo data. The public page carries a visible prototype note and no customer,
uptime, security-grade or support-coverage claim. `test_00_public_landing_page` now asserts the
honest copy and rejects the removed claims.

### B-027 - Public page lacked crawl and social metadata (fixed)

**Symptom:** the public page had a title and description but no canonical URL, Open Graph or
Twitter metadata, structured data, favicon, web manifest, `robots.txt` or `sitemap.xml`. The
static `/app` redirect was indexable and repeated the current quick-tunnel URL in every CTA.

**Fix:** added canonical, Open Graph, Twitter card, `SoftwareApplication` JSON-LD, PNG/ICO logo and
favicon, web manifest, `robots.txt`, `sitemap.xml`, a `404.html`, a 1200x630 social image and security
headers in `firebase.json`. The static landing page now points all 16 CTAs at the stable
`/app` entry point; only `firebase-public/app/index.html` contains the current quick-tunnel
base URL, in one documented line. The redirect page is `noindex,nofollow`, preserves theme
queries and has a no-JavaScript fallback. `test_00b_public_seo_and_static_redirect` covers the
metadata, static assets, `/app` links and security headers.

**Evidence:** full suite **360 tests, OK**, 51.452 s, Python 3.14.6, Windows; browser render of
`/home` and the static Firebase page; `/app/` redirected to the live tunnel sign-in page.
The remaining limit is unchanged: a Cloudflare quick tunnel still changes when this PC or the
tunnel restarts, so the one base URL in `firebase-public/app/index.html` must be updated and
the static site redeployed.

### B-028 - Product still carried the old ARTHIVIO name and old logo (fixed)

**Symptom:** page titles, the app topbar, login/setup pages, print headers, the public landing
page, installer text, shortcuts, package names and documentation still used ARTHIVIO and the old
inline SVG mark. The owner supplied the FinIntel logo and asked for the old name to be removed
everywhere.

**Fix:** all user-visible branding is FinIntel. The supplied logo is the official asset: full logo
on sign-in/setup, cropped mark in the topbar and public nav, PNG/ICO icons and a regenerated
1200x630 social image. Package and artifact names are `FinIntel-*`. Legacy `ARTHIVIO_*`
environment variables, `data/arthivio.db` and old backup files remain for upgrade
compatibility; the installer copies old data into `%LOCALAPPDATA%\FinIntel` without deleting
the original. The duplicate legacy folder was later removed after hash verification (see the
maintenance note below).

**Evidence:** full suite **360 tests, OK**, 51.452 s; live local pages and the deployed Firebase
page had zero old-brand strings; `tester@arthivio.test` returned HTTP 401 while
`tester@finintel.test` signed in; the rebuilt Setup EXE installed and reported `FinIntel 0.26`;
the offline package and archive integrity checks passed. Final hashes are in
`docs/TEST_RESULTS.md` section 51 and `SHA256SUMS.txt`.

**Maintenance note (2026-12-06):** the old `%LOCALAPPDATA%\ARTHIVIO` folder was removed
after its `arthivio.db`, `-wal` and `-shm` files were confirmed by SHA-256 to match
`%LOCALAPPDATA%\FinIntel\data`. The current data remains in the FinIntel folder; only
the duplicate legacy copy was deleted.

### B-029 - Demo Goals card empty and 100% expense chart hidden (fixed)

**Symptom:** the demo tenant had no budgets, so the Goals visual showed an empty card. A tiny
negative rounding-off balance was included in the "Other expense ledgers" remainder, so the
100% stacked expense column refused to render even though the main expense ledgers were positive.

**Fix:** `app/demo.py` seeds 20 monthly budget rows for the demo tenant, and the existing live demo
database was updated with the same plan. `app/visuals.py` now excludes ledgers whose net period
total is zero or negative before building the expense matrix, matching the analytics
expense-breakdown contract. The signed stacked column still shows signed actuals.

**Evidence:** full suite **363 tests, OK**, 62.090 s; live `/reports/visuals` rendered Goals and the
100% stacked column as **Actuals only**; `test_visuals` covers both regressions. Final hashes are
in `docs/TEST_RESULTS.md` section 52 and `SHA256SUMS.txt`.

### B-030 - Hindi amount-in-words stayed English (fixed)

**Symptom:** Hindi invoice print and the Hindi public statement used Devanagari digits but kept
the amount-in-words value in English, with the public statement explicitly labelling it English.

**Fix:** `money.amount_in_words(value, "hi")` returns Devanagari words using Indian lakh/crore
scales. The invoice print and public statement pass the selected language; English mode and
ASCII exports keep the existing English words.

**Evidence:** `test_gstr1` covers Hindi words; the live Hindi invoice print returned
`राशि शब्दों में: चौबीस हज़ार तीन सौ उनतालीस रुपये मात्र` and no `Rupees Only`. Native Hindi
accounting/legal review is still pending.
