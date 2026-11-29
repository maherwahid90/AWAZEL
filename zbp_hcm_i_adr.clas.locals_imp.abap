CLASS lhc_ADR DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR adr RESULT result.

    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR adr RESULT result.

    METHODS setRequestNumber FOR DETERMINE ON SAVE
      IMPORTING keys FOR adr~setRequestNumber.

    METHODS retrieveAddressDetails FOR DETERMINE ON MODIFY
      IMPORTING keys FOR adr~retrieveAddressDetails.

    METHODS validateAdr FOR VALIDATE ON SAVE
      IMPORTING keys FOR adr~validateAdr.

ENDCLASS.

CLASS lhc_ADR IMPLEMENTATION.

  METHOD get_instance_features.
    " %tky must exist as a row in result BEFORE it can be addressed via a table expression -
    " writing straight into a table expression on an empty table raises
    " CX_SY_ITAB_LINE_NOT_FOUND (ITAB_LINE_NOT_FOUND) - see Tickets Request/ECD/Personal Id/
    " Bank Details for where this was found and fixed; written correctly here from the start.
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
    READ ENTITIES OF zhcm_i_adr IN LOCAL MODE
      ENTITY adr
        FIELDS ( RequestId )
        WITH CORRESPONDING #( keys )
      RESULT DATA(adrs).
    DELETE adrs WHERE RequestId IS NOT INITIAL.
    CHECK adrs IS NOT INITIAL.
    "Get max requestId (simple max+1 sequence, same pattern as every other app)
    SELECT SINGLE FROM zhcm_adr_req FIELDS MAX( request_id ) INTO @DATA(max_requestid).
    MODIFY ENTITIES OF zhcm_i_adr IN LOCAL MODE
      ENTITY adr
        UPDATE FIELDS ( RequestId )
        WITH VALUE #( FOR adr IN adrs INDEX INTO i (
                           %tky      = adr-%tky
                           RequestId = max_requestid + i ) ).
  ENDMETHOD.

  METHOD retrieveAddressDetails.
    " "when employee select main address application should retrieve the exist data in
    " system" - look up the employee's current PA0006 record for the chosen address type
    " and pre-fill City/StreetAndHouseNo/PostalCode/District/Begda/Endda with the values
    " already on file; clears them all if no record exists yet for that type, so the
    " employee enters brand-new values.
    READ ENTITIES OF zhcm_i_adr IN LOCAL MODE
      ENTITY adr
        FIELDS ( Pernr AddressType )
        WITH CORRESPONDING #( keys )
      RESULT DATA(adrs).

    LOOP AT adrs ASSIGNING FIELD-SYMBOL(<adr_wa>) WHERE AddressType IS NOT INITIAL.
      SELECT SINGLE ort01, stras, pstlz, ort02, begda, endda FROM pa0006
        INTO ( @<adr_wa>-City, @<adr_wa>-StreetAndHouseNo, @<adr_wa>-PostalCode,
               @<adr_wa>-District, @<adr_wa>-Begda, @<adr_wa>-Endda )
        WHERE pernr = @<adr_wa>-Pernr
          AND subty = @<adr_wa>-AddressType
          AND begda <= @sy-datum AND endda >= @sy-datum.
      IF sy-subrc <> 0.
        CLEAR: <adr_wa>-City, <adr_wa>-StreetAndHouseNo, <adr_wa>-PostalCode,
               <adr_wa>-District, <adr_wa>-Begda, <adr_wa>-Endda.
      ENDIF.
    ENDLOOP.

    MODIFY ENTITIES OF zhcm_i_adr IN LOCAL MODE
      ENTITY adr
        UPDATE FIELDS ( Begda Endda City StreetAndHouseNo PostalCode District )
        WITH CORRESPONDING #( adrs ).
  ENDMETHOD.

  METHOD validateAdr.
    READ ENTITIES OF zhcm_i_adr IN LOCAL MODE
      ENTITY adr
        FIELDS ( Pernr Begda AddressType City StreetAndHouseNo PostalCode District )
        WITH CORRESPONDING #( keys )
      RESULT DATA(adrs).

    LOOP AT adrs INTO DATA(adr_wa).

      " No other own, still-relevant request already changing the same address type.
      SELECT SINGLE request_id FROM zhcm_adr_req
        WHERE pernr = @adr_wa-Pernr AND address_type = @adr_wa-AddressType
          AND req_status IN ( '1', '2' )
        INTO @DATA(exist_req).
      IF exist_req > 0.
        APPEND VALUE #( %tky = adr_wa-%tky ) TO failed-adr.
        APPEND VALUE #( %tky        = adr_wa-%tky
                        %state_area = 'VALIDATE_ADR'
                        %msg        = new_message(
                                              id       = 'ZHCM_MSGS'
                                              number   = '004'
                                              v1       = exist_req
                                              severity = if_abap_behv_message=>severity-error )
                        %element-City = if_abap_behv=>mk-on ) TO reported-adr.
        CONTINUE.
      ENDIF.

      " Simulate the actual PA0006 record this request would create (same idiom as
      " Personal Id Request's validatePid / Bank Details Request's validateBnk), so
      " address errors surface here instead of only when the approved request is
      " eventually replicated into HR master data.
      "
      " NOTE: MOVE-CORRESPONDING alone does not populate ADDRESS_TYPE/STREET_HOUSE_NO -
      " the entity field names ("AddressType"/"StreetAndHouseNo") and the table field
      " names ("ADDRESS_TYPE"/"STREET_HOUSE_NO") are different component name strings,
      " so both are mapped explicitly below (the same gap found on Personal Id Request's
      " ID_TYPE/EXPIRY_DATE and Bank Details Request's BANK_TYPE/BANK_KEY/
      " BANK_ACCOUNT_NUMBER). Pernr/Begda/City/PostalCode/District do match automatically.
      DATA: return       TYPE bapiret1,
            ret_key      TYPE bapipakey,
            request_data TYPE zhcm_adr_req.
      CLEAR request_data.
      MOVE-CORRESPONDING adr_wa TO request_data.
      request_data-address_type    = adr_wa-AddressType.
      request_data-street_house_no = adr_wa-StreetAndHouseNo.

      CALL FUNCTION 'ZHCM_SIMULATE_ADR_REQUEST' DESTINATION 'NONE'
        EXPORTING
          request_data = request_data
          pernr        = adr_wa-Pernr
        IMPORTING
          return       = return
          key          = ret_key.

      IF return-type = 'E'.
        APPEND VALUE #( %tky = adr_wa-%tky ) TO failed-adr.
        APPEND VALUE #( %tky        = adr_wa-%tky
                        %state_area = 'VALIDATE_ADR'
                        %msg        = new_message(
                                              id       = return-id
                                              number   = return-number
                                              severity = if_abap_behv_message=>severity-error )
                        %element-Begda = if_abap_behv=>mk-on ) TO reported-adr.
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

