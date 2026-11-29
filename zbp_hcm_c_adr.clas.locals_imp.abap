CLASS lhc_ADR DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS augment_create FOR MODIFY
      IMPORTING entities FOR CREATE adr.

ENDCLASS.

CLASS lhc_ADR IMPLEMENTATION.

  METHOD augment_create.

    DATA: adr_create TYPE TABLE FOR CREATE zhcm_i_adr.

    adr_create = CORRESPONDING #( entities ).
    LOOP AT adr_create ASSIGNING FIELD-SYMBOL(<adr_wa>).
      <adr_wa>-ReqStatus = '1'.

      SELECT SINGLE pernr FROM pa0105 INTO @<adr_wa>-pernr
        WHERE usrid = @sy-uname AND begda <= @sy-datum AND endda >= @sy-datum AND usrty = '0001'.
      IF sy-subrc = 0.
        SELECT SINGLE ename, PlansTxt, orgehTxt FROM zhcm_employee_help
          INTO ( @<adr_wa>-ename, @<adr_wa>-PlansTxt, @<adr_wa>-OrgehTxt )
          WHERE pernr = @<adr_wa>-Pernr.
      ENDIF.

      <adr_wa>-%control-pernr    = if_abap_behv=>mk-on.
      <adr_wa>-%control-ename    = if_abap_behv=>mk-on.
      <adr_wa>-%control-PlansTxt = if_abap_behv=>mk-on.
      <adr_wa>-%control-OrgehTxt = if_abap_behv=>mk-on.
      <adr_wa>-%control-ReqStatus = if_abap_behv=>mk-on.
    ENDLOOP.

    MODIFY AUGMENTING ENTITIES OF zhcm_i_adr ENTITY adr
      CREATE FIELDS ( Pernr ename ReqStatus PlansTxt OrgehTxt )
      WITH CORRESPONDING #( adr_create ).

  ENDMETHOD.

ENDCLASS.
