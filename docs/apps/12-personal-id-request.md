# Personal Id Request (ESS) — new application

Employee Self-Service Fiori app built with the exact same methodology as
[Employee Communication Data](11-employee-communication-data.md): employees submit a change to
their personal identification data — begin date, ID type (referencing `PA0185-ICTYP`), ID number
(referencing `PA0185-ICNUM`), and expiry date (referencing `PA0185-EXPID`) — with existing PA0185
data auto-retrieved when an ID type is selected, routed through a single-level **HR approval**
step (SAP Business Workflow / Fiori My Inbox), with an attachment child for supporting documents.

Built with the exact same RAP pattern as every other app in this suite — see
[../README.md](../README.md) for the shared 5-layer architecture and the "how to add a new
self-service request app" checklist this app follows.

* `APP_ID = '09'` in the shared approval engine ([05-approvals-and-rules.md](05-approvals-and-rules.md)).
  **Provisional** — Tickets Request occupies `07` and Employee Communication Data occupies `04`
  (with `08` earmarked for ECD's pending renumbering, not yet applied); `09` was chosen as the
  next free slot known from this repo, but confirm it doesn't collide with any app outside this
  repo before activating.
* SAP Business Workflow template **`WS95000011`** (also provisional, next after `WS95000009`;
  renumbered once from `WS95000010`) — must be created in the Business Workflow Builder
  (`PFTC`); it is not expressible as ABAP/CDS source, so it is not a file in this repo.
* Fiori Launchpad semantic object: `zhcm_pid_req`, action `DISPLAY`.

## A note on table format

Like Tickets Request and Employee Communication Data, this app's tables use the **ABAP Cloud
source-based table definition** syntax (`define table ... { ... }`), serialized as
**`.tabl.astabl`** source files rather than classic `.tabl.xml`.

## Requirement → object mapping

| Requirement | Implementation |
|---|---|
| "Begin date of activating this data" | `Begda` field on the root entity |
| "ID type with help value from PA0185-ICTYP" | `IdType` field, value help `zhcm_id_type_view` (T591S filtered `infty = '0185'`, same pattern as `zhcm_comm_type_view` for ECD) |
| "Field ICNUM reference to PA0185-ICNUM" | `IcNum` field |
| "Expiry date reference PA0185-EXPID" | `ExpiryDate` field |
| "When employee selects id type, application should retrieve the existing data in system" | `retrievePersonalId` determination (`FOR DETERMINE ON MODIFY`, triggered by `IdType`) — looks up the employee's current PA0185 record for that `ICTYP` and pre-fills both `IcNum` and `ExpiryDate` |
| "Will follow approvals and attachment childs as communication data app" | `_Attachment` + `_Approval` compositions, identical shape/behavior to ECD's; **no member-style child** (no analogue to Tickets' `_Member`) |
| (not in the original FS, added later) — catch invalid requests before approval | `validatePid` simulates the actual PA0185 record via FM `ZHCM_SIMULATE_PID_REQUEST` (`HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back) before save, same idiom as Leave Request's `validateDates` simulate call |

## Object stack

| Layer | Object | File(s) |
|---|---|---|
| Fiori app manifest | `zhcm_pid_req` (List Report / Object Page) | `zhcm_pid_req.wapa.manifest.json` |
| Service binding | `ZHCM_C_PID_SB` (OData v2) | `zhcm_c_pid_sb.srvb.xml` |
| Service definition (maintenance) | `ZHCM_C_PID_SD` — exposes `zhcm_c_pid`, `zhcm_c_pid_attach`, `zhcm_c_pid_approvals`, `zhcm_id_type_view`, `zhcm_employee_help` | `zhcm_c_pid_sd.srvd.xml` / `.srvdsrv` |
| Service definition (inbox) | `ZHCM_C_PID_SD_INBOX` — read-mostly variant for My Inbox, see [below](#inbox-projection-zhcm_c_pid_inbox) | `zhcm_c_pid_sd_inbox.srvd.xml` / `.srvdsrv` |
| Projection CDS (maintenance) | `zhcm_c_pid` (root), `zhcm_c_pid_attach`, `zhcm_c_pid_approvals` | `zhcm_c_pid*.ddls.asddls` |
| Projection CDS (inbox) | `ZHCM_C_PID_INBOX` (root), `ZHCM_C_PID_ATTACH_INBOX`, `ZHCM_C_PID_APPROVALS_INBOX` | `zhcm_c_pid_inbox.ddls.asddls`, `zhcm_c_pid_*_inbox.ddls.asddls` |
| Projection BDEF (maintenance) | `projection implementation in class zbp_hcm_c_pid` | `zhcm_c_pid.bdef.asbdef` |
| Projection BDEF (inbox) | Pure declarative `projection;` — no implementing class; root has no create/update/delete at all, only draft actions + associations (same pattern as Tickets Request's inbox) | `zhcm_c_pid_inbox.bdef.asbdef` |
| UI metadata ext. (maintenance) | Fiori Elements annotations | `zhcm_c_pid_me.ddlx.asddlxs`, `zhcm_c_pid_attach_me`, `zhcm_c_pid_approvals_me` |
| Projection behavior class | `ZBP_HCM_C_PID` (`augment_create`) | `zbp_hcm_c_pid.clas.locals_imp.abap` |
| Interface CDS | `zhcm_i_pid` (root), `zhcm_i_pid_attach`, `zhcm_i_pid_approvals` | `zhcm_i_pid*.ddls.asddls` |
| Interface BDEF | `managed implementation in class zbp_hcm_i_pid`, `strict(2)`, `with draft` | `zhcm_i_pid.bdef.asbdef` |
| Interface behavior class | `ZBP_HCM_I_PID` (determinations, validation, saver) | `zbp_hcm_i_pid.clas.locals_imp.abap` |
| Active table (header) | `ZHCM_PID_REQ` | `zhcm_pid_req.tabl.astabl` |
| Draft table (header) | `ZHCM_DR_PID` | `zhcm_dr_pid.tabl.astabl` |
| Attachment sub-table | `ZHCM_PID_ATTACH` (+ draft `ZHCM_DR_PID_AT`) | `zhcm_pid_attach.tabl.astabl` |
| Approvals sub-table | `ZHCM_PID_APPROV` (+ draft `ZHCM_DR_PID_APS`) | `zhcm_pid_approv.tabl.astabl` |
| Workflow log | `ZHCM_PID_WFLOG` | `zhcm_pid_wflog.tabl.astabl` |
| ID type value help | `zhcm_id_type_view` (text view over T591S, `infty = '0185'`) | `zhcm_id_type_view.ddls.asddls` |
| Pre-save simulation | FM `ZHCM_SIMULATE_PID_REQUEST` (in function group `ZHCM_FG`) — simulates the PA0185 record via `HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back | `zhcm_fg.fugr.zhcm_simulate_pid_request.abap` |
| Shared engine changes | `ZHCM_APP_ID` domain value `09`; `ZHCM_UPDATE_APPROVALS` and `ZHCM_GET_APPROVALS_IN_USER_DEC` extended with an `APP_ID = '09'` branch (targeting `ZHCM_PID_APPROV`/`ZHCM_PID_REQ`) | `zhcm_app_id.doma.xml`, `zhcm_fg.fugr.zhcm_update_approvals.abap`, `zhcm_fg.fugr.zhcm_get_approvals_in_user_dec.abap` |
| Messages | No new numbers — reuses `ZHCM_MSGS 004` for the duplicate-in-flight-request check | `zhcm_msgs.msag.xml` (unchanged) |

Data elements/domains for `ICTYP`, `ICNUM`, `EXPID` are assumed to already exist in the target
system as standard SAP HR data elements (mirroring PA0185's own field names, the same convention
confirmed for ECD's `USRTY`/`USRID` against PA0105) and are not re-created here. If your system's
actual data element names differ, adjust `zhcm_pid_req.tabl.astabl`/`zhcm_dr_pid.tabl.astabl`
accordingly.

## Data model

### `ZHCM_PID_REQ` — header

Key: `CLIENT`, `REQUEST_UUID`.

| Field | Type | Purpose |
|---|---|---|
| `REQUEST_ID` | `ZHCM_REQ_NO` | Sequential request number (max+1 pattern, same as every other app) |
| `PERNR` | `PERNR_D` | Requesting employee |
| `BEGDA` | `BEGDA` | Begin date of activating this data |
| `ID_TYPE` | `ICTYP` | ID type, referencing `PA0185-ICTYP` |
| `ICNUM` | `ICNUM` | ID number, referencing `PA0185-ICNUM` |
| `EXPIRY_DATE` | `EXPID` | Expiry date, referencing `PA0185-EXPID` |
| `REQ_STATUS` | `ZHCM_REQ_STATUS` | Shared status domain (reused as-is) |
| `RETURN_CODE` / `WORKITEM_ID` | `SYST_SUBRC`/`SWW_WIID` | Workflow work item started for this request |

### `ZHCM_PID_ATTACH` / `ZHCM_PID_APPROV` / `ZHCM_PID_WFLOG`

Identical shape to Employee Communication Data's equivalent tables — see
[11-employee-communication-data.md](11-employee-communication-data.md) for the full field list
and rationale; nothing about these three tables differs for this app.

## Behavior definition highlights (`zhcm_i_pid.bdef`)

Same shape as Employee Communication Data: `strict(2)`, `with draft`, `with additional save`,
`create`/`update(features: instance)`/`delete(features: instance)`, draft actions
`Prepare`/`resume`/`Edit`/`Activate optimized`/`Discard`.

* Two composition children: `_Attachment`, `_Approval` (no member-style child).
* `determination retrievePersonalId on modify { create; field IdType; }` +
  `side effects { field IdType affects field IcNum,ExpiryDate; }` — selecting `IdType` refreshes
  **both** `IcNum` and `ExpiryDate` together, since both come from the same PA0185 record.
* Mandatory: `Pernr`, `Begda`, `IdType`, `IcNum` (root; `ExpiryDate` is left optional since not
  every ID type necessarily has an expiry); `Attachment` (attachment child, field itself
  mandatory once a row exists, same as ECD).

## Business logic (`ZBP_HCM_I_PID`)

* **`setRequestNumber`** — identical max+1 pattern over `ZHCM_PID_REQ`.
* **`retrievePersonalId`** (determination on modify of `IdType`) — looks up the employee's
  current PA0185 record (`WHERE pernr = ... AND ictyp = ... AND begda <= sy-datum AND
  endda >= sy-datum`) and pre-fills `IcNum`/`ExpiryDate` from `ICNUM`/`EXPID`; clears both if no
  record exists yet for that type, so the employee enters brand-new values.
* **`validatePid`** (validation on save):
  1. No other **own**, still-relevant (`req_status IN ('1','2')`) request already changing
     the *same* `IdType` — reuses `ZHCM_MSGS 004` verbatim, same as every other
     duplicate-request check in this suite. No new message numbers were needed.
  2. Simulates the actual PA0185 record this request would create, via FM
     `ZHCM_SIMULATE_PID_REQUEST` (`HR_INFOTYPE_OPERATION` with `NOCOMMIT`, rolled back
     immediately after) — the same idiom Leave Request's `validateDates` uses with
     `BAPI_PTMGRATTABS_MNGCREATION`. Any `E`-type `BAPIRET1` from the simulation fails the
     request with that FM's own message, reported against `Begda`.
* **`get_instance_features`** (root, `_Attachment`, `_Approval`) — same draft-gated
  update/delete pattern as every other app, written with the single-`APPEND VALUE #(...)`
  pattern from the start (the `CX_SY_ITAB_LINE_NOT_FOUND` defect found and fixed in Tickets
  Request/ECD never existed here).

### Simulate-creation validation (`ZHCM_SIMULATE_PID_REQUEST`)

`validatePid` builds a `ZHCM_PID_REQ`-shaped work area to pass into the simulation FM. Note
that `MOVE-CORRESPONDING` alone is **not** enough here: the entity's field `IdType` and the
table's field `ID_TYPE` are different component name strings (one has no underscore, the other
does), so `MOVE-CORRESPONDING` — which matches by exact name, case-insensitively — silently
skips it; the same would be true of `ExpiryDate`/`EXPIRY_DATE`. Both are mapped explicitly after
the `MOVE-CORRESPONDING` call rather than relying on it. `IcNum`/`ICNUM` and `Pernr`/`PERNR` and
`Begda`/`BEGDA` *do* match automatically (same letters once case is ignored), which is exactly
why this kind of gap is easy to miss - some fields mapped correctly and others didn't.

Inside `ZHCM_SIMULATE_PID_REQUEST` itself: `P0185-SUBTY` and `P0185-ICTYP` are set to the same
value in one chained assignment (`p0185-subty = p0185-ictyp = request_data-id_type`) - PA0185
stores the ID type redundantly under both field names, the same duality already seen on PA0105
(`USRTY`) for Employee Communication Data.

## Save / submit flow (`lsc_zhcm_i_pid~save_modified`, additional save)

`ZHCM_UPDATE_APPROVALS(status='I', app_id='09')` (targeting `ZHCM_PID_APPROV`) →
`SAP_WAPI_START_WORKFLOW(task='WS95000011')` → on failure roll back the approval row and report
workflow errors; on success persist `WORKITEM_ID`/`RETURN_CODE` and log via
`ZHCM_UPDATE_WORKITEM` into `ZHCM_PID_WFLOG`.

## Create defaulting (`ZBP_HCM_C_PID` — projection `augment_create`)

Same pattern as every app in the suite: `ReqStatus = '1'`, `Pernr` resolved from `PA0105`
(`usrid = sy-uname`, `usrty = '0001'`), `ename`/`PlansTxt`/`OrgehTxt` sourced from
`zhcm_employee_help`.

## UI (`zhcm_c_pid_me.ddlx`)

Object page facets: header data points for `Employee` and `ReqStatus`; field group "Personal Id
Data" (ID type, ID number, expiry date, begin date, remarks); line-item facets for `_Attachment`
and `_Approval`. List report sorted by `RequestId` descending — same `statusCriticality` `case`
expression reused verbatim from every other app.

## Inbox projection (`ZHCM_C_PID_INBOX`)

A second, parallel set of projection CDS views/BDEF/service definition exists purely for the
approver-facing side (SAP Fiori My Inbox / a simplified approval preview), separate from the
`zhcm_c_pid` maintenance app the requester uses — same pattern as Tickets Request's own inbox
set:

* `ZHCM_C_PID_INBOX` (root, `provider contract transactional_query`), `ZHCM_C_PID_ATTACH_INBOX`,
  `ZHCM_C_PID_APPROVALS_INBOX` — field lists mirror the maintenance projection exactly.
* `zhcm_c_pid_inbox.bdef.asbdef` is a **pure declarative `projection;`** (no
  `implementation in class`) — the root exposes **no create/update/delete at all**, only the
  draft actions (`Prepare`/`resume`/`Edit`/`Activate`/`Discard`) and the two associations.
  `Attachment` keeps `update`/`delete`; `Approval` exposes neither.
* `ZHCM_C_PID_SD_INBOX` exposes the three inbox views plus `zhcm_id_type_view` and
  `zhcm_employee_help`, same as the maintenance service definition.
* **No service binding was supplied for this projection** — add one in ADT if/when this inbox
  view is wired into a UI (Fiori Elements app, custom My Inbox card, etc.); none is assumed here.

## Configuration needed before go-live

1. **Confirm `APP_ID = '09'` and workflow `WS95000011` don't collide with anything outside this
   repo** — both are provisional, chosen only from what's known inside this repository.
2. Add `ZHCM_ESS_APPROV` row(s) for `APP_ID = '09'` (tcode `ZHCM_APPROVALS`) — a single level,
   typically `APPROVER_TYPE = '02'` (fixed HR employee) or `'03'` (fixed HR position) — see
   [05-approvals-and-rules.md](05-approvals-and-rules.md).
3. Create workflow template `WS95000011` in the Business Workflow Builder, agent determination
   rule = `ZHCM_GET_APPROVALS_IN_USER_DEC` (already extended for `APP_ID = '09'`), and add its
   tasks to `SWFVISU` (Task Visualization) so the approval work item surfaces correctly in Fiori
   My Inbox.
4. Confirm the real data element names behind `ICTYP`/`ICNUM`/`EXPID` and the real domain name
   backing `ICTYP` (assumed to match the field name itself, per the `zhcm_id_type_view`
   `WHERE infty = '0185'` filter) — adjust if your system differs.
5. If the inbox projection (`ZHCM_C_PID_INBOX`/`ZHCM_C_PID_SD_INBOX`) is meant to be consumed by
   a UI, add a service binding for it — none exists yet in this repo.
6. Generate the remaining Fiori app scaffold (`Component.js`, `index.html`, `i18n`, local mock
   service files, UI5 ABAP repository mapping) with `@sap/generator-fiori:lrop` pointed at
   `ZHCM_C_PID_SB` — only `manifest.json` is hand-authored here.
7. Add a Fiori Launchpad catalog tile/semantic object (`zhcm_pid_req-DISPLAY`), same as the
   existing apps.
