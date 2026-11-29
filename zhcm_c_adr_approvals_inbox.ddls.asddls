@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CV Address Details Request Approvals'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZHCM_C_ADR_APPROVALS_INBOX as projection on zhcm_i_adr_approvals
{
    key RequestUuid,
    key ApprovalSeq,
    @ObjectModel.text.element:  [ 'ApprovalName' ]
    ApprovalPernr,
    @Semantics.text: true
    ApprovalName,
    ReceiveTs,
    CompleteTs,
    Status,
    StatusCrit,
    ApprovalComment,

    /* Associations */
    _Adr :redirected to parent zhcm_c_adr_INBOX
}
