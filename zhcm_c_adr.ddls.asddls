@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Consumption view for Address Details Request'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity zhcm_c_adr provider contract transactional_query as projection on zhcm_i_adr
{
    key RequestUuid,
    @Search.defaultSearchElement: true
    RequestId,
    @Search.defaultSearchElement: true
    @ObjectModel.text.element: ['ename']
    Pernr,
    @Semantics.text: true
    ename,
    PlansTxt,
    OrgehTxt,
    Begda,
    Endda,

    @ObjectModel.text.element:  [ 'AddressTypeText' ]
    @Consumption.valueHelpDefinition: [{ entity: { name : 'zhcm_addr_type_view', element : 'Subty' } }]
    AddressType,
    @Semantics.text: true
    AddressTypeText,
    City,
    StreetAndHouseNo,
    PostalCode,
    District,
    Remarks,
    @ObjectModel.text.element:  [ 'ReqStatusText' ]
    @Consumption.valueHelpDefinition: [{ entity: { name : 'zhcm_req_status_view', element : 'DomvalueL' } }]
    ReqStatus,
    @Semantics.text: true
    ReqStatusText,
    statusCriticality,
    LocalCreatedBy,
    LocalCreatedAt,
    LocalLastChangedBy,
    LocalLastChangedAt,
    LastChangedAt,
    /* Associations */
    _Attachment:redirected to composition child zhcm_c_adr_attach,
    _Approval:redirected to composition child zhcm_c_adr_approvals
} where LocalCreatedBy = $session.user
