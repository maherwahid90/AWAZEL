# Address Details Request (ESS) — new application

Employee Self-Service Fiori app built with the exact same methodology as
[Personal Id Request](12-personal-id-request.md) and [Bank Details Request](13-bank-details-request.md):
employees submit a change to their address details — start date, end date, address type, city,
street and house number, postal code, and district — all sourced from infotype 0006 (Addresses),
with existing PA0006 data auto-retrieved when an address type is selected, routed through a
single-level **HR approval** step (SAP Business Workflow / Fiori My Inbox), with an attachment
child for supporting documents.

Built with the exact same RAP pattern as every other app in this suite — see
[../README.md](../README.md) for the shared 5-layer architecture and the "how to add a new
self-service request app" checklist this app follows.

* `APP_ID = '11'` in the shared approval engine ([05-approvals-and-rules.md](05-approvals-and-rules.md)).
  **Provisional** — Tickets Request occupies `07`, Employee Communication Data occupies `04`
  (with `08` earmarked for ECD's pending renumbering, not yet applied), Personal Id Request
  occupies `09`, and Bank Details Request occupies `10`; `11` was chosen as the next free slot
  known from this repo, but confirm it doesn't collide with any app outside this repo before
  activating.
* SAP Business Workflow template **`WS95000013`** (also provisional, next after `WS95000012`)
  — must be created in the Business Workflow Builder (`PFTC`); it is not expressible as
  ABAP/CDS source, so it is not a file in this repo.
* Fiori Launchpad semantic object: `zhcm_adr_req`, action `DISPLAY`.

## A note on table format

Like every other app in this suite, this app's tables use the **ABAP Cloud source-based table
definition** syntax (`define table ... { ... }`), serialized as **`.tabl.astabl`** source files
rather than classic `.tabl.xml`.

## Requirement → object mapping

| Requirement (per the FS table) | Implementation |
|---|---|
| Start Date / `PA0006-BEGDA` — auto-populated, mandatory | `Begda` field on the root entity |
| End Date / `PA0006-ENDDA` — auto-populated, mandatory | `Endda` field |
| Address type / `PA0006-ANSSA` — auto-populated, List, mandatory | `AddressType` field, value help `zhcm_addr_type_view` (T591S filtered `infty = '0006'`) |
| City / `PA0006-ORT01` — auto-populated, Text, mandatory | `City` field |
| Street and House No. / `P0006-STRAS` — auto-populated, Text, mandatory | `StreetAndHouseNo` field |
| Postal Code / `PA0006-PSTLZ` — auto-populated, Number, mandatory | `PostalCode` field |
| District / `PA0006-ORT02` — auto-populated, Text, mandatory | `District` field |
| "When employee selects main address, application should retrieve the existing data in system" | `retrieveAddressDetails` determination (`FOR DETERMINE ON MODIFY`, triggered by `AddressType`) — looks up the employee's current PA0006 record for that `ANSSA` and pre-fills `City`/`StreetAndHouseNo`/`PostalCode`/`District`/`Begda`/`Endda` |
| "All value help should be added based on infotype 6 lists" | `zhcm_addr_type_view` (T591S, `infty = '0006'`) — the other fields are free-text/number per the FS, so no further value helps were added |
| "Will follow approvals and attachment childs as Personal Ids app" | `_Attachment` + `_Approval` compositions, identical shape/behavior to Personal Id Request's and Bank Details Request's; no member-style child |
| (not in the original FS, added for consistency with every other app) — catch invalid requests before approval | `validateAdr` simulates the actual PA0006 record via FM `ZHCM_SIMULATE_ADR_REQUEST` (`HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back) before save, same idiom as Personal Id Request's `validatePid` and Bank Details Request's `validateBnk` |

Unlike Bank Details Request, **no field here is hard-defaulted/fixed** by `augment_create` — the
FS lists every field as "Auto-populated from Employee file" via the retrieve-on-select
determination (the employee actively picks the Address Type), not as a constant value, so
`ZBP_HCM_C_ADR`'s `augment_create` only sets the standard `ReqStatus`/`Pernr`/`ename`/`PlansTxt`/
`OrgehTxt` defaulting common to every app in this suite.

## Object stack

| Layer | Object | File(s) |
|---|---|---|
| Fiori app manifest | `zhcm_adr_req` (List Report / Object Page) | `zhcm_adr_req.wapa.manifest.json` |
| Service binding | `ZHCM_C_ADR_SB` (OData v2) | `zhcm_c_adr_sb.srvb.xml` |
| Service definition (maintenance) | `ZHCM_C_ADR_SD` — exposes `zhcm_c_adr`, `zhcm_c_adr_attach`, `zhcm_c_adr_approvals`, `zhcm_addr_type_view`, `zhcm_employee_help` | `zhcm_c_adr_sd.srvd.xml` / `.srvdsrv` |
| Service definition (inbox) | `ZHCM_C_ADR_SD_INBOX` — read-mostly variant for My Inbox, see [below](#inbox-projection-zhcm_c_adr_inbox) | `zhcm_c_adr_sd_inbox.srvd.xml` / `.srvdsrv` |
| Projection CDS (maintenance) | `zhcm_c_adr` (root), `zhcm_c_adr_attach`, `zhcm_c_adr_approvals` | `zhcm_c_adr*.ddls.asddls` |
| Projection CDS (inbox) | `ZHCM_C_ADR_INBOX` (root), `ZHCM_C_ADR_ATTACH_INBOX`, `ZHCM_C_ADR_APPROVALS_INBOX` | `zhcm_c_adr_inbox.ddls.asddls`, `zhcm_c_adr_*_inbox.ddls.asddls` |
| Projection BDEF (maintenance) | `projection implementation in class zbp_hcm_c_adr` | `zhcm_c_adr.bdef.asbdef` |
| Projection BDEF (inbox) | Pure declarative `projection;` — no implementing class; root has no create/update/delete at all, only draft actions + associations | `zhcm_c_adr_inbox.bdef.asbdef` |
| UI metadata ext. (maintenance) | Fiori Elements annotations | `zhcm_c_adr_me.ddlx.asddlxs`, `zhcm_c_adr_attach_me`, `zhcm_c_adr_approvals_me` |
| Projection behavior class | `ZBP_HCM_C_ADR` (`augment_create`) | `zbp_hcm_c_adr.clas.locals_imp.abap` |
| Interface CDS | `zhcm_i_adr` (root), `zhcm_i_adr_attach`, `zhcm_i_adr_approvals` | `zhcm_i_adr*.ddls.asddls` |
| Interface BDEF | `managed implementation in class zbp_hcm_i_adr`, `strict(2)`, `with draft` | `zhcm_i_adr.bdef.asbdef` |
| Interface behavior class | `ZBP_HCM_I_ADR` (determinations, validation, saver) | `zbp_hcm_i_adr.clas.locals_imp.abap` |
| Active table (header) | `ZHCM_ADR_REQ` | `zhcm_adr_req.tabl.astabl` |
| Draft table (header) | `ZHCM_DR_ADR` | `zhcm_dr_adr.tabl.astabl` |
| Attachment sub-table | `ZHCM_ADR_ATTACH` (+ draft `ZHCM_DR_ADR_AT`) | `zhcm_adr_attach.tabl.astabl` |
| Approvals sub-table | `ZHCM_ADR_APPROV` (+ draft `ZHCM_DR_ADR_APS`) | `zhcm_adr_approv.tabl.astabl` |
| Workflow log | `ZHCM_ADR_WFLOG` | `zhcm_adr_wflog.tabl.astabl` |
| Address type value help | `zhcm_addr_type_view` (text view over T591S, `infty = '0006'`) | `zhcm_addr_type_view.ddls.asddls` |
| Pre-save simulation | FM `ZHCM_SIMULATE_ADR_REQUEST` (in function group `ZHCM_FG`) — simulates the PA0006 record via `HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back | `zhcm_fg.fugr.zhcm_simulate_adr_request.abap` |
| Shared engine changes | `ZHCM_APP_ID` domain value `11`; `ZHCM_UPDATE_APPROVALS` and `ZHCM_GET_APPROVALS_IN_USER_DEC` extended with an `APP_ID = '11'` branch (targeting `ZHCM_ADR_APPROV`/`ZHCM_ADR_REQ`) | `zhcm_app_id.doma.xml`, `zhcm_fg.fugr.zhcm_update_approvals.abap`, `zhcm_fg.fugr.zhcm_get_approvals_in_user_dec.abap` |
| Messages | No new numbers — reuses `ZHCM_MSGS 004` for the duplicate-in-flight-request check | `zhcm_msgs.msag.xml` (unchanged) |

Data elements/domains for `ANSSA`, `ORT01`, `STRAS`, `PSTLZ`, `ORT02` are assumed to already
exist in the target system as standard SAP HR data elements (mirroring PA0006's own field
names, the same "field name = data element name" convention confirmed for every prior app's
infotype fields). `ANSSA` in particular is assumed to be infotype 0006's own subtype field name
(the same way `BNKSA` is IT0009's and `ICTYP` is IT0185's) — confirm against your system; if the
real subtype field is instead the generic `SUBTY` with no separate `ANSSA` component, adjust
`zhcm_adr_req.tabl.astabl`/the simulate FM accordingly.

## Data model

### `ZHCM_ADR_REQ` — header

Key: `CLIENT`, `REQUEST_UUID`.

| Field | Type | Purpose |
|---|---|---|
| `REQUEST_ID` | `ZHCM_REQ_NO` | Sequential request number (max+1 pattern, same as every other app) |
| `PERNR` | `PERNR_D` | Requesting employee |
| `BEGDA` | `BEGDA` | Start date, referencing `PA0006-BEGDA` |
| `ENDDA` | `ENDDA` | End date, referencing `PA0006-ENDDA` |
| `ADDRESS_TYPE` | `ANSSA` | Address type, referencing `PA0006-ANSSA` |
| `CITY` | `ORT01` | City, referencing `PA0006-ORT01` |
| `STREET_HOUSE_NO` | `STRAS` | Street and house number, referencing `P0006-STRAS` |
| `POSTAL_CODE` | `PSTLZ` | Postal code, referencing `PA0006-PSTLZ` |
| `DISTRICT` | `ORT02` | District, referencing `PA0006-ORT02` |
| `REQ_STATUS` | `ZHCM_REQ_STATUS` | Shared status domain (reused as-is) |
| `RETURN_CODE` / `WORKITEM_ID` | `SYST_SUBRC`/`SWW_WIID` | Workflow work item started for this request |

### `ZHCM_ADR_ATTACH` / `ZHCM_ADR_APPROV` / `ZHCM_ADR_WFLOG`

Identical shape to Bank Details Request's equivalent tables — see
[13-bank-details-request.md](13-bank-details-request.md) for the full field list and rationale;
nothing about these three tables differs for this app.

## Behavior definition highlights (`zhcm_i_adr.bdef`)

Same shape as every app in the suite: `strict(2)`, `with draft`, `with additional save`,
`create`/`update(features: instance)`/`delete(features: instance)`, draft actions
`Prepare`/`resume`/`Edit`/`Activate optimized`/`Discard`.

* Two composition children: `_Attachment`, `_Approval` (no member-style child).
* `determination retrieveAddressDetails on modify { create; field AddressType; }` +
  `side effects { field AddressType affects field Begda,Endda,City,StreetAndHouseNo,PostalCode,District; }`
  — selecting `AddressType` refreshes all five remaining fields together, since they all come
  from the same PA0006 record.
* Mandatory: `Pernr`, `Begda`, `Endda`, `AddressType`, `City`, `StreetAndHouseNo`, `PostalCode`,
  `District` (root, per the FS — every listed field is mandatory); `Attachment` (attachment
  child, field itself mandatory once a row exists, same as every other app).
* No field is hard-defaulted/read-only beyond the standard audit fields and
  `Pernr`/`PlansTxt`/`OrgehTxt`/`RequestId` via `features: instance` — see the note at the top of
  this document on why Address Details Request has no fixed-value fields, unlike Bank Details
  Request's `Endda`/`BankType`/`PaymentMethod`.

## Business logic (`ZBP_HCM_I_ADR`)

* **`setRequestNumber`** — identical max+1 pattern over `ZHCM_ADR_REQ`.
* **`retrieveAddressDetails`** (determination on modify of `AddressType`) — looks up the
  employee's current PA0006 record (`WHERE pernr = ... AND subty = ... AND begda <= sy-datum AND
  endda >= sy-datum`) and pre-fills `City`/`StreetAndHouseNo`/`PostalCode`/`District`/`Begda`/
  `Endda` from `ORT01`/`STRAS`/`PSTLZ`/`ORT02`/`BEGDA`/`ENDDA`; clears all six if no record
  exists yet, so the employee enters brand-new values.
* **`validateAdr`** (validation on save):
  1. No other **own**, still-relevant (`req_status IN ('1','2')`) request already changing
     the *same* `AddressType` — reuses `ZHCM_MSGS 004` verbatim, same as every other
     duplicate-request check in this suite. No new message numbers were needed.
  2. Simulates the actual PA0006 record this request would create, via FM
     `ZHCM_SIMULATE_ADR_REQUEST` (`HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back
     immediately after) — the same idiom Bank Details Request's `validateBnk` and Personal Id
     Request's `validatePid` use. Any `E`-type `BAPIRET1` from the simulation fails the request
     with that FM's own message, reported against `Begda`.
* **`get_instance_features`** (root, `_Attachment`, `_Approval`) — same draft-gated
  update/delete pattern as every other app, written with the single-`APPEND VALUE #(...)`
  pattern from the start (the `CX_SY_ITAB_LINE_NOT_FOUND` defect found and fixed in Tickets
  Request/ECD never existed here).

### Simulate-creation validation (`ZHCM_SIMULATE_ADR_REQUEST`)

`validateAdr` builds a `ZHCM_ADR_REQ`-shaped work area to pass into the simulation FM, applying
the same lesson learned while building Personal Id Request and Bank Details Request:
`MOVE-CORRESPONDING` matches components by exact name string (case-insensitively, but **not**
ignoring underscores), so `AddressType`/`ADDRESS_TYPE` and `StreetAndHouseNo`/`STREET_HOUSE_NO`
do **not** auto-map and are both mapped explicitly after the `MOVE-CORRESPONDING` call;
`Pernr`, `Begda`, `City`, `PostalCode`, and `District` *do* match automatically (same letters
once case is ignored).

Inside `ZHCM_SIMULATE_ADR_REQUEST` itself: `P0006-SUBTY` and `P0006-ANSSA` are set to the same
value in one chained assignment (`p0006-subty = p0006-anssa = request_data-address_type`), the
same duality pattern already seen on PA0105 (`USRTY`), PA0185 (`ICTYP`), and PA0009 (`BNKSA`).

## Save / submit flow (`lsc_zhcm_i_adr~save_modified`, additional save)

`ZHCM_UPDATE_APPROVALS(status='I', app_id='11')` (targeting `ZHCM_ADR_APPROV`) →
`SAP_WAPI_START_WORKFLOW(task='WS95000013')` → on failure roll back the approval row and report
workflow errors; on success persist `WORKITEM_ID`/`RETURN_CODE` and log via
`ZHCM_UPDATE_WORKITEM` into `ZHCM_ADR_WFLOG`.

## Create defaulting (`ZBP_HCM_C_ADR` — projection `augment_create`)

Same pattern as every app in the suite: `ReqStatus = '1'`, `Pernr` resolved from `PA0105`
(`usrid = sy-uname`, `usrty = '0001'`), `ename`/`PlansTxt`/`OrgehTxt` sourced from
`zhcm_employee_help`. No other field is defaulted — unlike Bank Details Request, this app has no
fixed-value fields per the FS.

## UI (`zhcm_c_adr_me.ddlx`)

Object page facets: header data points for `Employee` and `ReqStatus`; field group "Address
Data" (address type, city, street and house number, postal code, district, start date, end
date, remarks); line-item facets for `_Attachment` and `_Approval`. List report sorted by
`RequestId` descending — same `statusCriticality` `case` expression reused verbatim from every
other app.

