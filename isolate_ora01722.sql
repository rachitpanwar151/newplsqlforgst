-- STEP 1: Test just the WHERE clause date logic in isolation (no other columns)
-- Replace the date values below with whatever P_FROM_DATE/P_TO_DATE you actually passed
DECLARE
  v_from VARCHAR2(30) := '2026/07/06 00:00:00';
  v_to   VARCHAR2(30) := '2026/08/06 00:00:00';
  v_cnt  NUMBER;
BEGIN
  SELECT COUNT(*)
  INTO v_cnt
  FROM cux_rst_dc_header a, cux_rst_dc_line b
  WHERE a.dc_id = b.dc_id
  AND TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR'))
      BETWEEN NVL(TRUNC(TO_DATE(v_from,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
          AND NVL(TRUNC(TO_DATE(v_to,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')));
  DBMS_OUTPUT.PUT_LINE('Step 1 (WHERE clause only) - Row count: ' || v_cnt);
END;
/

-- STEP 2: If Step 1 passes, test each computed date column individually for the same rows
DECLARE
  v_from VARCHAR2(30) := '2026/07/06 00:00:00';
  v_to   VARCHAR2(30) := '2026/08/06 00:00:00';
  v_cnt  NUMBER;
BEGIN
  -- CHALLAN_DATE
  SELECT COUNT(*) INTO v_cnt FROM (
    SELECT TO_CHAR(TO_DATE(substr(a.dc_date,1,10),'DD-MM-RR'),'DD-MM-YYYY') CHALLAN_DATE
    FROM cux_rst_dc_header a, cux_rst_dc_line b
    WHERE a.dc_id = b.dc_id
    AND TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR'))
        BETWEEN NVL(TRUNC(TO_DATE(v_from,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
            AND NVL(TRUNC(TO_DATE(v_to,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
  );
  DBMS_OUTPUT.PUT_LINE('Step 2a (CHALLAN_DATE) - OK, count: ' || v_cnt);

  -- RGP_REC_DATE
  SELECT COUNT(*) INTO v_cnt FROM (
    SELECT TO_CHAR(TO_DATE(SUBSTR(b.recvd_date,1,10),'DD-MM-RR'),'DD-MM-YYYY') RGP_REC_DATE
    FROM cux_rst_dc_header a, cux_rst_dc_line b
    WHERE a.dc_id = b.dc_id
    AND TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR'))
        BETWEEN NVL(TRUNC(TO_DATE(v_from,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
            AND NVL(TRUNC(TO_DATE(v_to,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
  );
  DBMS_OUTPUT.PUT_LINE('Step 2b (RGP_REC_DATE) - OK, count: ' || v_cnt);

  -- DURATION
  SELECT COUNT(*) INTO v_cnt FROM (
    SELECT TO_CHAR(TO_DATE(SUBSTR(a.duration_of_process,1,10),'DD-MM-RR'),'DD-MM-YYYY') DURATION
    FROM cux_rst_dc_header a, cux_rst_dc_line b
    WHERE a.dc_id = b.dc_id
    AND TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR'))
        BETWEEN NVL(TRUNC(TO_DATE(v_from,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
            AND NVL(TRUNC(TO_DATE(v_to,'YYYY/MM/DD HH24:MI:SS')), TRUNC(TO_DATE(SUBSTR(a.dc_date,1,10),'DD-MM-RR')))
  );
  DBMS_OUTPUT.PUT_LINE('Step 2c (DURATION) - OK, count: ' || v_cnt);
END;
/

-- STEP 3: If steps 1-2 all pass, the issue is likely in one of the untouched columns
-- (BASE_AMOUNT, TAX_RATE, CGST_AMOUNT, SGST_AMOUNT, IGST_AMOUNT, TAX_AMOUNT, TOTAL_AMOUNT,
--  QUANTITY, PRICE, RECVD_QTY, or one of the correlated subqueries like DISTANCE, TRANS_ID etc.)
-- Run the FULL Q_1 query as-is with bind variables substituted, inside the same date range,
-- and if it fails, comment out column groups from the SELECT list (in pairs) to bisect
-- which specific column throws ORA-01722.
