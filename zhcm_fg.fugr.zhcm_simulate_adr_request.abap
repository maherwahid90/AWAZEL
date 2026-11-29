FUNCTION zhcm_simulate_adr_request.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(REQUEST_DATA) TYPE  ZHCM_ADR_REQ
*"     VALUE(PERNR) TYPE  PERNR_D OPTIONAL
*"  EXPORTING
*"     VALUE(RETURN) TYPE  BAPIRET1
*"     VALUE(KEY) TYPE  BAPIPAKEY
*"----------------------------------------------------------------------
* Called from validateAdr (ZBP_HCM_I_ADR) before save: simulates the actual PA0006
* (Addresses) record this request would create via HR_INFOTYPE_OPERATION, with NOCOMMIT +
* an explicit rollback afterwards, so address errors surface at validation time instead of
* only when the approved request is eventually replicated into HR master data.

DATA:p0006 type p0006.

p0006-begda = REQUEST_DATA-begda.
p0006-endda = REQUEST_DATA-endda.
p0006-subty = p0006-anssa = REQUEST_DATA-address_type.
p0006-ort01 = REQUEST_DATA-city.
p0006-stras = REQUEST_DATA-street_house_no.
p0006-pstlz = REQUEST_DATA-postal_code.
p0006-ort02 = REQUEST_DATA-district.
p0006-pernr = REQUEST_DATA-pernr.

CALL FUNCTION 'BAPI_EMPLOYEE_ENQUEUE'
  EXPORTING
    number        = pernr
* IMPORTING
*   RETURN        = lock_ret
          .
CALL FUNCTION 'HR_PSBUFFER_INITIALIZE'
          .

CALL FUNCTION 'HR_INFOTYPE_OPERATION'
  EXPORTING
    infty                  = '0006'
    number                 = pernr
*   SUBTYPE                =
*   OBJECTID               =
*   LOCKINDICATOR          =
*   VALIDITYEND            =
*   VALIDITYBEGIN          =
*   RECORDNUMBER           =
    record                 = P0006
    operation              = 'INS'
*   TCLAS                  = 'A'
*   DIALOG_MODE            = '0'
   NOCOMMIT               = 'X'
*   VIEW_IDENTIFIER        =
*   SECONDARY_RECORD       =
 IMPORTING
   RETURN                 = RETURN
   KEY                    = key
          .


CALL FUNCTION 'BAPI_TRANSACTION_ROLLBACK'
* IMPORTING
*   RETURN        =
          .



  CALL FUNCTION 'BAPI_EMPLOYEE_DEQUEUE'
    EXPORTING
      number        = pernr
*   IMPORTING
*     RETURN        =
            .
ENDFUNCTION.
