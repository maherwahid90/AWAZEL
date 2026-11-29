@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Consumption view for Bank Details Request'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity zhcm_c_bnk provider contract transactional_query as projection on zhcm_i_bnk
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

    @ObjectModel.text.element:  [ 'BankTypeText' ]
    @Consumption.valueHelpDefinition: [{ entity: { name : 'zhcm_bank_type_view', element : 'Subty' } }]
    BankType,
    @Semantics.text: true
    BankTypeText,
    @ObjectModel.text.element:  [ 'BankKeyText' ]
    @Consumption.valueHelpDefinition: [{ entity: { name : 'zhcm_bank_key_view', element : 'Bankl' } }]
    BankKey,
    @Semantics.text: true
    BankKeyText,
    BankAccountNumber,
    Iban,
    @ObjectModel.text.element:  [ 'PaymentMethodText' ]
    @Consumption.valueHelpDefinition: [{ entity: { name : 'zhcm_paymeth_view', element : 'Zlsch' } }]
    PaymentMethod,
    @Semantics.text: true
    PaymentMethodText,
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
    _Attachment:redirected to composition child zhcm_c_bnk_attach,
    _Approval:redirected to composition child zhcm_c_bnk_approvals
} where LocalCreatedBy = $session.user
