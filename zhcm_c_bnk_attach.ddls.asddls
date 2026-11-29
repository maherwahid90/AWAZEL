@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'view for Bank Details Request Attach'
//@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity zhcm_c_bnk_attach as projection on zhcm_i_bnk_attach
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
    _Bnk :redirected to parent zhcm_c_bnk
}
