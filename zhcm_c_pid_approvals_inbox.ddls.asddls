@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'CV Personal Id Request Approvals'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZHCM_C_PID_APPROVALS_INBOX as projection on zhcm_i_pid_approvals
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
    _Pid :redirected to parent zhcm_c_pid_INBOX
}
