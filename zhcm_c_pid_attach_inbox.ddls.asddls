@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'view for Personal Id Requ Attach'
//@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZHCM_C_PID_ATTACH_INBOX as projection on zhcm_i_pid_attach
{
    key AttachmentUuid,
    RequestUuid,
    Attachment,
    Mimetype,
    Filename,
    Comments,
    LocalCreatedBy,
    LocalCreatedAt,
    LocalLastChangedBy,
    LocalLastChangedAt,
    LastChangedAt,

    /* Associations */
    _Pid :redirected to parent zhcm_c_pid_INBOX
}
