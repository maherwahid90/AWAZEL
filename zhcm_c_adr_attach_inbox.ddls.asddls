@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'view for Address Details Request Attach'
//@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZHCM_C_ADR_ATTACH_INBOX as projection on zhcm_i_adr_attach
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
    _Adr :redirected to parent zhcm_c_adr_INBOX
}
