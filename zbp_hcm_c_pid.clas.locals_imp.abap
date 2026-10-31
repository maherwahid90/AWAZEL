CLASS lhc_PID DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS augment_create FOR MODIFY
      IMPORTING entities FOR CREATE pid.

ENDCLASS.

CLASS lhc_PID IMPLEMENTATION.

  METHOD augment_create.

    DATA: pid_create TYPE TABLE FOR CREATE zhcm_i_pid.

    pid_create = CORRESPONDING #( entities ).
    LOOP AT pid_create ASSIGNING FIELD-SYMBOL(<pid_wa>).
      <pid_wa>-ReqStatus = '1'.
      <pid_wa>-%control-ReqStatus = if_abap_behv=>mk-on.

      SELECT SINGLE pernr FROM pa0105 INTO @<pid_wa>-pernr
        WHERE usrid = @sy-uname AND begda <= @sy-datum AND endda >= @sy-datum AND usrty = '0001'.
      IF sy-subrc = 0.
        SELECT SINGLE ename, PlansTxt, orgehTxt FROM zhcm_employee_help
          INTO ( @<pid_wa>-ename, @<pid_wa>-PlansTxt, @<pid_wa>-OrgehTxt )
          WHERE pernr = @<pid_wa>-Pernr.
      ENDIF.

      <pid_wa>-%control-pernr    = if_abap_behv=>mk-on.
      <pid_wa>-%control-ename    = if_abap_behv=>mk-on.
      <pid_wa>-%control-PlansTxt = if_abap_behv=>mk-on.
      <pid_wa>-%control-OrgehTxt = if_abap_behv=>mk-on.
      <pid_wa>-%control-ReqStatus = if_abap_behv=>mk-on.
    ENDLOOP.

    MODIFY AUGMENTING ENTITIES OF zhcm_i_pid ENTITY pid
      CREATE FIELDS ( Pernr ename ReqStatus PlansTxt OrgehTxt )
      WITH CORRESPONDING #( pid_create ).

  ENDMETHOD.

ENDCLASS.
