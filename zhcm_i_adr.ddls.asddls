
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Interface view for Address Details Request'
@Metadata.ignorePropagatedAnnotations: true
define root view entity zhcm_i_adr as select from zhcm_adr_req
composition [0..*] of zhcm_i_adr_attach as _Attachment
composition [0..*] of zhcm_i_adr_approvals as _Approval
association [1] to zhcm_employee_help as EMP on EMP.pernr = zhcm_adr_req.pernr
association [1] to zhcm_addr_type_view as addr_type_v on addr_type_v.Subty = zhcm_adr_req.address_type
association [1] to zhcm_req_status_view as req_st_v on req_st_v.DomvalueL = zhcm_adr_req.req_status

{
    key request_uuid as RequestUuid,
    request_id as RequestId,
    pernr as Pernr,
    EMP.ename,
    EMP.PlansTxt,
    EMP.OrgehTxt,
    begda as Begda,
    endda as Endda,
    address_type as AddressType,
    addr_type_v.Itext as AddressTypeText,
    city as City,
    street_house_no as StreetAndHouseNo,
    postal_code as PostalCode,
    district as District,
    remarks as Remarks,
    req_status as ReqStatus,
    req_st_v.Ddtext as ReqStatusText,
    case req_status when '1' then '2' when '2' then '3' when '4' then '3' when '3' then '1' when '5' then '1' else '0' end as statusCriticality,
    @Semantics.user.createdBy: true
    local_created_by as LocalCreatedBy,
          @Semantics.systemDateTime.createdAt: true
    local_created_at as LocalCreatedAt,
     @Semantics.user.localInstanceLastChangedBy: true
    local_last_changed_by as LocalLastChangedBy,
    @Semantics.systemDateTime.localInstanceLastChangedAt: true
    local_last_changed_at as LocalLastChangedAt,
    //total ETag field
    @Semantics.systemDateTime.lastChangedAt: true
    last_changed_at as LastChangedAt,
    workitem_id,
    return_code,
    EMP,
    _Attachment, // Make association public
    _Approval
}
