CLASS lhc_BNK DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR bnk RESULT result.

    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR bnk RESULT result.

    METHODS setRequestNumber FOR DETERMINE ON SAVE
      IMPORTING keys FOR bnk~setRequestNumber.

    METHODS retrieveBankDetails FOR DETERMINE ON MODIFY
      IMPORTING keys FOR bnk~retrieveBankDetails.

    METHODS deriveIbanFromAccount FOR DETERMINE ON MODIFY
      IMPORTING keys FOR bnk~deriveIbanFromAccount.

    METHODS deriveAccountFromIban FOR DETERMINE ON MODIFY
      IMPORTING keys FOR bnk~deriveAccountFromIban.

    METHODS validateBnk FOR VALIDATE ON SAVE
      IMPORTING keys FOR bnk~validateBnk.

ENDCLASS.

CLASS lhc_BNK IMPLEMENTATION.

  METHOD get_instance_features.
    " %tky must exist as a row in result BEFORE it can be addressed via a table expression -
    " writing straight into a table expression on an empty table raises
    " CX_SY_ITAB_LINE_NOT_FOUND (ITAB_LINE_NOT_FOUND) - see Tickets Request/ECD/Personal Id
    " for where this was found and fixed; written correctly here from the start.
    LOOP AT keys INTO DATA(key).
      APPEND VALUE #( %tky                  = key-%tky
                      %field-Pernr          = if_abap_behv=>fc-f-read_only
                      %field-PlansTxt       = if_abap_behv=>fc-f-read_only
                      %field-OrgehTxt       = if_abap_behv=>fc-f-read_only
                      %field-requestid      = if_abap_behv=>fc-f-read_only
                      %field-BankType       = if_abap_behv=>fc-f-read_only
                      %update               = COND #( WHEN key-%is_draft = if_abap_behv=>mk-on
                                 THEN if_abap_behv=>fc-o-enabled
                                 ELSE if_abap_behv=>fc-o-disabled )
                      %delete               = COND #( WHEN key-%is_draft = if_abap_behv=>mk-on
                                 THEN if_abap_behv=>fc-o-enabled
                                 ELSE if_abap_behv=>fc-o-disabled )
                      ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_instance_authorizations.
  ENDMETHOD.

  METHOD setRequestNumber.
    "Ensure idempotence
    READ ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        FIELDS ( RequestId )
        WITH CORRESPONDING #( keys )
      RESULT DATA(bnks).
    DELETE bnks WHERE RequestId IS NOT INITIAL.
    CHECK bnks IS NOT INITIAL.
    "Get max requestId (simple max+1 sequence, same pattern as every other app)
    SELECT SINGLE FROM zhcm_bnk_req FIELDS MAX( request_id ) INTO @DATA(max_requestid).
    MODIFY ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        UPDATE FIELDS ( RequestId )
        WITH VALUE #( FOR bnk IN bnks INDEX INTO i (
                           %tky      = bnk-%tky
                           RequestId = max_requestid + i ) ).
  ENDMETHOD.

  METHOD retrieveBankDetails.
    " "when employee select bank type application should retrieve the exist data in
    " system" - look up the employee's current PA0009 record for the chosen bank type
    " (BNKSA) and pre-fill BankKey/BankAccountNumber/Begda with the values already on
    " file. BankType is always defaulted to '01' (Main Bank) by augment_create and is
    " read-only, so in practice this fires once at create time; it is still declared on
    " field BankType (not just create), matching every other "retrieve on select"
    " determination in this suite, in case more bank types are ever supported.
    READ ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        FIELDS ( Pernr BankType )
        WITH CORRESPONDING #( keys )
      RESULT DATA(bnks).

    LOOP AT bnks ASSIGNING FIELD-SYMBOL(<bnk_wa>) WHERE BankType IS NOT INITIAL.
      SELECT SINGLE bankl, bankn, begda FROM pa0009
        INTO ( @<bnk_wa>-BankKey, @<bnk_wa>-BankAccountNumber, @<bnk_wa>-Begda )
        WHERE pernr = @<bnk_wa>-Pernr
          AND subty = @<bnk_wa>-BankType
          AND begda <= @sy-datum AND endda >= @sy-datum.
      IF sy-subrc <> 0.
        CLEAR: <bnk_wa>-BankKey, <bnk_wa>-BankAccountNumber.
      ELSE.
        " NOTE: IBAN for infotype 0009 is read here from the Q0009 structure's IBAN00
        " field, per the FS table ("Q0009-IBAN00") - unverified against a live compiler,
        " since Q0009 may be a dynpro/screen structure rather than a directly selectable
        " database table in your system. Confirm and adjust if SELECT FROM q0009 fails.
        SELECT SINGLE iban00 FROM q0009 INTO @<bnk_wa>-Iban
          WHERE pernr = @<bnk_wa>-Pernr
            AND subty = @<bnk_wa>-BankType
            AND begda <= @sy-datum AND endda >= @sy-datum.
        IF sy-subrc <> 0.
          CLEAR <bnk_wa>-Iban.
        ENDIF.
      ENDIF.
    ENDLOOP.

    MODIFY ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        UPDATE FIELDS ( Begda BankKey BankAccountNumber Iban )
        WITH CORRESPONDING #( bnks ).
  ENDMETHOD.

  " Bank Key/Account Number <-> IBAN are kept in sync the same way infotype 0009 does it,
  " via the standard IBAN conversion FMs (function group IBAN). The two determinations
  " trigger each other, so each one only writes rows whose derived value actually differs
  " from what is stored: after one round trip the values agree and the chain stops.
  " Bank country is 'SA', the same assumption as zhcm_bank_key_view (BNKA filter).
  METHOD deriveIbanFromAccount.
    READ ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        FIELDS ( BankKey BankAccountNumber Iban )
        WITH CORRESPONDING #( keys )
      RESULT DATA(bnks).

    DATA changed_bnks LIKE bnks.

    LOOP AT bnks INTO DATA(bnk_wa)
      WHERE BankKey IS NOT INITIAL AND BankAccountNumber IS NOT INITIAL.
      DATA derived_iban TYPE iban.
      CLEAR derived_iban.

      CALL FUNCTION 'CONVERT_BANK_ACCOUNT_2_IBAN'
        EXPORTING
          i_bank_account_number = bnk_wa-BankAccountNumber
          i_bank_country        = 'SA'
          i_bank_key            = bnk_wa-BankKey
        IMPORTING
          e_iban                = derived_iban
        EXCEPTIONS
          OTHERS                = 1.

      IF sy-subrc = 0 AND derived_iban IS NOT INITIAL AND derived_iban <> bnk_wa-Iban.
        bnk_wa-Iban = derived_iban.
        APPEND bnk_wa TO changed_bnks.
      ENDIF.
    ENDLOOP.

    CHECK changed_bnks IS NOT INITIAL.
    MODIFY ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        UPDATE FIELDS ( Iban )
        WITH CORRESPONDING #( changed_bnks ).
  ENDMETHOD.

  METHOD deriveAccountFromIban.
    READ ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        FIELDS ( BankKey BankAccountNumber Iban )
        WITH CORRESPONDING #( keys )
      RESULT DATA(bnks).

    DATA changed_bnks LIKE bnks.

    LOOP AT bnks INTO DATA(bnk_wa) WHERE Iban IS NOT INITIAL.
      DATA: bank_country TYPE banks,
            bank_key     TYPE bankk,
            bank_account TYPE bankn.
      CLEAR: bank_country, bank_key, bank_account.

      CALL FUNCTION 'CONVERT_IBAN_2_BANK_ACCOUNT'
        EXPORTING
          i_iban                = bnk_wa-Iban
        IMPORTING
          e_bank_account_number = bank_account
          e_bank_country        = bank_country
          e_bank_key            = bank_key
        EXCEPTIONS
          OTHERS                = 1.

      IF sy-subrc = 0 AND bank_account IS NOT INITIAL
         AND ( bank_key <> bnk_wa-BankKey OR bank_account <> bnk_wa-BankAccountNumber ).
        bnk_wa-BankKey           = bank_key.
        bnk_wa-BankAccountNumber = bank_account.
        APPEND bnk_wa TO changed_bnks.
      ENDIF.
    ENDLOOP.

    CHECK changed_bnks IS NOT INITIAL.
    MODIFY ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        UPDATE FIELDS ( BankKey BankAccountNumber )
        WITH CORRESPONDING #( changed_bnks ).
  ENDMETHOD.

  METHOD validateBnk.
    READ ENTITIES OF zhcm_i_bnk IN LOCAL MODE
      ENTITY bnk
        FIELDS ( Pernr Begda BankType BankKey BankAccountNumber Iban )
        WITH CORRESPONDING #( keys )
      RESULT DATA(bnks).

    LOOP AT bnks INTO DATA(bnk_wa).

      " No other own, still-relevant request already changing the same bank type.
      SELECT SINGLE request_id FROM zhcm_bnk_req
        WHERE pernr = @bnk_wa-Pernr AND bank_type = @bnk_wa-BankType
          AND req_status IN ( '1', '2' )
        INTO @DATA(exist_req).
      IF exist_req > 0.
        APPEND VALUE #( %tky = bnk_wa-%tky ) TO failed-bnk.
        APPEND VALUE #( %tky        = bnk_wa-%tky
                        %state_area = 'VALIDATE_BNK'
                        %msg        = new_message(
                                              id       = 'ZHCM_MSGS'
                                              number   = '004'
                                              v1       = exist_req
                                              severity = if_abap_behv_message=>severity-error )
                        %element-BankKey = if_abap_behv=>mk-on ) TO reported-bnk.
        CONTINUE.
      ENDIF.

      " Simulate the actual PA0009 record this request would create, via a new FM
      " ZHCM_SIMULATE_BNK_REQUEST (HR_INFOTYPE_OPERATION with NOCOMMIT, rolled back
      " inside), same idiom as Personal Id Request's validatePid / Leave Request's
      " validateDates - so bank-key/account errors surface here instead of only when the
      " approved request is eventually replicated into HR master data.
      "
      " NOTE: MOVE-CORRESPONDING alone does not populate BANK_TYPE/BANK_KEY/
      " BANK_ACCOUNT_NUMBER - the entity field names ("BankType"/"BankKey"/
      " "BankAccountNumber") and the table field names ("BANK_TYPE"/"BANK_KEY"/
      " "BANK_ACCOUNT_NUMBER") are different component name strings, so all three are
      " mapped explicitly below (the same gap found and fixed in Personal Id Request's
      " ID_TYPE/EXPIRY_DATE). Pernr/Begda/Iban do match automatically.
      DATA: return       TYPE bapiret1,
            ret_key      TYPE bapipakey,
            request_data TYPE zhcm_bnk_req.
      CLEAR request_data.
      MOVE-CORRESPONDING bnk_wa TO request_data.
      request_data-bank_type           = bnk_wa-BankType.
      request_data-bank_key            = bnk_wa-BankKey.
      request_data-bank_account_number = bnk_wa-BankAccountNumber.

      CALL FUNCTION 'ZHCM_SIMULATE_BNK_REQUEST' DESTINATION 'NONE'
        EXPORTING
          request_data = request_data
          pernr        = bnk_wa-Pernr
        IMPORTING
          return       = return
          key          = ret_key.

      IF return-type = 'E'.
        APPEND VALUE #( %tky = bnk_wa-%tky ) TO failed-bnk.
        APPEND VALUE #( %tky        = bnk_wa-%tky
                        %state_area = 'VALIDATE_BNK'
                        %msg        = new_message(
                                              id       = return-id
                                              number   = return-number
                                              severity = if_abap_behv_message=>severity-error )
                        %element-Begda = if_abap_behv=>mk-on ) TO reported-bnk.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.

