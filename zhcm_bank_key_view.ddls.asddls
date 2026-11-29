@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Bank Key (BNKA, Saudi Arabia)'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #S
@ObjectModel.usageType:{
    serviceQuality: #X,
    sizeCategory: #M,
    dataClass: #MIXED
}
define view entity zhcm_bank_key_view as select from bnka
{
@ObjectModel.text.element:  [ 'Banka' ]
    key bankl as Bankl,
@Semantics.text: true
    banka as Banka

} where banks = 'SA'
