CLASS lhc_BNK DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS augment_create FOR MODIFY
      IMPORTING entities FOR CREATE bnk.

ENDCLASS.

CLASS lhc_BNK IMPLEMENTATION.

  METHOD augment_create.

    DATA: bnk_create TYPE TABLE FOR CREATE zhcm_i_bnk.

    bnk_create = CORRESPONDING #( entities ).
    LOOP AT bnk_create ASSIGNING FIELD-SYMBOL(<bnk_wa>).
      <bnk_wa>-ReqStatus      = '1'.
      <bnk_wa>-Endda          = '99991231'.
      <bnk_wa>-BankType       = '01'.
      <bnk_wa>-PaymentMethod  = 'E'.

      SELECT SINGLE pernr FROM pa0105 INTO @<bnk_wa>-pernr
        WHERE usrid = @sy-uname AND begda <= @sy-datum AND endda >= @sy-datum AND usrty = '0001'.
      IF sy-subrc = 0.
        SELECT SINGLE ename, PlansTxt, orgehTxt FROM zhcm_employee_help
          INTO ( @<bnk_wa>-ename, @<bnk_wa>-PlansTxt, @<bnk_wa>-OrgehTxt )
          WHERE pernr = @<bnk_wa>-Pernr.
      ENDIF.

      <bnk_wa>-%control-pernr          = if_abap_behv=>mk-on.
      <bnk_wa>-%control-ename          = if_abap_behv=>mk-on.
      <bnk_wa>-%control-PlansTxt       = if_abap_behv=>mk-on.
      <bnk_wa>-%control-OrgehTxt       = if_abap_behv=>mk-on.
      <bnk_wa>-%control-ReqStatus      = if_abap_behv=>mk-on.
      <bnk_wa>-%control-Endda          = if_abap_behv=>mk-on.
      <bnk_wa>-%control-BankType       = if_abap_behv=>mk-on.
      <bnk_wa>-%control-PaymentMethod  = if_abap_behv=>mk-on.
    ENDLOOP.

    MODIFY AUGMENTING ENTITIES OF zhcm_i_bnk ENTITY bnk
      CREATE FIELDS ( Pernr ename ReqStatus PlansTxt OrgehTxt Endda BankType PaymentMethod )
      WITH CORRESPONDING #( bnk_create ).

  ENDMETHOD.

ENDCLASS.
