CLASS lhc_PID DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR pid RESULT result.

    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR pid RESULT result.

    METHODS setRequestNumber FOR DETERMINE ON SAVE
      IMPORTING keys FOR pid~setRequestNumber.

    METHODS retrievePersonalId FOR DETERMINE ON MODIFY
      IMPORTING keys FOR pid~retrievePersonalId.

    METHODS validatePid FOR VALIDATE ON SAVE
      IMPORTING keys FOR pid~validatePid.

ENDCLASS.

CLASS lhc_PID IMPLEMENTATION.

  METHOD get_instance_features.
    " %tky must exist as a row in result BEFORE it can be addressed via a table expression -
    " writing straight into a table expression on an empty table raises
    " CX_SY_ITAB_LINE_NOT_FOUND (ITAB_LINE_NOT_FOUND) - see Tickets Request/ECD for where
    " this was found and fixed; written correctly here from the start.
    LOOP AT keys INTO DATA(key).
      APPEND VALUE #( %tky                  = key-%tky
                      %field-Pernr          = if_abap_behv=>fc-f-read_only
                      %field-PlansTxt       = if_abap_behv=>fc-f-read_only
                      %field-OrgehTxt       = if_abap_behv=>fc-f-read_only
                      %field-requestid      = if_abap_behv=>fc-f-read_only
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
    READ ENTITIES OF zhcm_i_pid IN LOCAL MODE
      ENTITY pid
        FIELDS ( RequestId )
        WITH CORRESPONDING #( keys )
      RESULT DATA(pids).
    DELETE pids WHERE RequestId IS NOT INITIAL.
    CHECK pids IS NOT INITIAL.
    "Get max requestId (simple max+1 sequence, same pattern as every other app)
    SELECT SINGLE FROM zhcm_pid_req FIELDS MAX( request_id ) INTO @DATA(max_requestid).
    MODIFY ENTITIES OF zhcm_i_pid IN LOCAL MODE
      ENTITY pid
        UPDATE FIELDS ( RequestId )
        WITH VALUE #( FOR pid IN pids INDEX INTO i (
                           %tky      = pid-%tky
                           RequestId = max_requestid + i ) ).
  ENDMETHOD.

  METHOD retrievePersonalId.
    " "when employee select id type application should retrieve the exist data in system" -
    " look up the employee's current PA0185 record for the chosen ID type (ICTYP) and
    " pre-fill IcNum/ExpiryDate with the values already on file (ICNUM/EXPID), so the
    " employee edits/confirms them rather than starting from blank fields. If no record
    " exists yet for that type, both fields are cleared so the employee enters brand-new
    " values.
    READ ENTITIES OF zhcm_i_pid IN LOCAL MODE
      ENTITY pid
        FIELDS ( Pernr IdType )
        WITH CORRESPONDING #( keys )
      RESULT DATA(pids).

    LOOP AT pids ASSIGNING FIELD-SYMBOL(<pid_wa>) WHERE IdType IS NOT INITIAL.
      SELECT SINGLE icnum, expid FROM pa0185
        INTO ( @<pid_wa>-IcNum, @<pid_wa>-ExpiryDate )
        WHERE pernr = @<pid_wa>-Pernr
          AND ictyp = @<pid_wa>-IdType
          AND begda <= @sy-datum AND endda >= @sy-datum.
      IF sy-subrc <> 0.
        CLEAR: <pid_wa>-IcNum, <pid_wa>-ExpiryDate.
      ENDIF.
    ENDLOOP.

    MODIFY ENTITIES OF zhcm_i_pid IN LOCAL MODE
      ENTITY pid
        UPDATE FIELDS ( IcNum ExpiryDate )
        WITH CORRESPONDING #( pids ).
  ENDMETHOD.

  METHOD validatePid.
    READ ENTITIES OF zhcm_i_pid IN LOCAL MODE
      ENTITY pid
        FIELDS ( Pernr Begda IdType IcNum ExpiryDate )
        WITH CORRESPONDING #( keys )
      RESULT DATA(pids).

    LOOP AT pids INTO DATA(pid_wa).

      " No other own, still-relevant request already changing the same ID type.
      SELECT SINGLE request_id FROM zhcm_pid_req
        WHERE pernr = @pid_wa-Pernr AND id_type = @pid_wa-IdType
          AND req_status IN ( '1', '2' )
        INTO @DATA(exist_req).
      IF exist_req > 0.
        APPEND VALUE #( %tky = pid_wa-%tky ) TO failed-pid.
        APPEND VALUE #( %tky        = pid_wa-%tky
                        %state_area = 'VALIDATE_PID'
                        %msg        = new_message(
                                              id       = 'ZHCM_MSGS'
                                              number   = '004'
                                              v1       = exist_req
                                              severity = if_abap_behv_message=>severity-error )
                        %element-IdType = if_abap_behv=>mk-on ) TO reported-pid.
        CONTINUE.
      ENDIF.

      **********************************************************************
      *simulate personal id request creation
      **********************************************************************
      " Simulate the actual PA0185 (Personal IDs) record this request would create, via
      " ZHCM_SIMULATE_PID_REQUEST (HR_INFOTYPE_OPERATION with NOCOMMIT, rolled back inside),
      " so date/subtype errors surface here instead of only when the approved request is
      " eventually replicated into HR master data.
      "
      " NOTE: MOVE-CORRESPONDING alone does not populate ID_TYPE or EXPIRY_DATE - the entity
      " field names "IdType"/"ExpiryDate" and the table field names "ID_TYPE"/"EXPIRY_DATE"
      " are different component name strings (MOVE-CORRESPONDING matches by exact name,
      " case-insensitively, but doesn't strip underscores), so both are mapped explicitly
      " below. Pernr/Begda/IcNum do match automatically (same letters once case is ignored).
      DATA: return       TYPE bapiret1,
            ret_key      TYPE bapipakey,
            request_data TYPE zhcm_pid_req.
      CLEAR request_data.
      MOVE-CORRESPONDING pid_wa TO request_data.
      request_data-id_type     = pid_wa-IdType.
      request_data-expiry_date = pid_wa-ExpiryDate.

      CALL FUNCTION 'ZHCM_SIMULATE_PID_REQUEST' DESTINATION 'NONE'
        EXPORTING
          request_data = request_data
          pernr        = pid_wa-Pernr
        IMPORTING
          return       = return
          key          = ret_key.

      IF return-type = 'E'.
        APPEND VALUE #( %tky = pid_wa-%tky ) TO failed-pid.
        APPEND VALUE #( %tky        = pid_wa-%tky
                        %state_area = 'VALIDATE_PID'
                        %msg        = new_message(
                                              id       = return-id
                                              number   = return-number
                                              severity = if_abap_behv_message=>severity-error )
                        %element-Begda = if_abap_behv=>mk-on ) TO reported-pid.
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