CLASS lsc_zhcm_i_adr DEFINITION INHERITING FROM cl_abap_behavior_saver.

  PROTECTED SECTION.

    METHODS save_modified REDEFINITION.

ENDCLASS.

CLASS lsc_zhcm_i_adr IMPLEMENTATION.

  METHOD save_modified.
    IF create-adr IS NOT INITIAL.
      READ ENTITIES OF zhcm_i_adr IN LOCAL MODE
        ENTITY adr
          FIELDS ( RequestId Pernr ename ) WITH CORRESPONDING #( create-adr )
        RESULT DATA(adrs).

      LOOP AT adrs ASSIGNING FIELD-SYMBOL(<adr_wa>).

        " Seed the approval chain exactly like every other ESS app in this suite - see
        " ZHCM_ESS_APPROV configuration for APP_ID = '11'.
        " NOTE: APP_ID = '11' and workflow task WS95000013 are PROVISIONAL - chosen as
        " the next free slot known from this repo (01 Leave, 02 Overtime, 04/08 ECD,
        " 07 Tickets, 09 Personal Id, 10 Bank Details) - confirm neither collides with
        " anything outside this repo before activating.
        CALL FUNCTION 'ZHCM_UPDATE_APPROVALS' DESTINATION 'NONE'
          EXPORTING
            requestuuid = <adr_wa>-RequestUuid
            pernr       = <adr_wa>-pernr
            status      = 'I'
            app_id      = '11'.

        DATA: return_code     TYPE syst_subrc,
              workitem_id     TYPE sww_wiid,
              new_status      TYPE swr_wistat,
              input_container TYPE TABLE OF swr_cont,
              message_struct  TYPE TABLE OF swr_mstruc.

        input_container = VALUE #(
                            ( element = 'RequestUuid' value = <adr_wa>-RequestUuid )
                            ( element = 'ENAME'        value = <adr_wa>-ename )
                            ( element = 'APP_ID'        value = '11' ) ).

        CALL FUNCTION 'SAP_WAPI_START_WORKFLOW' DESTINATION 'NONE'
          EXPORTING
            task            = 'WS95000013'
          IMPORTING
            return_code     = return_code
            workitem_id     = workitem_id
            new_status      = new_status
          TABLES
            input_container = input_container.

        IF return_code <> 0.
          CALL FUNCTION 'ZHCM_UPDATE_APPROVALS' DESTINATION 'NONE'
            EXPORTING
              requestuuid = <adr_wa>-RequestUuid
              pernr       = <adr_wa>-pernr
              status      = 'D'
              app_id      = '11'.

          LOOP AT message_struct INTO DATA(msg_wa) WHERE msgty = 'E'.
            APPEND VALUE #( %tky = <adr_wa>-%tky
                            %msg = new_message(
                                        id       = msg_wa-msgid
                                        number   = msg_wa-msgno
                                        v1       = msg_wa-msgv1
                                        v2       = msg_wa-msgv2
                                        v3       = msg_wa-msgv3
                                        v4       = msg_wa-msgv4
                                        severity = if_abap_behv_message=>severity-error )
                            ) TO reported-adr.
          ENDLOOP.
        ELSE.
          <adr_wa>-workitem_id = workitem_id.
          <adr_wa>-return_code = return_code.
          CALL FUNCTION 'ZHCM_UPDATE_WORKITEM' DESTINATION 'NONE'
            EXPORTING
              requestuuid = <adr_wa>-RequestUuid
              workitem_id = <adr_wa>-workitem_id
              return_code = <adr_wa>-return_code
              requestid   = <adr_wa>-RequestId
              pernr       = <adr_wa>-pernr
              app_id      = '11'.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
