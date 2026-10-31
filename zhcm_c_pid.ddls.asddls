@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Consumption view for Personal Id Request'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity zhcm_c_pid provider contract transactional_query as projection on zhcm_i_pid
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

    @ObjectModel.text.element:  [ 'IdTypeText' ]
    @Consumption.valueHelpDefinition: [{ entity: { name : 'zhcm_id_type_view', element : 'Subty' } }]
    IdType,
    @Semantics.text: true
    IdTypeText,
    IcNum,
    ExpiryDate,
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
    _Attachment:redirected to composition child zhcm_c_pid_attach,
    _Approval:redirected to composition child zhcm_c_pid_approvals
} where LocalCreatedBy = $session.user