CLASS lhc__Attachment DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR _Attachment RESULT result.

ENDCLASS.

CLASS lhc__Attachment IMPLEMENTATION.

  METHOD get_instance_features.
    LOOP AT keys INTO DATA(key).
      APPEND VALUE #( %tky    = key-%tky
                       %update = COND #( WHEN key-%is_draft = if_abap_behv=>mk-on
                                          THEN if_abap_behv=>fc-o-enabled
                                          ELSE if_abap_behv=>fc-o-disabled )
                       %delete = COND #( WHEN key-%is_draft = if_abap_behv=>mk-on
                                          THEN if_abap_behv=>fc-o-enabled
                                          ELSE if_abap_behv=>fc-o-disabled ) )
        TO result.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.

CLASS lhc__Approval DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR _Approval RESULT result.

ENDCLASS.

CLASS lhc__Approval IMPLEMENTATION.

  METHOD get_instance_features.
    LOOP AT keys INTO DATA(key).
      APPEND VALUE #( %tky    = key-%tky
                       %update = COND #( WHEN key-%is_draft = if_abap_behv=>mk-on
                                          THEN if_abap_behv=>fc-o-enabled
                                          ELSE if_abap_behv=>fc-o-disabled )
                       %delete = COND #( WHEN key-%is_draft = if_abap_behv=>mk-on
                                          THEN if_abap_behv=>fc-o-enabled
                                          ELSE if_abap_behv=>fc-o-disabled ) )
        TO result.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.