CLASS lsc_zhcm_i_pid DEFINITION INHERITING FROM cl_abap_behavior_saver.

  PROTECTED SECTION.

    METHODS save_modified REDEFINITION.

ENDCLASS.

CLASS lsc_zhcm_i_pid IMPLEMENTATION.

  METHOD save_modified.
    IF create-pid IS NOT INITIAL.
      READ ENTITIES OF zhcm_i_pid IN LOCAL MODE
        ENTITY pid
          FIELDS ( RequestId Pernr ename ) WITH CORRESPONDING #( create-pid )
        RESULT DATA(pids).

      LOOP AT pids ASSIGNING FIELD-SYMBOL(<pid_wa>).

        " Seed the approval chain exactly like every other ESS app in this suite - see
        " ZHCM_ESS_APPROV configuration for APP_ID = '09'.
        " NOTE: APP_ID = '09' and workflow task WS95000011 are PROVISIONAL - confirm both
        " against your actual ZHCM_APP_ID/workflow numbering before activating this app
        " (see docs/apps and the accompanying TSD for the same caveat already flagged for
        " Employee Communication Data's pending 04 -> 08 renumbering).
        CALL FUNCTION 'ZHCM_UPDATE_APPROVALS' DESTINATION 'NONE'
          EXPORTING
            requestuuid = <pid_wa>-RequestUuid
            pernr       = <pid_wa>-pernr
            status      = 'I'
            app_id      = '09'.

        DATA: return_code     TYPE syst_subrc,
              workitem_id     TYPE sww_wiid,
              new_status      TYPE swr_wistat,
              input_container TYPE TABLE OF swr_cont,
              message_struct  TYPE TABLE OF swr_mstruc.

        input_container = VALUE #(
                            ( element = 'RequestUuid' value = <pid_wa>-RequestUuid )
                            ( element = 'ENAME'        value = <pid_wa>-ename )
                            ( element = 'APP_ID'        value = '09' ) ).

        CALL FUNCTION 'SAP_WAPI_START_WORKFLOW' DESTINATION 'NONE'
          EXPORTING
            task            = 'WS95000011'
          IMPORTING
            return_code     = return_code
            workitem_id     = workitem_id
            new_status      = new_status
          TABLES
            input_container = input_container.

        IF return_code <> 0.
          CALL FUNCTION 'ZHCM_UPDATE_APPROVALS' DESTINATION 'NONE'
            EXPORTING
              requestuuid = <pid_wa>-RequestUuid
              pernr       = <pid_wa>-pernr
              status      = 'D'
              app_id      = '09'.

          LOOP AT message_struct INTO DATA(msg_wa) WHERE msgty = 'E'.
            APPEND VALUE #( %tky = <pid_wa>-%tky
                            %msg = new_message(
                                        id       = msg_wa-msgid
                                        number   = msg_wa-msgno
                                        v1       = msg_wa-msgv1
                                        v2       = msg_wa-msgv2
                                        v3       = msg_wa-msgv3
                                        v4       = msg_wa-msgv4
                                        severity = if_abap_behv_message=>severity-error )
                            ) TO reported-pid.
          ENDLOOP.
        ELSE.
          <pid_wa>-workitem_id = workitem_id.
          <pid_wa>-return_code = return_code.
          CALL FUNCTION 'ZHCM_UPDATE_WORKITEM' DESTINATION 'NONE'
            EXPORTING
              requestuuid = <pid_wa>-RequestUuid
              workitem_id = <pid_wa>-workitem_id
              return_code = <pid_wa>-return_code
              requestid   = <pid_wa>-RequestId
              pernr       = <pid_wa>-pernr
              app_id      = '09'.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
