CREATE OR REPLACE PACKAGE CUX_SW_RCM_EINV_PKG IS
  /*==========================================================================
  * Copyright (c) 2026 Sunwoda Electronics India Pvt Ltd.
  * All rights reserved. Confidential and proprietary.
  *===========================================================================
  * Object Name  : CUX_SW_RCM_EINV_PKG
  * Object Type  : Package Specification
  * Schema       : APPS
  * Module       : GST E-Invoicing (Reverse Charge Mechanism)
  * Developer    : Rpanwar
  * Created On   : 22-DEC-2026
  * Version      : 1.0
  *
  * Description  : Generates RCM self-invoice e-invoice staging data from
  *                manual GL journals of category
  *                'CUX Manual Purchase - RCM', for unregistered suppliers.
  *                Supply types:
  *                  RCMDOM - Domestic (currency INR)
  *                  RCMIMP - Import   (currency other than INR)
  *
  * Target Tables: CUX_SW_EINV_STG_HEADER
  *                CUX_SW_EINV_STG_LINE
  *
  * Change History:
  * Version  Date         Developer  Description
  * -------  -----------  ---------  -----------------------------------------
  * 1.0      22-DEC-2026  Rpanwar    Initial version
  *==========================================================================*/

  /*--------------------------------------------------------------------------
  * Procedure   : INSERT_DATA_STAGING
  * Description : Picks up all new eligible RCM journals and inserts header
  *               and line records into the e-invoice staging tables.
  * Called From : Oracle EBS Concurrent Program (no input parameters)
  * Parameters  :
  *   RETCODE  OUT NUMBER    Concurrent program completion status
  *                          (0 = Success, 1 = Warning, 2 = Error)
  *   ERRBUF   OUT VARCHAR2  Concurrent program completion message
  *--------------------------------------------------------------------------*/
  PROCEDURE INSERT_DATA_STAGING(
    RETCODE OUT NUMBER,
    ERRBUF  OUT VARCHAR2
  );

  /*--------------------------------------------------------------------------
  * Function    : NEXT_DOC_NO
  * Description : Returns the next RCM self-invoice document number for the
  *               given organization and document date.
  * Parameters  :
  *   P_ORG_CODE  IN VARCHAR2  Inventory organization code (e.g. 523, 528)
  *   P_DOC_DATE  IN DATE      Self-invoice document date
  * Returns     : VARCHAR2     Document number
  *--------------------------------------------------------------------------*/
  FUNCTION NEXT_DOC_NO(
    P_ORG_CODE IN VARCHAR2,
    P_DOC_DATE IN DATE
  ) RETURN VARCHAR2;

