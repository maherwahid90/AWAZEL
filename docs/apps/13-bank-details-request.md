# Bank Details Request (ESS) — new application

Employee Self-Service Fiori app built with the exact same methodology as
[Personal Id Request](12-personal-id-request.md): employees submit a change to their bank
details — start date, end date (fixed `31.12.9999`), type of bank (fixed "Main Bank" `01`),
bank key, bank account number, IBAN, payment method (fixed "Payment E") — all sourced from
infotype 0009 (Bank Details), with existing PA0009/Q0009 data auto-retrieved when a bank type
is selected, routed through a single-level **HR approval** step (SAP Business Workflow / Fiori
My Inbox), with an attachment child for supporting documents.

Built with the exact same RAP pattern as every other app in this suite — see
[../README.md](../README.md) for the shared 5-layer architecture and the "how to add a new
self-service request app" checklist this app follows.

* `APP_ID = '10'` in the shared approval engine ([05-approvals-and-rules.md](05-approvals-and-rules.md)).
  **Provisional** — Tickets Request occupies `07`, Employee Communication Data occupies `04`
  (with `08` earmarked for ECD's pending renumbering, not yet applied), and Personal Id Request
  occupies `09`; `10` was chosen as the next free slot known from this repo, but confirm it
  doesn't collide with any app outside this repo before activating.
* SAP Business Workflow template **`WS95000012`** (also provisional, next after `WS95000011`)
  — must be created in the Business Workflow Builder (`PFTC`); it is not expressible as
  ABAP/CDS source, so it is not a file in this repo.
* Fiori Launchpad semantic object: `zhcm_bnk_req`, action `DISPLAY`.

## A note on table format

Like Tickets Request, Employee Communication Data, and Personal Id Request, this app's tables
use the **ABAP Cloud source-based table definition** syntax (`define table ... { ... }`),
serialized as **`.tabl.astabl`** source files rather than classic `.tabl.xml`.

## Requirement → object mapping

| Requirement (per the FS table) | Implementation |
|---|---|
| Start Date / `P0009-BEGDA` — auto-populated, mandatory | `Begda` field on the root entity |
| End Date / `P0009-ENDDA` — auto-populated, fixed `31.12.9999` | `Endda` field, read-only, hard-defaulted to `'99991231'` in `augment_create` |
| Type of Bank / `P0009-BNKSA` — auto-populated, read-only, fixed Main Bank `01` | `BankType` field, read-only, hard-defaulted to `'01'` in `augment_create`; value help `zhcm_bank_type_view` (T591S filtered `infty = '0009'`) |
| Bank Keys / `P0009-BANKL` — auto-populated, drop-list, mandatory | `BankKey` field, value help `zhcm_bank_key_view` (new view over `BNKA`, filtered `banks = 'SA'` — **assumption**, see Open Items) |
| Bank Account Number / `P0009-BANKN` — auto-populated, mandatory | `BankAccountNumber` field |
| IBAN / `Q0009-IBAN00` — auto-populated, mandatory | `Iban` field — **assumption**: `Q0009` is treated as a directly selectable DB table the same way `PA0021`/`PA0185` are; confirm against your system (see Open Items) |
| Payment Method / `P0009-ZLSCH` — auto-populated, read-only, fixed "Payment E" | `PaymentMethod` field, read-only, hard-defaulted to `'E'` in `augment_create`; value help `zhcm_paymeth_view` (new view over `T042Z`, filtered `land1 = 'SA'` — **assumption**) |
| "When employee selects bank type, application should retrieve the existing data in system" | `retrieveBankDetails` determination (`FOR DETERMINE ON MODIFY`, triggered by `BankType`) — looks up the employee's current PA0009 record for that `BNKSA` and pre-fills `BankKey`/`BankAccountNumber`/`Begda`, plus a lookup to `Q0009` for `Iban` |
| "All value help should be added based on infotype 9 lists" | `zhcm_bank_type_view` (T591S), `zhcm_bank_key_view` (BNKA), `zhcm_paymeth_view` (T042Z) — see Open Items for the `BANKS`/`LAND1` filter assumption |
| "Will follow approvals and attachment childs as Personal Ids app" | `_Attachment` + `_Approval` compositions, identical shape/behavior to Personal Id Request's; no member-style child |
| (not in the original FS, added for consistency with every other app) — catch invalid requests before approval | `validateBnk` simulates the actual PA0009 record via FM `ZHCM_SIMULATE_BNK_REQUEST` (`HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back) before save, same idiom as Personal Id Request's `validatePid` |

## Object stack

| Layer | Object | File(s) |
|---|---|---|
| Fiori app manifest | `zhcm_bnk_req` (List Report / Object Page) | `zhcm_bnk_req.wapa.manifest.json` |
| Service binding | `ZHCM_C_BNK_SB` (OData v2) | `zhcm_c_bnk_sb.srvb.xml` |
| Service definition (maintenance) | `ZHCM_C_BNK_SD` — exposes `zhcm_c_bnk`, `zhcm_c_bnk_attach`, `zhcm_c_bnk_approvals`, `zhcm_bank_type_view`, `zhcm_bank_key_view`, `zhcm_paymeth_view`, `zhcm_employee_help` | `zhcm_c_bnk_sd.srvd.xml` / `.srvdsrv` |
| Service definition (inbox) | `ZHCM_C_BNK_SD_INBOX` — read-mostly variant for My Inbox, see [below](#inbox-projection-zhcm_c_bnk_inbox) | `zhcm_c_bnk_sd_inbox.srvd.xml` / `.srvdsrv` |
| Projection CDS (maintenance) | `zhcm_c_bnk` (root), `zhcm_c_bnk_attach`, `zhcm_c_bnk_approvals` | `zhcm_c_bnk*.ddls.asddls` |
| Projection CDS (inbox) | `ZHCM_C_BNK_INBOX` (root), `ZHCM_C_BNK_ATTACH_INBOX`, `ZHCM_C_BNK_APPROVALS_INBOX` | `zhcm_c_bnk_inbox.ddls.asddls`, `zhcm_c_bnk_*_inbox.ddls.asddls` |
| Projection BDEF (maintenance) | `projection implementation in class zbp_hcm_c_bnk` | `zhcm_c_bnk.bdef.asbdef` |
| Projection BDEF (inbox) | Pure declarative `projection;` — no implementing class; root has no create/update/delete at all, only draft actions + associations | `zhcm_c_bnk_inbox.bdef.asbdef` |
| UI metadata ext. (maintenance) | Fiori Elements annotations | `zhcm_c_bnk_me.ddlx.asddlxs`, `zhcm_c_bnk_attach_me`, `zhcm_c_bnk_approvals_me` |
| Projection behavior class | `ZBP_HCM_C_BNK` (`augment_create`) | `zbp_hcm_c_bnk.clas.locals_imp.abap` |
| Interface CDS | `zhcm_i_bnk` (root), `zhcm_i_bnk_attach`, `zhcm_i_bnk_approvals` | `zhcm_i_bnk*.ddls.asddls` |
| Interface BDEF | `managed implementation in class zbp_hcm_i_bnk`, `strict(2)`, `with draft` | `zhcm_i_bnk.bdef.asbdef` |
| Interface behavior class | `ZBP_HCM_I_BNK` (determinations, validation, saver) | `zbp_hcm_i_bnk.clas.locals_imp.abap` |
| Active table (header) | `ZHCM_BNK_REQ` | `zhcm_bnk_req.tabl.astabl` |
| Draft table (header) | `ZHCM_DR_BNK` | `zhcm_dr_bnk.tabl.astabl` |
| Attachment sub-table | `ZHCM_BNK_ATTACH` (+ draft `ZHCM_DR_BNK_AT`) | `zhcm_bnk_attach.tabl.astabl` |
| Approvals sub-table | `ZHCM_BNK_APPROV` (+ draft `ZHCM_DR_BNK_APS`) | `zhcm_bnk_approv.tabl.astabl` |
| Workflow log | `ZHCM_BNK_WFLOG` | `zhcm_bnk_wflog.tabl.astabl` |
| Bank type value help | `zhcm_bank_type_view` (text view over T591S, `infty = '0009'`) | `zhcm_bank_type_view.ddls.asddls` |
| Bank key value help | `zhcm_bank_key_view` (new text view over `BNKA`, `banks = 'SA'`) | `zhcm_bank_key_view.ddls.asddls` |
| Payment method value help | `zhcm_paymeth_view` (new text view over `T042Z`, `land1 = 'SA'`) | `zhcm_paymeth_view.ddls.asddls` |
| Pre-save simulation | FM `ZHCM_SIMULATE_BNK_REQUEST` (in function group `ZHCM_FG`) — simulates the PA0009 record via `HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back | `zhcm_fg.fugr.zhcm_simulate_bnk_request.abap` |
| Shared engine changes | `ZHCM_APP_ID` domain value `10`; `ZHCM_UPDATE_APPROVALS` and `ZHCM_GET_APPROVALS_IN_USER_DEC` extended with an `APP_ID = '10'` branch (targeting `ZHCM_BNK_APPROV`/`ZHCM_BNK_REQ`) | `zhcm_app_id.doma.xml`, `zhcm_fg.fugr.zhcm_update_approvals.abap`, `zhcm_fg.fugr.zhcm_get_approvals_in_user_dec.abap` |
| Messages | No new numbers — reuses `ZHCM_MSGS 004` for the duplicate-in-flight-request check | `zhcm_msgs.msag.xml` (unchanged) |

Data elements/domains for `BNKSA`, `BANKL`, `BANKN`, `ZLSCH` are assumed to already exist in the
target system as standard SAP HR/FI data elements (mirroring PA0009's own field names); `IBAN00`
is assumed to be the data element name backing `Q0009-IBAN00` (same "field name = data element
name" convention confirmed for every prior app's infotype fields). If your system's actual data
element names differ, adjust `zhcm_bnk_req.tabl.astabl`/`zhcm_dr_bnk.tabl.astabl` accordingly.

## Data model

### `ZHCM_BNK_REQ` — header

Key: `CLIENT`, `REQUEST_UUID`.

| Field | Type | Purpose |
|---|---|---|
| `REQUEST_ID` | `ZHCM_REQ_NO` | Sequential request number (max+1 pattern, same as every other app) |
| `PERNR` | `PERNR_D` | Requesting employee |
| `BEGDA` | `BEGDA` | Start date of activating this bank account, referencing `P0009-BEGDA` |
| `ENDDA` | `ENDDA` | End date, referencing `P0009-ENDDA`, hard-defaulted to `99991231` |
| `BANK_TYPE` | `BNKSA` | Type of bank (bank details subtype), referencing `P0009-BNKSA`, hard-defaulted to `01` (Main Bank) |
| `BANK_KEY` | `BANKL` | Bank key, referencing `P0009-BANKL` |
| `BANK_ACCOUNT_NUMBER` | `BANKN` | Bank account number, referencing `P0009-BANKN` |
| `IBAN` | `IBAN00` | IBAN, referencing `Q0009-IBAN00` |
| `PAYMENT_METHOD` | `ZLSCH` | Payment method, referencing `P0009-ZLSCH`, hard-defaulted to `E` |
| `REQ_STATUS` | `ZHCM_REQ_STATUS` | Shared status domain (reused as-is) |
| `RETURN_CODE` / `WORKITEM_ID` | `SYST_SUBRC`/`SWW_WIID` | Workflow work item started for this request |

### `ZHCM_BNK_ATTACH` / `ZHCM_BNK_APPROV` / `ZHCM_BNK_WFLOG`

Identical shape to Personal Id Request's equivalent tables — see
[12-personal-id-request.md](12-personal-id-request.md) for the full field list and rationale;
nothing about these three tables differs for this app.

## Behavior definition highlights (`zhcm_i_bnk.bdef`)

Same shape as Personal Id Request: `strict(2)`, `with draft`, `with additional save`,
`create`/`update(features: instance)`/`delete(features: instance)`, draft actions
`Prepare`/`resume`/`Edit`/`Activate optimized`/`Discard`.

* Two composition children: `_Attachment`, `_Approval` (no member-style child).
* `determination retrieveBankDetails on modify { create; field BankType; }` +
  `side effects { field BankType affects field BankKey,BankAccountNumber,Iban,Begda; }` —
  selecting `BankType` refreshes `BankKey`/`BankAccountNumber`/`Iban`/`Begda` together, since
  all four come from the same PA0009/Q0009 record. In practice `BankType` is always `01` and
  read-only (set once by `augment_create`), so this fires once at create time.
* Mandatory: `Pernr`, `Begda`, `BankType`, `BankKey`, `BankAccountNumber`, `Iban` (root, per the
  FS); `Attachment` (attachment child, field itself mandatory once a row exists, same as every
  other app).
* Read-only: `LocalLastChangedAt`, `LocalCreatedAt`, `Endda`, `PaymentMethod` (both fixed per the
  FS); plus `Pernr`/`PlansTxt`/`OrgehTxt`/`RequestId`/`BankType` via `features: instance`.

## Business logic (`ZBP_HCM_I_BNK`)

* **`setRequestNumber`** — identical max+1 pattern over `ZHCM_BNK_REQ`.
* **`retrieveBankDetails`** (determination on modify of `BankType`) — looks up the employee's
  current PA0009 record (`WHERE pernr = ... AND subty = ... AND begda <= sy-datum AND
  endda >= sy-datum`) and pre-fills `BankKey`/`BankAccountNumber`/`Begda` from
  `BANKL`/`BANKN`/`BEGDA`, plus a separate lookup to `Q0009` for `IBAN00` → `Iban`; clears all
  four if no record exists yet, so the employee enters brand-new values.
* **`deriveIbanFromAccount`** (determination on modify of `BankKey`/`BankAccountNumber`) and
  **`deriveAccountFromIban`** (determination on modify of `Iban`) — keep the account and the
  IBAN in sync the way infotype 0009 does: entering a bank key + account number fills the IBAN
  (`CONVERT_BANK_ACCOUNT_2_IBAN`), and entering an IBAN fills the bank key + account number
  (`CONVERT_IBAN_2_BANK_ACCOUNT`). The two determinations trigger each other, so each writes only
  the rows whose derived value differs from the stored one — after one round trip the values
  agree and the chain stops. If a conversion fails (e.g. bank key not set up for IBAN), the
  other field is left as entered and `validateBnk`'s simulation reports the problem on save.
  Bank country is passed as `'SA'`, the same assumption as `zhcm_bank_key_view`. Side effects
  (`BankKey`/`BankAccountNumber` → `Iban`, `Iban` → `BankKey`/`BankAccountNumber`) make Fiori
  refresh the derived field immediately.
* **`validateBnk`** (validation on save):
  1. No other **own**, still-relevant (`req_status IN ('1','2')`) request already changing
     the *same* `BankType` — reuses `ZHCM_MSGS 004` verbatim, same as every other
     duplicate-request check in this suite. No new message numbers were needed.
  2. Simulates the actual PA0009 record this request would create, via FM
     `ZHCM_SIMULATE_BNK_REQUEST` (`HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back
     immediately after) — the same idiom Personal Id Request's `validatePid` uses with
     `ZHCM_SIMULATE_PID_REQUEST`. Any `E`-type `BAPIRET1` from the simulation fails the
     request with that FM's own message, reported against `Begda`.
* **`get_instance_features`** (root, `_Attachment`, `_Approval`) — same draft-gated
  update/delete pattern as every other app, written with the single-`APPEND VALUE #(...)`
  pattern from the start (the `CX_SY_ITAB_LINE_NOT_FOUND` defect found and fixed in Tickets
  Request/ECD never existed here).

### Simulate-creation validation (`ZHCM_SIMULATE_BNK_REQUEST`)

`validateBnk` builds a `ZHCM_BNK_REQ`-shaped work area to pass into the simulation FM, applying
the same lesson learned while building Personal Id Request: `MOVE-CORRESPONDING` matches
components by exact name string (case-insensitively, but **not** ignoring underscores), so
`BankType`/`BANK_TYPE`, `BankKey`/`BANK_KEY`, and `BankAccountNumber`/`BANK_ACCOUNT_NUMBER` do
**not** auto-map and are all mapped explicitly after the `MOVE-CORRESPONDING` call; `Pernr`,
`Begda`, and `Iban` *do* match automatically (same letters once case is ignored).

Inside `ZHCM_SIMULATE_BNK_REQUEST` itself: `P0009-SUBTY` and `P0009-BNKSA` are set to the same
value in one chained assignment (`p0009-subty = p0009-bnksa = request_data-bank_type`), the same
duality pattern already seen on PA0105 (`USRTY`) and PA0185 (`ICTYP`). **IBAN is deliberately not
written** by this FM — infotype 0009's IBAN lives on the `Q0009` subscreen structure rather than
directly on `P0009`, and a plain `HR_INFOTYPE_OPERATION` `INS` with the `P0009` record alone may
not persist it; confirm against your system whether IBAN needs a secondary write and extend this
FM if so (see Open Items).

## Save / submit flow (`lsc_zhcm_i_bnk~save_modified`, additional save)

`ZHCM_UPDATE_APPROVALS(status='I', app_id='10')` (targeting `ZHCM_BNK_APPROV`) →
`SAP_WAPI_START_WORKFLOW(task='WS95000012')` → on failure roll back the approval row and report
workflow errors; on success persist `WORKITEM_ID`/`RETURN_CODE` and log via
`ZHCM_UPDATE_WORKITEM` into `ZHCM_BNK_WFLOG`.

## Create defaulting (`ZBP_HCM_C_BNK` — projection `augment_create`)

Same pattern as every app in the suite, plus the three fixed values from the FS:
`ReqStatus = '1'`, `Endda = '99991231'`, `BankType = '01'`, `PaymentMethod = 'E'`; `Pernr`
resolved from `PA0105` (`usrid = sy-uname`, `usrty = '0001'`), `ename`/`PlansTxt`/`OrgehTxt`
sourced from `zhcm_employee_help`.

## UI (`zhcm_c_bnk_me.ddlx`)

Object page facets: header data points for `Employee` and `ReqStatus`; field group "Bank Details
Data" (type of bank, bank key, bank account number, IBAN, payment method, start date, remarks);
line-item facets for `_Attachment` and `_Approval`. List report sorted by `RequestId`
descending — same `statusCriticality` `case` expression reused verbatim from every other app.

## Inbox projection (`ZHCM_C_BNK_INBOX`)

A second, parallel set of projection CDS views/BDEF/service definition exists purely for the
approver-facing side (SAP Fiori My Inbox / a simplified approval preview), separate from the
`zhcm_c_bnk` maintenance app the requester uses — same pattern as Tickets Request's and Personal
Id Request's own inbox sets:

* `ZHCM_C_BNK_INBOX` (root, `provider contract transactional_query`), `ZHCM_C_BNK_ATTACH_INBOX`,
  `ZHCM_C_BNK_APPROVALS_INBOX` — field lists mirror the maintenance projection exactly.
* `zhcm_c_bnk_inbox.bdef.asbdef` is a **pure declarative `projection;`** (no
  `implementation in class`) — the root exposes **no create/update/delete at all**, only the
  draft actions (`Prepare`/`resume`/`Edit`/`Activate`/`Discard`) and the two associations.
  `Attachment` keeps `update`/`delete`; `Approval` exposes neither.
* `ZHCM_C_BNK_SD_INBOX` exposes the three inbox views plus `zhcm_bank_type_view`,
  `zhcm_bank_key_view`, `zhcm_paymeth_view`, and `zhcm_employee_help`, same as the maintenance
  service definition.
* **No service binding was supplied for this projection** — add one in ADT if/when this inbox
  view is wired into a UI (Fiori Elements app, custom My Inbox card, etc.); none is assumed here.

## Configuration needed before go-live

1. **Confirm `APP_ID = '10'` and workflow `WS95000012` don't collide with anything outside this
   repo** — both are provisional, chosen only from what's known inside this repository.
2. Add `ZHCM_ESS_APPROV` row(s) for `APP_ID = '10'` (tcode `ZHCM_APPROVALS`) — a single level,
   typically `APPROVER_TYPE = '02'` (fixed HR employee) or `'03'` (fixed HR position) — see
   [05-approvals-and-rules.md](05-approvals-and-rules.md).
3. Create workflow template `WS95000012` in the Business Workflow Builder, agent determination
   rule = `ZHCM_GET_APPROVALS_IN_USER_DEC` (already extended for `APP_ID = '10'`), and add its
   tasks to `SWFVISU` (Task Visualization) so the approval work item surfaces correctly in Fiori
   My Inbox.
4. **Confirm `Q0009` is actually a selectable DB view/table in your system** for `IBAN00` — it
   may instead be a dynpro/screen structure only populated during the IT0009 maintenance
   transaction, in which case `retrieveBankDetails`'s `SELECT ... FROM q0009` and
   `ZHCM_SIMULATE_BNK_REQUEST`'s IBAN handling both need to be reworked against whichever real
   object holds the IBAN (commonly a Q-table generated from IT0009's subscreen, or IBAN may in
   fact live directly on `P0009` in newer releases — verify).
5. **Confirm the `BANKS = 'SA'` / `LAND1 = 'SA'` filters** on `zhcm_bank_key_view` (`BNKA`) and
   `zhcm_paymeth_view` (`T042Z`) — hardcoded to Saudi Arabia as an assumption since the FS didn't
   list a bank-country field; widen or parameterize if employees' banks aren't all domestic.
6. Confirm the real data element names behind `BNKSA`/`BANKL`/`BANKN`/`ZLSCH`/`IBAN00` — adjust
   if your system differs.
6a. Check `CONVERT_BANK_ACCOUNT_2_IBAN` / `CONVERT_IBAN_2_BANK_ACCOUNT` in SE37 — parameter names
   used by `deriveIbanFromAccount`/`deriveAccountFromIban` are `I_BANK_ACCOUNT_NUMBER`,
   `I_BANK_COUNTRY`, `I_BANK_KEY` → `E_IBAN` and `I_IBAN` → `E_BANK_ACCOUNT_NUMBER`,
   `E_BANK_COUNTRY`, `E_BANK_KEY`; adjust if your release differs. Saudi IBAN derivation also
   needs the bank country's IBAN rules maintained (as for IT0009 itself).
7. If the inbox projection (`ZHCM_C_BNK_INBOX`/`ZHCM_C_BNK_SD_INBOX`) is meant to be consumed by
   a UI, add a service binding for it — none exists yet in this repo.
8. Generate the remaining Fiori app scaffold (`Component.js`, `index.html`, `i18n`, local mock
   service files, UI5 ABAP repository mapping) with `@sap/generator-fiori:lrop` pointed at
   `ZHCM_C_BNK_SB` — only `manifest.json` is hand-authored here.
9. Add a Fiori Launchpad catalog tile/semantic object (`zhcm_bnk_req-DISPLAY`), same as the
   existing apps.
