@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CV Bank Details Request Approvals'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZHCM_C_BNK_APPROVALS_INBOX as projection on zhcm_i_bnk_approvals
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
    _Bnk :redirected to parent zhcm_c_bnk_INBOX
}