## Inbox projection (`ZHCM_C_ADR_INBOX`)

A second, parallel set of projection CDS views/BDEF/service definition exists purely for the
approver-facing side (SAP Fiori My Inbox / a simplified approval preview), separate from the
`zhcm_c_adr` maintenance app the requester uses — same pattern as every other app's own inbox
set:

* `ZHCM_C_ADR_INBOX` (root, `provider contract transactional_query`), `ZHCM_C_ADR_ATTACH_INBOX`,
  `ZHCM_C_ADR_APPROVALS_INBOX` — field lists mirror the maintenance projection exactly.
* `zhcm_c_adr_inbox.bdef.asbdef` is a **pure declarative `projection;`** (no
  `implementation in class`) — the root exposes **no create/update/delete at all**, only the
  draft actions (`Prepare`/`resume`/`Edit`/`Activate`/`Discard`) and the two associations.
  `Attachment` keeps `update`/`delete`; `Approval` exposes neither.
* `ZHCM_C_ADR_SD_INBOX` exposes the three inbox views plus `zhcm_addr_type_view` and
  `zhcm_employee_help`, same as the maintenance service definition.
* **No service binding was supplied for this projection** — add one in ADT if/when this inbox
  view is wired into a UI (Fiori Elements app, custom My Inbox card, etc.); none is assumed here.

