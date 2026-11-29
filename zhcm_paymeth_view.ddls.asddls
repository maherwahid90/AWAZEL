@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Payment Method (T042Z, Saudi Arabia)'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #S
@ObjectModel.usageType:{
    serviceQuality: #X,
    sizeCategory: #S,
    dataClass: #MIXED
}
define view entity zhcm_paymeth_view as select from t042z
{
@ObjectModel.text.element:  [ 'Ztext' ]
    key zlsch as Zlsch,
@Semantics.text: true
    text1 as Ztext

} where land1 = 'SA'
