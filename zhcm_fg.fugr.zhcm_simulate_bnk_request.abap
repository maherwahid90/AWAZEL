FUNCTION zhcm_simulate_bnk_request.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(REQUEST_DATA) TYPE  ZHCM_BNK_REQ
*"     VALUE(PERNR) TYPE  PERNR_D OPTIONAL
*"  EXPORTING
*"     VALUE(RETURN) TYPE  BAPIRET1
*"     VALUE(KEY) TYPE  BAPIPAKEY
*"----------------------------------------------------------------------
* Called from validateBnk (ZBP_HCM_I_BNK) before save: simulates the actual PA0009 (Bank
* Details) record this request would create via HR_INFOTYPE_OPERATION, with NOCOMMIT + an
* explicit rollback afterwards, so bank-key/account errors surface at validation time
* instead of only when the approved request is eventually replicated into HR master data.
*
* NOTE: IBAN (Q0009-IBAN00) is not written here - infotype 0009's IBAN is held on the
* Q0009 subscreen structure, not on P0009 itself, and HR_INFOTYPE_OPERATION's simple
* INS here only covers the P0009 fields below. Confirm against your system whether IBAN
* needs a secondary write and extend this FM if so.

DATA:p0009 type p0009.

p0009-begda = REQUEST_DATA-begda.
p0009-endda = '99991231'.
p0009-subty = p0009-bnksa = REQUEST_DATA-bank_type.
p0009-bankl = REQUEST_DATA-bank_key.
p0009-bankn = REQUEST_DATA-bank_account_number.
p0009-pernr = REQUEST_DATA-pernr.
p0009-zlsch = 'E'.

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
    infty                  = '0009'
    number                 = pernr
*   SUBTYPE                =
*   OBJECTID               =
*   LOCKINDICATOR          =
*   VALIDITYEND            =
*   VALIDITYBEGIN          =
*   RECORDNUMBER           =
    record                 = P0009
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