END CUX_SW_RCM_EINV_PKG;
/
-----------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY CUX_SW_RCM_EINV_PKG IS
  /*==========================================================================
  * Copyright (c) 2026 Sunwoda Electronics India Pvt Ltd.
  * All rights reserved. Confidential and proprietary.
  *===========================================================================
  * Object Name  : CUX_SW_RCM_EINV_PKG
  * Object Type  : Package Body
  * Schema       : APPS
  * Module       : GST E-Invoicing (Reverse Charge Mechanism)
  * Developer    : Rpanwar
  * Created On   : 22-DEC-2026
  * Version      : 1.0
  *
  * Description  : Implementation of RCM self-invoice e-invoice staging
  *                for supply types RCMDOM and RCMIMP.
  *
  * Change History:
  * Version  Date         Developer  Description
  * -------  -----------  ---------  -----------------------------------------
  * 1.0      22-DEC-2026  Rpanwar    Initial version
  *==========================================================================*/

  /*--------------------------------------------------------------------------
  * Global Constants
  *--------------------------------------------------------------------------*/
  -- Transaction source identifier for RCM records originating from GL
  C_TRX_SOURCE CONSTANT VARCHAR2(10) := 'GL_RCM';

  -- Permitted tolerance for tax amount differences
  C_TAX_TOL    CONSTANT NUMBER := 1;

  -- Go-live cut-off date for RCM e-invoicing
  C_FROM_DATE  CONSTANT DATE := TO_DATE('01-11-2026', 'DD-MM-YYYY');

  -- Dispatch From trade name for import (RCMIMP) documents
  C_IMP_DISP_TRADE_NAME CONSTANT VARCHAR2(100) := NULL;

  /*--------------------------------------------------------------------------
  * Procedure   : LOG_MSG
  * Type        : Private
  * Description : Writes a message to the concurrent program log file and to
  *               DBMS_OUTPUT (first 250 characters) for debugging.
  * Parameters  :
  *   P_MSG  IN VARCHAR2  Message text to be logged
  *--------------------------------------------------------------------------*/
  PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
  BEGIN
    FND_FILE.PUT_LINE(FND_FILE.LOG, P_MSG);

    BEGIN
      DBMS_OUTPUT.PUT_LINE(SUBSTR(P_MSG, 1, 250));
    EXCEPTION
      -- DBMS_OUTPUT errors (e.g. buffer overflow) must not stop processing
      WHEN OTHERS THEN
        NULL;
    END;
  END LOG_MSG;


  /*--------------------------------------------------------------------------
  * Procedure   : ADD_ERR
  * Type        : Private
  * Description : Appends an error message to the error buffer, using ' | '
  *               as the separator. A message that would take the buffer to
  *               3900 characters or more is not appended.
  * Parameters  :
  *   P_ERR  IN OUT VARCHAR2  Accumulated error text
  *   P_MSG  IN     VARCHAR2  Error message to append
  *--------------------------------------------------------------------------*/
  PROCEDURE ADD_ERR(
    P_ERR IN OUT VARCHAR2,
    P_MSG IN VARCHAR2
  ) IS
  BEGIN
    IF P_ERR IS NULL THEN
      P_ERR := SUBSTR(P_MSG, 1, 3900);
    ELSIF LENGTH(P_ERR) + LENGTH(P_MSG) + 3 < 3900 THEN
      P_ERR := P_ERR || ' | ' || P_MSG;
    END IF;
  END ADD_ERR;

  /*--------------------------------------------------------------------------
  * Function    : IS_DIGITS
  * Type        : Private
  * Description : Checks that a value contains only digits and that its
  *               length is within the given range.
  * Parameters  :
  *   P      IN VARCHAR2  Value to validate
  *   P_MIN  IN NUMBER    Minimum length
  *   P_MAX  IN NUMBER    Maximum length
  * Returns     : BOOLEAN   TRUE if valid; FALSE if NULL or invalid
  *--------------------------------------------------------------------------*/
  FUNCTION IS_DIGITS(
    P     IN VARCHAR2,
    P_MIN IN NUMBER,
    P_MAX IN NUMBER
  ) RETURN BOOLEAN IS
  BEGIN
    IF P IS NULL THEN
      RETURN FALSE;
    END IF;

    IF LENGTH(P) < P_MIN OR LENGTH(P) > P_MAX THEN
      RETURN FALSE;
    END IF;

    -- TRANSLATE removes all digits; a NULL result means digits only
    RETURN TRANSLATE(P, 'x0123456789', 'x') IS NULL;
  END IS_DIGITS;

  /*--------------------------------------------------------------------------
  * Function    : STATE_CODE
  * Type        : Private
  * Description : Converts a state name to its 2-digit GST state code.
  *               Codes '07' and '09' are returned unchanged.
  * Parameters  :
  *   P_STATE  IN VARCHAR2  State name, or code '07' / '09'
  * Returns     : VARCHAR2    GST state code; NULL if not recognised
  *--------------------------------------------------------------------------*/
  FUNCTION STATE_CODE(P_STATE IN VARCHAR2)
    RETURN VARCHAR2 IS

    L_ST VARCHAR2(100) := UPPER(TRIM(P_STATE));

  BEGIN
    RETURN CASE
      WHEN L_ST IN ('07', '09') THEN L_ST
      -- CHR(38) is the ampersand; avoids substitution prompts in SQL*Plus
      WHEN L_ST IN ('JAMMU AND KASHMIR',
                    'JAMMU ' || CHR(38) || ' KASHMIR') THEN '01'
      WHEN L_ST = 'HIMACHAL PRADESH' THEN '02'
      WHEN L_ST = 'PUNJAB' THEN '03'
      WHEN L_ST = 'CHANDIGARH' THEN '04'
      WHEN L_ST IN ('UTTARAKHAND', 'UTTARANCHAL') THEN '05'
      WHEN L_ST = 'HARYANA' THEN '06'
      WHEN L_ST IN ('DELHI', 'NEW DELHI') THEN '07'
      WHEN L_ST = 'RAJASTHAN' THEN '08'
      WHEN L_ST = 'UTTAR PRADESH' THEN '09'
      WHEN L_ST = 'BIHAR' THEN '10'
      WHEN L_ST = 'SIKKIM' THEN '11'
      WHEN L_ST = 'ARUNACHAL PRADESH' THEN '12'
      WHEN L_ST = 'NAGALAND' THEN '13'
      WHEN L_ST = 'MANIPUR' THEN '14'
      WHEN L_ST = 'MIZORAM' THEN '15'
      WHEN L_ST = 'TRIPURA' THEN '16'
      WHEN L_ST = 'MEGHALAYA' THEN '17'
      WHEN L_ST = 'ASSAM' THEN '18'
      WHEN L_ST = 'WEST BENGAL' THEN '19'
      WHEN L_ST = 'JHARKHAND' THEN '20'
      WHEN L_ST IN ('ODISHA', 'ORISSA') THEN '21'
      WHEN L_ST IN ('CHHATTISGARH', 'CHATTISGARH') THEN '22'
      WHEN L_ST = 'MADHYA PRADESH' THEN '23'
      WHEN L_ST = 'GUJARAT' THEN '24'
      WHEN L_ST IN ('DADRA AND NAGAR HAVELI AND DAMAN AND DIU',
                    'DADRA AND NAGAR HAVELI',
                    'DAMAN AND DIU') THEN '26'
      WHEN L_ST = 'MAHARASHTRA' THEN '27'
      WHEN L_ST = 'KARNATAKA' THEN '29'
      WHEN L_ST = 'GOA' THEN '30'
      WHEN L_ST = 'LAKSHADWEEP' THEN '31'
      WHEN L_ST = 'KERALA' THEN '32'
      WHEN L_ST = 'TAMIL NADU' THEN '33'
      WHEN L_ST IN ('PUDUCHERRY', 'PONDICHERRY') THEN '34'
      WHEN L_ST IN ('ANDAMAN AND NICOBAR ISLANDS',
                    'ANDAMAN ' || CHR(38) || ' NICOBAR ISLANDS') THEN '35'
      WHEN L_ST = 'TELANGANA' THEN '36'
      WHEN L_ST = 'ANDHRA PRADESH' THEN '37'
      WHEN L_ST = 'LADAKH' THEN '38'
      ELSE NULL
    END;
  END STATE_CODE;

  /*--------------------------------------------------------------------------
  * Function    : NEXT_DOC_NO
  * Type        : Public
  * Description : Generates the next self-invoice document number from
  *               CUX_SW_RCM_DOC_SEQ. The sequence resets daily and is shared
  *               by all organizations under the key 'SWDCH'.
  *               The sequence row stays locked until the caller commits or
  *               rolls back.
  * Format      : SWDCH + YYYYMMDD + 3-digit serial
  * Parameters  :
  *   P_ORG_CODE  IN VARCHAR2  Not used in the number or sequence key
  *   P_DOC_DATE  IN DATE      Document date (mandatory)
  * Returns     : VARCHAR2       Document number (16 characters)
  * Exceptions  : -20001         Document date is NULL
  *--------------------------------------------------------------------------*/
  FUNCTION NEXT_DOC_NO(
    P_ORG_CODE IN VARCHAR2,
    P_DOC_DATE IN DATE
  ) RETURN VARCHAR2 IS

    L_ORG    VARCHAR2(10) := 'SWDCH';
    L_PERIOD VARCHAR2(8)  := TO_CHAR(P_DOC_DATE, 'YYYYMMDD');
    L_NO     NUMBER;

  BEGIN

    IF P_DOC_DATE IS NULL THEN
      RAISE_APPLICATION_ERROR(-20001, 'Document date cannot be NULL');
    END IF;

    BEGIN

      -- Lock the day's sequence row to serialise concurrent sessions
      SELECT LAST_NO
        INTO L_NO
        FROM CUX_SW_RCM_DOC_SEQ
       WHERE ORG_CODE = L_ORG
         AND PERIOD_YYMM = L_PERIOD
         FOR UPDATE;

      L_NO := L_NO + 1;

      UPDATE CUX_SW_RCM_DOC_SEQ
         SET LAST_NO = L_NO,
             LAST_UPDATE_DATE = SYSDATE
       WHERE ORG_CODE = L_ORG
         AND PERIOD_YYMM = L_PERIOD;

    EXCEPTION
      -- First document of the day: create the sequence row
      WHEN NO_DATA_FOUND THEN

        BEGIN

          INSERT INTO CUX_SW_RCM_DOC_SEQ
            (ORG_CODE,
             PERIOD_YYMM,
             LAST_NO)
          VALUES
            (L_ORG,
             L_PERIOD,
             1);

          L_NO := 1;

        EXCEPTION
          -- Another session created the row first: lock and increment it
          WHEN DUP_VAL_ON_INDEX THEN

            SELECT LAST_NO
              INTO L_NO
              FROM CUX_SW_RCM_DOC_SEQ
             WHERE ORG_CODE = L_ORG
               AND PERIOD_YYMM = L_PERIOD
               FOR UPDATE;

            L_NO := L_NO + 1;

            UPDATE CUX_SW_RCM_DOC_SEQ
               SET LAST_NO = L_NO,
                   LAST_UPDATE_DATE = SYSDATE
             WHERE ORG_CODE = L_ORG
               AND PERIOD_YYMM = L_PERIOD;

        END;
    END;

    RETURN 'SWDCH' || L_PERIOD || LPAD(TO_CHAR(L_NO), 3, '0');

  END NEXT_DOC_NO;


  /*--------------------------------------------------------------------------
  * Procedure   : INSERT_DATA_STAGING
  * Type        : Public (Main Concurrent Program)
  * Description : Picks up new eligible RCM journals, validates them and
  *               inserts header and line records into the e-invoice staging
  *               tables.
  * Parameters  :
  *   RETCODE  OUT NUMBER    Concurrent program completion status
  *   ERRBUF   OUT VARCHAR2  Concurrent program completion message
  *--------------------------------------------------------------------------*/
  PROCEDURE INSERT_DATA_STAGING(
    RETCODE OUT NUMBER,
    ERRBUF  OUT VARCHAR2
  ) IS

    -- Processing and document reference variables
    L_FLAG                    VARCHAR2(2) := 'Y';    -- Processing flag
    L_SOURCE_VENDOR_INV_NO    VARCHAR2(100);         -- Source vendor invoice no.
    L_GENERATED_VENDOR_INV_NO VARCHAR2(100);         -- Generated self-invoice no.

    -- Validation and header variables
    L_ERR       VARCHAR2(4000);                      -- Accumulated error text
    L_DOC_FLAG  VARCHAR2(5);                         -- Document status flag
    L_FOREIGN   BOOLEAN;                             -- TRUE for foreign supplier
    L_HDR_ID    NUMBER;                              -- Staging header ID
    L_SUP_STATE VARCHAR2(5);                         -- Supplier GST state code
    L_SUP_PIN   VARCHAR2(10);                        -- Supplier PIN code
    L_INV_DATE  DATE;                                -- Self-invoice date
    L_HAS_IGST  BOOLEAN;                             -- TRUE if IGST present
    L_HAS_CGST  BOOLEAN;                             -- TRUE if CGST present

    -- Run summary counters
    N_OK   NUMBER := 0;                              -- Successful documents
    N_ERR  NUMBER := 0;                              -- Validation errors
    N_FAIL NUMBER := 0;                              -- Processing failures


    -------------------------------------------------------------------
    -- DOCUMENT CURSOR
    -- One row per JE + supplier + supplier invoice
    -------------------------------------------------------------------
    CURSOR INV_CUR IS

      SELECT D.JE_HEADER_ID,
             D.SUPPLIER_CODE,
             D.VENDOR_INV_NO,
             D.DOC_DT,
             D.VENDOR_INV_DATE_TXT,
             D.ORG_CODE,
             S.FLEX_VALUE SUP_FLEX,
             O.ORGANIZATION_CODE ORG_FLEX,
             S.BILL_TO_PIN_CODE SUP_PIN_RAW,
             O.OPERATING_UNIT_ID OU,
             O.ORGANIZATION_ID INV_ORG,
             SUBSTR(O.GSTIN_NUMBER, 1, 20) LOCATION_GSTIN,
             SUBSTR(O.COMPANY_NAME, 1, 100) LOCATION_NAME,
             TO_CHAR(D.DOC_DT, 'MMYYYY') RETURN_PERIOD,
             'EINV' PURPOSE,
             'EINV' AUTO_PUSH_OR_GENERATE,
             D.SUPPLY_TYPE,
             'INV' DOC_TYPE,
             DECODE(D.SUPPLY_TYPE, 'RCMIMP', 'IMPS', 'B2C') TRANS_TYPE,

             TO_CHAR(TRUNC(D.DOC_DT), 'DD-MM-YYYY') DOC_DATE,

             -- Supplier / Bill From
             DECODE(D.SUPPLY_TYPE, 'RCMIMP', 'URP', NULL)
               BILL_FROM_GSTIN,

             SUBSTR(S.DESCRIPTION, 1, 100)
               BILL_FROM_LEGAL_NAME,

             SUBSTR(S.DESCRIPTION, 1, 100)
               BILL_FROM_TRADE_NAME,

             SUBSTR(D.SUPPLIER_CODE, 1, 50)
               BILL_FROM_VENDOR_CODE,

             SUBSTR(S.BILL_TO_ADDRESS1, 1, 100)
               BILL_FROM_ADDRESS1,

             SUBSTR(S.BILL_TO_ADDRESS2, 1, 100)
               BILL_FROM_ADDRESS2,

             SUBSTR(UPPER(S.BILL_TO_CITY), 1, 60)
               BILL_FROM_CITY,

             DECODE(D.SUPPLY_TYPE,
                    'RCMIMP', 'OTHER COUNTRIES',
                    SUBSTR(S.BILL_TO_STATE, 1, 100))
               BILL_FROM_STATE_NAME,

             '' DISP_FROM_TRADE_NAME,

             -- Sunwoda / Bill To
             SUBSTR(O.GSTIN_NUMBER, 1, 20)
               BILL_TO_GSTIN,

             SUBSTR(O.COMPANY_NAME, 1, 100)
               BILL_TO_LEGAL_NAME,

             SUBSTR(O.COMPANY_NAME, 1, 100)
               BILL_TO_TRADE_NAME,

             SUBSTR(O.ADDRESS_LINE_1, 1, 100)
               BILL_TO_ADDRESS1,

             SUBSTR(O.ADDRESS_LINE_2, 1, 100)
               BILL_TO_ADDRESS2,

             SUBSTR(UPPER(O.CITY), 1, 100)
               BILL_TO_CITY,

             SUBSTR(O.GSTIN_NUMBER, 1, 2)
               BILL_TO_STATE_CODE,

             SUBSTR(O.STATE, 1, 100)
               BILL_TO_STATE_NAME,

             SUBSTR(O.POSTAL_CODE, 1, 10)
               BILL_TO_PIN_CODE,

             -- Ship To
             SUBSTR(O.GSTIN_NUMBER, 1, 20)
               SHIP_TO_GSTIN,

             SUBSTR(O.COMPANY_NAME, 1, 100)
               SHIP_TO_LEGAL_NAME,

             SUBSTR(O.COMPANY_NAME, 1, 100)
               SHIP_TO_TRADE_NAME,

             SUBSTR(O.ADDRESS_LINE_1, 1, 100)
               SHIP_TO_ADDRESS1,

             SUBSTR(O.ADDRESS_LINE_2, 1, 100)
               SHIP_TO_ADDRESS2,

             SUBSTR(UPPER(O.CITY), 1, 100)
               SHIP_TO_CITY,

             SUBSTR(O.GSTIN_NUMBER, 1, 2)
               SHIP_TO_STATE_CODE,

             SUBSTR(O.STATE, 1, 100)
               SHIP_TO_STATE_NAME,

             SUBSTR(O.POSTAL_CODE, 1, 10)
               SHIP_TO_PIN_CODE,

             SUBSTR('Supplier invoice ' || D.VENDOR_INV_NO, 1, 100)
               REF_DOCUMENT_REMARKS,

             'INR' DOCUMENT_CURRENCY_CODE,

             CAST(NULL AS VARCHAR2(10))
               DESTINATION_COUNTRY,

             SUBSTR(O.GSTIN_NUMBER, 1, 2)
               POS,

             ROUND(D.TOT_TAXABLE + D.TOT_CGST + D.TOT_SGST
                   + D.TOT_IGST, 2)
               DOC_VALUE,

             -- Changed by RPanwar on 18-Dec-2026
             -- Earlier Y was rejected by API validation VAL0258.
          'Y' REVERSE_CHARGE,

             'N' CLAIM_REFUND,
             'N' UNDER_IGST_ACT,
             'N' REFUND_ELIGIBILITY,
             'N' AVAIL_PROVISIONAL_ITC,

             SUBSTR(D.JE_NAME, 1, 39) CUSTOM1,
             TO_CHAR(SYSDATE, 'dd-mm-yyyy, HH24:MI:SS') CUSTOM2,
             SUBSTR(D.JE_NAME, 1, 60) ORDER_NUMBER,

             SUBSTR(TO_CHAR(D.JE_HEADER_ID), 1, 200) ATTRIBUTE4,
             TO_CHAR(D.DOC_DT, 'DD-MM-YYYY') ATTRIBUTE5,
             SUBSTR(D.VENDOR_INV_NO, 1, 200) ATTRIBUTE6,
             SUBSTR(D.VENDOR_INV_DATE_TXT, 1, 10) ATTRIBUTE7,
             SUBSTR(TO_CHAR(D.JE_BATCH_ID), 1, 200) ATTRIBUTE8,
             SUBSTR(D.PERIOD_NAME, 1, 200) ATTRIBUTE9,
             D.CURR ATTRIBUTE10,
             TO_CHAR(ROUND(D.TOT_ENTERED, 2)) ATTRIBUTE11,
             TO_CHAR(D.JE_CONVERSION_RATE) ATTRIBUTE12,

             'N' EWB_APPLICABLE

        FROM
          (SELECT V.JE_HEADER_ID,
                  V.SUPPLIER_CODE,
                  V.VENDOR_INV_NO,

                  MAX(V.JE_NAME) JE_NAME,
                  MAX(V.JE_BATCH_ID) JE_BATCH_ID,
                  MAX(V.PERIOD_NAME) PERIOD_NAME,
                  MAX(V.DOC_DATE) DOC_DT,

                  NVL(UPPER(TRIM(MAX(V.JE_CURRENCY_CODE))), 'INR')
                    CURR,

                  MAX(V.JE_CONVERSION_RATE) JE_CONVERSION_RATE,
                  MAX(V.ORG_CODE) ORG_CODE,
                  MAX(V.VENDOR_INV_DATE_TXT) VENDOR_INV_DATE_TXT,

                  CASE
                    WHEN EXISTS
                      (SELECT 1
                         FROM CUX_SW_CUSTOMER_SUPPLIER_V CS
                        WHERE CS.FLEX_VALUE = V.SUPPLIER_CODE
                          AND REGEXP_REPLACE(
                                UPPER(TRIM(CS.DESCRIPTION)),
                                '[[:space:]]+',
                                ' '
                              ) IN
                              ('SEA GLOBAL SCM LTD',
                               'TRANSWILL EXPRESS (SHENZHEN) CO., LTD',
                               'XIAMEN CENTER INTERNATIONAL CARGO TRANSPORTATION CO LTD',
                               'SINOPOST INTERNATIONAL FORWARDING COMPANY LIMITED中邮国际货代有限公司',
                               'GORGEOUS OCEAN INTERNATIONAL LOGISTICS CO.LTD.',
                               'HAN-S MP LASER TECHNOLOGY CO LTD')
                      )
                    THEN 'RCMIMP'
                    ELSE 'RCMDOM'
                  END SUPPLY_TYPE,

                  SUM(NVL(V.TAXABLE_AMT, 0)) TOT_TAXABLE,
                  SUM(NVL(V.TAXABLE_ENTERED, 0)) TOT_ENTERED,
                  SUM(NVL(V.CGST_AMT, 0)) TOT_CGST,
                  SUM(NVL(V.SGST_AMT, 0)) TOT_SGST,
                  SUM(NVL(V.IGST_AMT, 0)) TOT_IGST

             FROM CUX_SW_RCM_EINV_SRC_V V

            WHERE TRUNC(V.DOC_DATE) >= C_FROM_DATE

              /*
              -- Testing only: uncomment for one JV
              AND V.JE_HEADER_ID = 4145027
              AND V.SUPPLIER_CODE = '25305364'
              AND V.VENDOR_INV_NO = 'XCIC-001'
              */

              AND NOT EXISTS
                  (SELECT 1
                     FROM CUX_SW_EINV_STG_HEADER XX
                    WHERE XX.TRX_SOURCE = C_TRX_SOURCE
                      AND XX.ATTRIBUTE4 = TO_CHAR(V.JE_HEADER_ID)
                      AND XX.BILL_FROM_VENDOR_CODE = V.SUPPLIER_CODE
                      AND XX.ATTRIBUTE6 = V.VENDOR_INV_NO
                      AND XX.PROCESS_FLAG IN
                          ('N', 'P', 'PP', 'Y', 'WIP', 'IP'))

            GROUP BY V.JE_HEADER_ID,
                     V.SUPPLIER_CODE,
                     V.VENDOR_INV_NO
          ) D,

          (SELECT *
             FROM
               (SELECT X.*,
                       ROW_NUMBER() OVER
                         (PARTITION BY X.ORGANIZATION_CODE
                              ORDER BY X.ORGANIZATION_ID) RN_O
                  FROM CUX_SW_ORG_DETAILS_V X)
            WHERE RN_O = 1
          ) O,

          (SELECT *
             FROM
               (SELECT X.*,
                       ROW_NUMBER() OVER
                         (PARTITION BY X.FLEX_VALUE
                              ORDER BY X.FLEX_VALUE) RN_S
                  FROM CUX_SW_CUSTOMER_SUPPLIER_V X)
            WHERE RN_S = 1
          ) S

       WHERE O.ORGANIZATION_CODE(+) = D.ORG_CODE
         AND S.FLEX_VALUE(+) = D.SUPPLIER_CODE

       ORDER BY D.JE_HEADER_ID,
                D.SUPPLIER_CODE,
                D.VENDOR_INV_NO;

    -------------------------------------------------------------------
    -- DOCUMENT LINE CURSOR
    -------------------------------------------------------------------
    CURSOR INV_LINE_CUR(
      P_JE  NUMBER,
      P_SUP VARCHAR2,
      P_INV VARCHAR2
    ) IS

      SELECT NULL HEADER_ID,
             NULL LINE_ID,

             ROW_NUMBER() OVER
               (ORDER BY V.JE_LINE_NUM, V.GRP_ID) SERIAL_NUMBER,

             CASE
               WHEN SUBSTR(TRIM(V.HSN_MIN), 1, 2) LIKE '99%'
               THEN 'Y'
               ELSE 'N'
             END IS_SERVICE,

             TRIM(V.HSN_MIN) HSN,

             -- Changed by RPanwar on 18-Dec-2026
             -- Ensure ItemName has minimum 3 characters.
             CASE
               WHEN LENGTH(TRIM(V.DESCR)) >= 3
               THEN SUBSTR(TRIM(V.DESCR), 1, 100)
               ELSE 'RCM Supply'
             END ITEM_NAME,

             -- RCM description based on GL account code (SEGMENT4)
             CASE
               WHEN V.GL_ACCOUNT_CODE = '22210125'
                 THEN 'Taxes payable-CGST-RCM'
               WHEN V.GL_ACCOUNT_CODE = '22210126'
                 THEN 'Taxes payable-SGST-RCM'
               WHEN V.GL_ACCOUNT_CODE = '22210127'
                 THEN 'Taxes payable-IGST-RCM'
               ELSE 'RCM supply SAC ' || TRIM(V.HSN_MIN)
             END ATTRIBUTE2,

             NVL(SUBSTR(V.UOM, 1, 8), 'OTH') UQC,
             V.QTY_N QUANTITY,

             CASE
               WHEN NVL(V.IGST_AMT, 0) <> 0
               THEN NVL(V.IGST_RATE, 0)
               ELSE NVL(V.CGST_RATE, 0) + NVL(V.SGST_RATE, 0)
             END RATE,

             ROUND(NVL(V.TAXABLE_AMT, 0) / V.QTY_N, 2)
               PRICE_PER_QUANTITY,

             0 DISCOUNT_AMOUNT,
             ROUND(NVL(V.TAXABLE_AMT, 0), 2) GROSS_AMOUNT,
             0 OTHER_CHARGES,
             ROUND(NVL(V.TAXABLE_AMT, 0), 2) TAXABLE_VALUE,

             CASE
               WHEN NVL(V.IGST_AMT, 0) <> 0
               THEN ROUND(V.IGST_AMT, 2)
               ELSE NULL
             END IGST_AMOUNT,

             CASE
               WHEN NVL(V.IGST_AMT, 0) = 0
                AND NVL(V.CGST_AMT, 0) <> 0
               THEN ROUND(V.CGST_AMT, 2)
               ELSE NULL
             END CGST_AMOUNT,

             CASE
               WHEN NVL(V.IGST_AMT, 0) = 0
                AND NVL(V.SGST_AMT, 0) <> 0
               THEN ROUND(V.SGST_AMT, 2)
               ELSE NULL
             END SGST_AMOUNT,

             ROUND(NVL(V.TAXABLE_AMT, 0)
                   + NVL(V.CGST_AMT, 0)
                   + NVL(V.SGST_AMT, 0)
                   + NVL(V.IGST_AMT, 0), 2)
               ITEM_TOTAL,

             SUBSTR(V.GRP_ID, 1, 200) ATTRIBUTE1,
             TO_CHAR(V.JE_LINE_NUM) ATTRIBUTE4,
             TO_CHAR(V.CODE_COMBINATION_ID) ATTRIBUTE3,

             -- Validation columns
             V.TAXABLE_AMT,
             V.HSN_MIN,
             V.HSN_MAX,
             V.GRP_ID,
             V.DESCR,
             V.TAX_LINE_CNT,
             V.CGST_AMT CGST_AMT_V,
             V.SGST_AMT SGST_AMT_V,
             V.IGST_AMT IGST_AMT_V,
             V.CGST_RATE CGST_RATE_V,
             V.SGST_RATE SGST_RATE_V,
             V.IGST_RATE IGST_RATE_V

        FROM
          (SELECT S.*,
                  GCC.SEGMENT4 GL_ACCOUNT_CODE,

                  CASE
                    WHEN REGEXP_LIKE(
                           TRIM(S.QTY_TXT),
                           '^[0-9]+(\.[0-9]+)?$'
                         )
                     AND TO_NUMBER(TRIM(S.QTY_TXT)) > 0
                    THEN TO_NUMBER(TRIM(S.QTY_TXT))
                    ELSE 1
                  END QTY_N

             FROM CUX_SW_RCM_EINV_SRC_V S,
                  GL_CODE_COMBINATIONS GCC

            WHERE S.JE_HEADER_ID = P_JE
              AND S.SUPPLIER_CODE = P_SUP

              -- Original supplier invoice number is used for source lines.
              AND S.VENDOR_INV_NO = P_INV

              AND GCC.CODE_COMBINATION_ID = S.CODE_COMBINATION_ID
          ) V

       ORDER BY V.JE_LINE_NUM,
                V.GRP_ID;

    TYPE T_LINES IS TABLE OF INV_LINE_CUR%ROWTYPE
      INDEX BY PLS_INTEGER;

    L_LINES T_LINES;

  BEGIN

    BEGIN

      MO_GLOBAL.SET_POLICY_CONTEXT('S', 961);

      LOG_MSG('Initialize the session and START of the Process.');

      -----------------------------------------------------------------
      -- BACKUP PREVIOUS ERROR DOCUMENTS AND DELETE FROM STAGING
      -----------------------------------------------------------------
      INSERT INTO CUX_SW_EINV_STG_HDR_BKP
      SELECT H.*
        FROM CUX_SW_EINV_STG_HEADER H
       WHERE H.PROCESS_FLAG = 'E'
         AND H.TRX_SOURCE = C_TRX_SOURCE
         AND NOT EXISTS
             (SELECT 1
                FROM CUX_SW_EINV_STG_HDR_BKP B
               WHERE B.ATTRIBUTE4 = H.ATTRIBUTE4
                 AND B.ATTRIBUTE6 = H.ATTRIBUTE6
                 AND B.BILL_FROM_VENDOR_CODE = H.BILL_FROM_VENDOR_CODE
                 AND B.TRX_SOURCE = H.TRX_SOURCE);

      INSERT INTO CUX_SW_EINV_STG_LINE_BKP
      SELECT L.*
        FROM CUX_SW_EINV_STG_LINE L
       WHERE L.TRX_SOURCE = C_TRX_SOURCE
         AND EXISTS
             (SELECT 1
                FROM CUX_SW_EINV_STG_HEADER H
               WHERE H.HEADER_ID = L.HEADER_ID
                 AND H.PROCESS_FLAG = 'E')
         AND EXISTS
             (SELECT 1
                FROM CUX_SW_EINV_STG_HDR_BKP B
               WHERE B.HEADER_ID = L.HEADER_ID)
         AND NOT EXISTS
             (SELECT 1
                FROM CUX_SW_EINV_STG_LINE_BKP LB
               WHERE LB.HEADER_ID = L.HEADER_ID
                 AND LB.SERIAL_NUMBER = L.SERIAL_NUMBER);

      DELETE FROM CUX_SW_EINV_STG_LINE
       WHERE HEADER_ID IN
             (SELECT HEADER_ID
                FROM CUX_SW_EINV_STG_HEADER
               WHERE PROCESS_FLAG = 'E'
                 AND TRX_SOURCE = C_TRX_SOURCE);

      DELETE FROM CUX_SW_EINV_STG_HEADER
       WHERE PROCESS_FLAG = 'E'
         AND TRX_SOURCE = C_TRX_SOURCE;

      COMMIT;

      -----------------------------------------------------------------
      -- MAIN DOCUMENT LOOP
      -----------------------------------------------------------------
      IF L_FLAG = 'Y' THEN

        FOR IH IN INV_CUR LOOP

          BEGIN

            SAVEPOINT SP_DOC;

            LOG_MSG('Fetched JE ' || IH.JE_HEADER_ID ||
                    ' supplier ' || IH.SUPPLIER_CODE ||
                    ' inv ' || IH.VENDOR_INV_NO);

            L_ERR                    := NULL;
            L_HDR_ID                 := NULL;
            L_HAS_IGST               := FALSE;
            L_HAS_CGST               := FALSE;
            L_INV_DATE               := NULL;
            L_SUP_STATE              := NULL;
            L_SUP_PIN                := NULL;
            L_GENERATED_VENDOR_INV_NO := NULL;

            L_FOREIGN := (IH.SUPPLY_TYPE = 'RCMIMP');

            -- Added by RPanwar on 18-Dec-2026
            -- Preserve original supplier invoice number.
            L_SOURCE_VENDOR_INV_NO := IH.VENDOR_INV_NO;

            ----------------------------------------------------------------
            -- DOCUMENT KEY VALIDATION
            ----------------------------------------------------------------
            IF IH.SUPPLIER_CODE IS NULL
               OR IH.SUPPLIER_CODE = '~' THEN

              ADD_ERR(L_ERR,
                      'Supplier code (line DFF attribute4) missing');
            END IF;

            IF L_SOURCE_VENDOR_INV_NO IS NULL
               OR L_SOURCE_VENDOR_INV_NO = '~' THEN

              ADD_ERR(L_ERR,
                      'Supplier invoice no (line DFF attribute12) missing');
            END IF;

            ----------------------------------------------------------------
            -- SUPPLIER INVOICE DATE
            ----------------------------------------------------------------
            BEGIN
              L_INV_DATE :=
                TO_DATE(
                  SUBSTR(IH.VENDOR_INV_DATE_TXT, 1, 10),
                  'YYYY/MM/DD'
                );
            EXCEPTION
              WHEN OTHERS THEN
                L_INV_DATE := NULL;
            END;

            IF L_INV_DATE IS NULL THEN
              ADD_ERR(L_ERR,
                      'Supplier invoice date missing/invalid');
            END IF;

            ----------------------------------------------------------------
            -- SUPPLIER VALIDATION
            ----------------------------------------------------------------
            IF IH.SUP_FLEX IS NULL THEN

              ADD_ERR(
                L_ERR,
                'Supplier ' || IH.SUPPLIER_CODE ||
                ' not found in CUX_SW_CUSTOMER_SUPPLIER_V'
              );

            ELSE

              IF IH.BILL_FROM_LEGAL_NAME IS NULL THEN
                ADD_ERR(L_ERR, 'Supplier name missing');
              END IF;

              IF IH.BILL_FROM_ADDRESS1 IS NULL THEN
                ADD_ERR(L_ERR, 'Supplier address missing');
              END IF;

              IF L_FOREIGN THEN

                L_SUP_STATE := '96';
                L_SUP_PIN   := '999999';

              ELSE

                L_SUP_STATE := STATE_CODE(IH.BILL_FROM_STATE_NAME);

                IF L_SUP_STATE IS NULL THEN
                  ADD_ERR(
                    L_ERR,
                    'Supplier state missing/unrecognised: ' ||
                    NVL(IH.BILL_FROM_STATE_NAME, 'NULL')
                  );
                END IF;

                L_SUP_PIN := SUBSTR(TRIM(IH.SUP_PIN_RAW), 1, 6);

                IF NOT IS_DIGITS(TRIM(IH.SUP_PIN_RAW), 6, 6) THEN
                  ADD_ERR(
                    L_ERR,
                    'Supplier PIN invalid: ' ||
                    NVL(IH.SUP_PIN_RAW, 'NULL')
                  );
                END IF;

              END IF;

            END IF;

            ----------------------------------------------------------------
            -- SUNWODA RECIPIENT VALIDATION
            ----------------------------------------------------------------
            IF IH.ORG_FLEX IS NULL THEN

              ADD_ERR(
                L_ERR,
                'Org details not found for ORGANIZATION_CODE=' ||
                NVL(IH.ORG_CODE, 'NULL') ||
                ' (JV header attribute7)'
              );

            ELSIF IH.LOCATION_GSTIN IS NULL THEN

              ADD_ERR(
                L_ERR,
                'Sunwoda GSTIN missing for org ' || IH.ORG_CODE
              );

            END IF;

            ----------------------------------------------------------------
            -- FETCH SOURCE JV LINES
            ----------------------------------------------------------------
            -- Original invoice number is passed to line cursor.
            OPEN INV_LINE_CUR(
              IH.JE_HEADER_ID,
              IH.SUPPLIER_CODE,
              L_SOURCE_VENDOR_INV_NO
            );

            FETCH INV_LINE_CUR BULK COLLECT INTO L_LINES;

            CLOSE INV_LINE_CUR;

            IF L_LINES.COUNT = 0 THEN
              ADD_ERR(L_ERR, 'No lines found');
            END IF;

            ----------------------------------------------------------------
            -- LINE VALIDATION
            ----------------------------------------------------------------
            FOR I IN 1 .. L_LINES.COUNT LOOP

              IF NVL(L_LINES(I).TAXABLE_AMT, 0) <= 0 THEN

                ADD_ERR(
                  L_ERR,
                  'Line ' || I ||
                  ': taxable amount missing or <= 0'
                );

              END IF;

              IF L_LINES(I).HSN_MIN IS NULL
                 OR L_LINES(I).HSN_MIN <> L_LINES(I).HSN_MAX THEN

                ADD_ERR(
                  L_ERR,
                  'Line ' || I ||
                  ': multiple/blank SAC in one group'
                );

              ELSIF NOT IS_DIGITS(TRIM(L_LINES(I).HSN_MIN), 4, 8) THEN

                ADD_ERR(
                  L_ERR,
                  'Line ' || I ||
                  ': invalid SAC ' || L_LINES(I).HSN_MIN
                );

              END IF;

              IF NVL(L_LINES(I).TAX_LINE_CNT, 0) = 0 THEN

                ADD_ERR(
                  L_ERR,
                  'Line ' || I ||
                  ': no RCM tax line found (group ' ||
                  L_LINES(I).GRP_ID || ')'
                );

              ELSE

                IF NVL(L_LINES(I).IGST_AMT_V, 0) <> 0
                   AND
                   (NVL(L_LINES(I).CGST_AMT_V, 0) <> 0
                    OR NVL(L_LINES(I).SGST_AMT_V, 0) <> 0) THEN

                  ADD_ERR(
                    L_ERR,
                    'Line ' || I ||
                    ': IGST mixed with CGST/SGST'
                  );

                END IF;

                IF
                  (NVL(L_LINES(I).CGST_AMT_V, 0) <> 0
                   AND NVL(L_LINES(I).SGST_AMT_V, 0) = 0)
                  OR
                  (NVL(L_LINES(I).SGST_AMT_V, 0) <> 0
                   AND NVL(L_LINES(I).CGST_AMT_V, 0) = 0)
                THEN

                  ADD_ERR(
                    L_ERR,
                    'Line ' || I ||
                    ': CGST and SGST must both be present'
                  );

                END IF;

                ------------------------------------------------------------
                -- CGST VALIDATION
                ------------------------------------------------------------
                IF NVL(L_LINES(I).CGST_AMT_V, 0) <> 0 THEN

                  L_HAS_CGST := TRUE;

                  IF L_LINES(I).CGST_RATE_V IS NULL THEN

                    ADD_ERR(
                      L_ERR,
                      'Line ' || I ||
                      ': CGST rate (attribute16) missing'
                    );

                  ELSIF ABS(
                    NVL(L_LINES(I).TAXABLE_AMT, 0)
                    * L_LINES(I).CGST_RATE_V / 100
                    - NVL(L_LINES(I).CGST_AMT_V, 0)
                  ) > C_TAX_TOL THEN

                    ADD_ERR(L_ERR, 'Line ' || I || ': CGST mismatch');

                  END IF;

                END IF;

                ------------------------------------------------------------
                -- SGST VALIDATION
                ------------------------------------------------------------
                IF NVL(L_LINES(I).SGST_AMT_V, 0) <> 0 THEN

                  IF L_LINES(I).SGST_RATE_V IS NULL THEN

                    ADD_ERR(
                      L_ERR,
                      'Line ' || I ||
                      ': SGST rate (attribute16) missing'
                    );

                  ELSIF ABS(
                    NVL(L_LINES(I).TAXABLE_AMT, 0)
                    * L_LINES(I).SGST_RATE_V / 100
                    - NVL(L_LINES(I).SGST_AMT_V, 0)
                  ) > C_TAX_TOL THEN

                    ADD_ERR(L_ERR, 'Line ' || I || ': SGST mismatch');

                  END IF;

                END IF;

                ------------------------------------------------------------
                -- IGST VALIDATION
                ------------------------------------------------------------
                IF NVL(L_LINES(I).IGST_AMT_V, 0) <> 0 THEN

                  L_HAS_IGST := TRUE;

                  IF L_LINES(I).IGST_RATE_V IS NULL THEN

                    ADD_ERR(
                      L_ERR,
                      'Line ' || I ||
                      ': IGST rate (attribute16) missing'
                    );

                  ELSIF ABS(
                    NVL(L_LINES(I).TAXABLE_AMT, 0)
                    * L_LINES(I).IGST_RATE_V / 100
                    - NVL(L_LINES(I).IGST_AMT_V, 0)
                  ) > C_TAX_TOL THEN

                    ADD_ERR(L_ERR, 'Line ' || I || ': IGST mismatch');

                  END IF;

                END IF;

              END IF;

            END LOOP;

            IF L_HAS_IGST AND L_HAS_CGST THEN
              ADD_ERR(
                L_ERR,
                'Document has both IGST and CGST/SGST lines'
              );
            END IF;

            ----------------------------------------------------------------
            -- GENERATE HEADER ID
            -- Only ONE NEXTVAL call per document.
            ----------------------------------------------------------------
            SELECT CUX_SW_RCM_EINV_HDR_S.NEXTVAL
              INTO L_HDR_ID
              FROM DUAL;

            ----------------------------------------------------------------
            -- REUSE PREVIOUS GENERATED NUMBER FROM BACKUP
            ----------------------------------------------------------------
            SELECT MAX(B.DOC_NUMBER)
              INTO L_GENERATED_VENDOR_INV_NO
              FROM CUX_SW_EINV_STG_HDR_BKP B
             WHERE B.TRX_SOURCE = C_TRX_SOURCE
               AND B.ATTRIBUTE4 = TO_CHAR(IH.JE_HEADER_ID)
               AND B.BILL_FROM_VENDOR_CODE = IH.SUPPLIER_CODE
               AND B.ATTRIBUTE6 = L_SOURCE_VENDOR_INV_NO
               AND B.DOC_NUMBER LIKE 'SWDCH%';

            ----------------------------------------------------------------
            -- GENERATE NEW SELF-INVOICE NUMBER
            ----------------------------------------------------------------
            IF L_GENERATED_VENDOR_INV_NO IS NULL THEN

              IF L_ERR IS NULL THEN

                L_GENERATED_VENDOR_INV_NO :=
                  NEXT_DOC_NO(IH.ORG_CODE, IH.DOC_DT);

              ELSE

                L_GENERATED_VENDOR_INV_NO :=
                  'TMP' || TO_CHAR(L_HDR_ID);

              END IF;

            END IF;

            ----------------------------------------------------------------
            -- PROCESS FLAG
            ----------------------------------------------------------------
            IF L_ERR IS NULL THEN
              L_DOC_FLAG := 'N';
            ELSE
              L_DOC_FLAG := 'E';
            END IF;

            LOG_MSG(
              'About to insert header: ' || L_HDR_ID ||
              ' Source Invoice: ' || L_SOURCE_VENDOR_INV_NO ||
              ' Generated Invoice: ' || L_GENERATED_VENDOR_INV_NO
            );

            ----------------------------------------------------------------
            -- HEADER INSERT
            ----------------------------------------------------------------
            INSERT INTO CUX_SW_EINV_STG_HEADER
              (
                HEADER_ID,
                OU,
                INV_ORG,
                LOCATION_GSTIN,
                LOCATION_NAME,
                RETURN_PERIOD,
                PURPOSE,
                AUTO_PUSH_OR_GENERATE,
                SUPPLY_TYPE,
                DOC_TYPE,
                TRANS_TYPE,
                DOC_NUMBER,
                DOC_DATE,
                BILL_FROM_GSTIN,
                BILL_FROM_LEGAL_NAME,
                BILL_FROM_TRADE_NAME,
                BILL_FROM_VENDOR_CODE,
                BILL_FROM_ADDRESS1,
                BILL_FROM_ADDRESS2,
                BILL_FROM_CITY,
                BILL_FROM_STATE_CODE,
                BILL_FROM_STATE_NAME,
                BILL_FROM_PIN_CODE,
                DISP_FROM_TRADE_NAME,
                BILL_TO_GSTIN,
                BILL_TO_LEGAL_NAME,
                BILL_TO_TRADE_NAME,
                BILL_TO_ADDRESS1,
                BILL_TO_ADDRESS2,
                BILL_TO_CITY,
                BILL_TO_STATE_CODE,
                BILL_TO_STATE_NAME,
                BILL_TO_PIN_CODE,
                SHIP_TO_GSTIN,
                SHIP_TO_LEGAL_NAME,
                SHIP_TO_TRADE_NAME,
                SHIP_TO_ADDRESS1,
                SHIP_TO_ADDRESS2,
                SHIP_TO_CITY,
                SHIP_TO_STATE_CODE,
                SHIP_TO_STATE_NAME,
                SHIP_TO_PIN_CODE,
                REF_DOCUMENT_REMARKS,
                DOCUMENT_CURRENCY_CODE,
                DESTINATION_COUNTRY,
                POS,
                DOC_VALUE,
                REVERSE_CHARGE,
                CLAIM_REFUND,
                UNDER_IGST_ACT,
                REFUND_ELIGIBILITY,
                AVAIL_PROVISIONAL_ITC,
                CUSTOM1,
                CUSTOM2,
                ERROR_MESSAGE,
                ORDER_NUMBER,
                ATTRIBUTE4,
                ATTRIBUTE5,
                ATTRIBUTE6,
                ATTRIBUTE7,
                ATTRIBUTE8,
                ATTRIBUTE9,
                ATTRIBUTE10,
                ATTRIBUTE11,
                ATTRIBUTE12,
                PROCESS_FLAG,
                TRX_SOURCE,
                EWB_APPLICABLE
              )
            VALUES
              (
                L_HDR_ID,
                IH.OU,
                IH.INV_ORG,
                IH.LOCATION_GSTIN,
                IH.LOCATION_NAME,
                IH.RETURN_PERIOD,
                IH.PURPOSE,
                IH.AUTO_PUSH_OR_GENERATE,

                CASE
                  WHEN IH.SUPPLY_TYPE IN ('RCMDOM', 'RCMIMP')
                  THEN 'P'
                  ELSE IH.SUPPLY_TYPE
                END,

                IH.DOC_TYPE,
                IH.TRANS_TYPE,

                -- Generated self-invoice number
                L_GENERATED_VENDOR_INV_NO,

                IH.DOC_DATE,
                IH.BILL_FROM_GSTIN,
                IH.BILL_FROM_LEGAL_NAME,
                IH.BILL_FROM_TRADE_NAME,
                IH.BILL_FROM_VENDOR_CODE,
                IH.BILL_FROM_ADDRESS1,
                IH.BILL_FROM_ADDRESS2,
                IH.BILL_FROM_CITY,
                L_SUP_STATE,
                IH.BILL_FROM_STATE_NAME,
                L_SUP_PIN,
                IH.DISP_FROM_TRADE_NAME,
                IH.BILL_TO_GSTIN,
                IH.BILL_TO_LEGAL_NAME,
                IH.BILL_TO_TRADE_NAME,
                IH.BILL_TO_ADDRESS1,
                IH.BILL_TO_ADDRESS2,
                IH.BILL_TO_CITY,
                IH.BILL_TO_STATE_CODE,
                IH.BILL_TO_STATE_NAME,
                IH.BILL_TO_PIN_CODE,
                IH.SHIP_TO_GSTIN,
                IH.SHIP_TO_LEGAL_NAME,
                IH.SHIP_TO_TRADE_NAME,
                IH.SHIP_TO_ADDRESS1,
                IH.SHIP_TO_ADDRESS2,
                IH.SHIP_TO_CITY,
                IH.SHIP_TO_STATE_CODE,
                IH.SHIP_TO_STATE_NAME,
                IH.SHIP_TO_PIN_CODE,
                IH.REF_DOCUMENT_REMARKS,
                IH.DOCUMENT_CURRENCY_CODE,
                IH.DESTINATION_COUNTRY,
                IH.POS,
                IH.DOC_VALUE,
                IH.REVERSE_CHARGE,
                IH.CLAIM_REFUND,
                IH.UNDER_IGST_ACT,
                IH.REFUND_ELIGIBILITY,
                IH.AVAIL_PROVISIONAL_ITC,
                IH.CUSTOM1,
                IH.CUSTOM2,
                L_ERR,
                IH.ORDER_NUMBER,

                -- ATTRIBUTE4 = JE_HEADER_ID
                IH.ATTRIBUTE4,

                -- ATTRIBUTE5 = JE document date
                IH.ATTRIBUTE5,

                -- ATTRIBUTE6 = ORIGINAL supplier invoice number
                SUBSTR(L_SOURCE_VENDOR_INV_NO, 1, 200),

                -- ATTRIBUTE7 = supplier invoice date
                TO_CHAR(L_INV_DATE, 'DD-MM-YYYY'),

                IH.ATTRIBUTE8,
                IH.ATTRIBUTE9,
                IH.ATTRIBUTE10,
                IH.ATTRIBUTE11,
                IH.ATTRIBUTE12,

                L_DOC_FLAG,
                C_TRX_SOURCE,
                IH.EWB_APPLICABLE
              );

            ----------------------------------------------------------------
            -- LINE INSERT
            ----------------------------------------------------------------
            FOR I IN 1 .. L_LINES.COUNT LOOP

              LOG_MSG(
                'Line fetched. Header: ' || L_HDR_ID ||
                ' Serial: ' || L_LINES(I).SERIAL_NUMBER
              );

              INSERT INTO CUX_SW_EINV_STG_LINE
                (
                  HEADER_ID,
                  SERIAL_NUMBER,
                  IS_SERVICE,
                  HSN,
                  ITEM_NAME,
                  ATTRIBUTE2,
                  UQC,
                  QUANTITY,
                  RATE,
                  PRICE_PER_QUANTITY,
                  DISCOUNT_AMOUNT,
                  GROSS_AMOUNT,
                  OTHER_CHARGES,
                  TAXABLE_VALUE,
                  IGST_AMOUNT,
                  CGST_AMOUNT,
                  SGST_AMOUNT,
                  ITEM_TOTAL,
                  ATTRIBUTE1,
                  ATTRIBUTE4,
                  ATTRIBUTE3,
                  TRX_SOURCE
                )
              VALUES
                (
                  L_HDR_ID,
                  L_LINES(I).SERIAL_NUMBER,
                  SUBSTR(L_LINES(I).IS_SERVICE, 1, 1),
                  SUBSTR(L_LINES(I).HSN, 1, 10),
                  SUBSTR(L_LINES(I).ITEM_NAME, 1, 100),
                  L_LINES(I).ATTRIBUTE2,
                  SUBSTR(L_LINES(I).UQC, 1, 8),
                  SUBSTR(L_LINES(I).QUANTITY, 1, 100),
                  SUBSTR(L_LINES(I).RATE, 1, 100),
                  SUBSTR(L_LINES(I).PRICE_PER_QUANTITY, 1, 100),
                  L_LINES(I).DISCOUNT_AMOUNT,
                  L_LINES(I).GROSS_AMOUNT,
                  SUBSTR(L_LINES(I).OTHER_CHARGES, 1, 100),
                  L_LINES(I).TAXABLE_VALUE,
                  L_LINES(I).IGST_AMOUNT,
                  L_LINES(I).CGST_AMOUNT,
                  L_LINES(I).SGST_AMOUNT,
                  L_LINES(I).ITEM_TOTAL,
                  SUBSTR(L_LINES(I).ATTRIBUTE1, 1, 200),
                  SUBSTR(L_LINES(I).ATTRIBUTE4, 1, 200),
                  SUBSTR(L_LINES(I).ATTRIBUTE3, 1, 200),
                  C_TRX_SOURCE
                );

            END LOOP;

            ----------------------------------------------------------------
            -- COMMIT DOCUMENT
            ----------------------------------------------------------------
            COMMIT;

            IF L_ERR IS NULL THEN

              N_OK := N_OK + 1;

              LOG_MSG(
                'OK JE ' || IH.JE_HEADER_ID ||
                ' Supplier ' || IH.SUPPLIER_CODE ||
                ' Source Invoice ' || L_SOURCE_VENDOR_INV_NO ||
                ' Generated Invoice ' || L_GENERATED_VENDOR_INV_NO ||
                ' Supply Type ' || IH.SUPPLY_TYPE
              );

            ELSE

              N_ERR := N_ERR + 1;

              LOG_MSG(
                'ERROR JE ' || IH.JE_HEADER_ID ||
                ' Supplier ' || IH.SUPPLIER_CODE ||
                ' Invoice ' || IH.VENDOR_INV_NO ||
                ' : ' || SUBSTR(L_ERR, 1, 500)
              );

            END IF;

          EXCEPTION
            WHEN OTHERS THEN

              ROLLBACK TO SP_DOC;

              N_FAIL := N_FAIL + 1;

              LOG_MSG(
                'FAILED JE ' || IH.JE_HEADER_ID ||
                ' Supplier ' || IH.SUPPLIER_CODE ||
                ' Invoice ' || IH.VENDOR_INV_NO ||
                ' : ' || SQLERRM ||
                ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
              );

          END;

        END LOOP;

        COMMIT;

        LOG_MSG('Data inserted and committed.');
        LOG_MSG('END of the Process.');

      END IF;

    EXCEPTION
      WHEN OTHERS THEN

        LOG_MSG(
          'Error in inserting to staging table ' ||
          SQLERRM || CHR(10) ||
          DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
        );

        N_FAIL := N_FAIL + 1;

    END;

    ---------------------------------------------------------------------
    -- FINAL STATUS
    ---------------------------------------------------------------------
    LOG_MSG(RPAD('=', 60, '='));
    LOG_MSG('Staged OK (status N)            : ' || N_OK);
    LOG_MSG('Staged with errors (status E)   : ' || N_ERR);
    LOG_MSG('Failed (exception, rolled back) : ' || N_FAIL);
    LOG_MSG(RPAD('=', 60, '='));

    IF N_ERR > 0 OR N_FAIL > 0 THEN

      RETCODE := 1;

      ERRBUF :=
        'Completed with ' || N_ERR ||
        ' error doc(s) and ' || N_FAIL ||
        ' failure(s). See log.';

    ELSE

      RETCODE := 0;
      ERRBUF  := 'Concurrent Program Run Successfully';

    END IF;

  EXCEPTION
    WHEN OTHERS THEN

      LOG_MSG(
        'INSERT_DATA_STAGING program failed: ' ||
        SQLERRM || CHR(10) ||
        DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
      );

      ERRBUF  := 'INSERT_DATA_STAGING program failed: ' || SQLERRM;
      RETCODE := 2;

  END INSERT_DATA_STAGING;

END CUX_SW_RCM_EINV_PKG;