CLASS lsc_zhcm_i_bnk DEFINITION INHERITING FROM cl_abap_behavior_saver.

  PROTECTED SECTION.

    METHODS save_modified REDEFINITION.

ENDCLASS.

CLASS lsc_zhcm_i_bnk IMPLEMENTATION.

  METHOD save_modified.
    IF create-bnk IS NOT INITIAL.
      READ ENTITIES OF zhcm_i_bnk IN LOCAL MODE
        ENTITY bnk
          FIELDS ( RequestId Pernr ename ) WITH CORRESPONDING #( create-bnk )
        RESULT DATA(bnks).

      LOOP AT bnks ASSIGNING FIELD-SYMBOL(<bnk_wa>).

        " Seed the approval chain exactly like every other ESS app in this suite - see
        " ZHCM_ESS_APPROV configuration for APP_ID = '10'.
        " NOTE: APP_ID = '10' and workflow task WS95000012 are PROVISIONAL - chosen as the
        " next free slot known from this repo (01 Leave, 02 Overtime, 04 ECD, 07 Tickets,
        " 09 Personal Id, with 08 earmarked for ECD's pending renumbering) - confirm
        " neither collides with anything outside this repo before activating.
        CALL FUNCTION 'ZHCM_UPDATE_APPROVALS' DESTINATION 'NONE'
          EXPORTING
            requestuuid = <bnk_wa>-RequestUuid
            pernr       = <bnk_wa>-pernr
            status      = 'I'
            app_id      = '10'.

        DATA: return_code     TYPE syst_subrc,
              workitem_id     TYPE sww_wiid,
              new_status      TYPE swr_wistat,
              input_container TYPE TABLE OF swr_cont,
              message_struct  TYPE TABLE OF swr_mstruc.

        input_container = VALUE #(
                            ( element = 'RequestUuid' value = <bnk_wa>-RequestUuid )
                            ( element = 'ENAME'        value = <bnk_wa>-ename )
                            ( element = 'APP_ID'        value = '10' ) ).

        CALL FUNCTION 'SAP_WAPI_START_WORKFLOW' DESTINATION 'NONE'
          EXPORTING
            task            = 'WS95000012'
          IMPORTING
            return_code     = return_code
            workitem_id     = workitem_id
            new_status      = new_status
          TABLES
            input_container = input_container.

        IF return_code <> 0.
          CALL FUNCTION 'ZHCM_UPDATE_APPROVALS' DESTINATION 'NONE'
            EXPORTING
              requestuuid = <bnk_wa>-RequestUuid
              pernr       = <bnk_wa>-pernr
              status      = 'D'
              app_id      = '10'.

          LOOP AT message_struct INTO DATA(msg_wa) WHERE msgty = 'E'.
            APPEND VALUE #( %tky = <bnk_wa>-%tky
                            %msg = new_message(
                                        id       = msg_wa-msgid
                                        number   = msg_wa-msgno
                                        v1       = msg_wa-msgv1
                                        v2       = msg_wa-msgv2
                                        v3       = msg_wa-msgv3
                                        v4       = msg_wa-msgv4
                                        severity = if_abap_behv_message=>severity-error )
                            ) TO reported-bnk.
          ENDLOOP.
        ELSE.
          <bnk_wa>-workitem_id = workitem_id.
          <bnk_wa>-return_code = return_code.
          CALL FUNCTION 'ZHCM_UPDATE_WORKITEM' DESTINATION 'NONE'
            EXPORTING
              requestuuid = <bnk_wa>-RequestUuid
              workitem_id = <bnk_wa>-workitem_id
              return_code = <bnk_wa>-return_code
              requestid   = <bnk_wa>-RequestId
              pernr       = <bnk_wa>-pernr
              app_id      = '10'.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
