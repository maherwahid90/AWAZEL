FUNCTION zhcm_simulate_pid_request.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(REQUEST_DATA) TYPE  ZHCM_PID_REQ
*"     VALUE(PERNR) TYPE  PERNR_D OPTIONAL
*"  EXPORTING
*"     VALUE(RETURN) TYPE  BAPIRET1
*"     VALUE(KEY) TYPE  BAPIPAKEY
*"----------------------------------------------------------------------
* Called from validatePid (ZBP_HCM_I_PID) before save: simulates the actual PA0185 (Personal
* IDs) record this request would create via HR_INFOTYPE_OPERATION, with NOCOMMIT + an
* explicit rollback afterwards, so date/subtype errors surface at validation time instead of
* only when the approved request is eventually replicated into HR master data.

DATA:p0185 type p0185.


p0185-begda = REQUEST_DATA-begda."sy-datum.
p0185-endda = '99991231'.
p0185-subty = p0185-ictyp = REQUEST_DATA-id_type.
p0185-icnum = REQUEST_DATA-icnum.
p0185-pernr =  REQUEST_DATA-pernr.
p0185-expid =  REQUEST_DATA-expiry_date.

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
    infty                  = '0185'
    number                 = pernr
*   SUBTYPE                =
*   OBJECTID               =
*   LOCKINDICATOR          =
*   VALIDITYEND            =
*   VALIDITYBEGIN          =
*   RECORDNUMBER           =
    record                 = P0185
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