## Configuration needed before go-live

1. **Confirm `APP_ID = '11'` and workflow `WS95000013` don't collide with anything outside this
   repo** — both are provisional, chosen only from what's known inside this repository.
2. Add `ZHCM_ESS_APPROV` row(s) for `APP_ID = '11'` (tcode `ZHCM_APPROVALS`) — a single level,
   typically `APPROVER_TYPE = '02'` (fixed HR employee) or `'03'` (fixed HR position) — see
   [05-approvals-and-rules.md](05-approvals-and-rules.md).
3. Create workflow template `WS95000013` in the Business Workflow Builder, agent determination
   rule = `ZHCM_GET_APPROVALS_IN_USER_DEC` (already extended for `APP_ID = '11'`), and add its
   tasks to `SWFVISU` (Task Visualization) so the approval work item surfaces correctly in Fiori
   My Inbox.
4. Confirm `ANSSA` is actually PA0006's own subtype field name in your system (as opposed to a
   generic `SUBTY` with no separate component) — adjust `zhcm_adr_req.tabl.astabl` and
   `ZHCM_SIMULATE_ADR_REQUEST` if so.
5. Confirm the real data element names behind `ANSSA`/`ORT01`/`STRAS`/`PSTLZ`/`ORT02` — adjust
   if your system differs.
6. If the inbox projection (`ZHCM_C_ADR_INBOX`/`ZHCM_C_ADR_SD_INBOX`) is meant to be consumed by
   a UI, add a service binding for it — none exists yet in this repo.
7. Generate the remaining Fiori app scaffold (`Component.js`, `index.html`, `i18n`, local mock
   service files, UI5 ABAP repository mapping) with `@sap/generator-fiori:lrop` pointed at
   `ZHCM_C_ADR_SB` — only `manifest.json` is hand-authored here.
8. Add a Fiori Launchpad catalog tile/semantic object (`zhcm_adr_req-DISPLAY`), same as the
   existing apps.
