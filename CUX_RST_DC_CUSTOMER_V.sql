CREATE OR REPLACE VIEW APPS.CUX_RST_DC_CUSTOMER_V AS
Select Distinct CSCV.PARTY_ID,
                CSCV.PARTY_NAME,
                CSCV.PARTY_NUMBER PARTY_NUMBER,
                SITE_USE_ID PARTY_SITE_ID,
                CSCV.GSTIN_NUM PARTY_GSTIN,
                ADDRESS1,
                ADDRESS2,
                CITY,
                SUBSTR(CSCV.GSTIN_NUM, 1, 2) STATE_CODE,
                STATE STATE_NAME,
                POSTAL_CODE,
                CUSTOMER_TYPE,
                'AR' FROM_SOURCE,
                HCSUA_ORG_ID ORG_ID
  From CUX_DC_CUSTOMERS_V CSCV
 Where HP_STATUS = 'A'
   And HCA_STATUS = 'A'
   And HCASA_STATUS = 'A'
   And HCSUA_STATUS = 'A'
Union
Select Distinct --TO_NUMBER(FLEX_VALUE) PARTY_ID, --Modified by zhuguangwei 2026-08-05 Bug fix
                Case
                  When Not REGEXP_LIKE(CSCSV.FLEX_VALUE, '^[0-9]+$') Then
                   Null
                  Else
                   TO_NUMBER(CSCSV.FLEX_VALUE)
                End PARTY_ID,
                DESCRIPTION PARTY_NAME,
                FLEX_VALUE PARTY_NUMBER,
                --TO_NUMBER(FLEX_VALUE) PARTY_SITE_ID, --Modified by zhuguangwei 2026-08-05 Bug fix
                Case
                  When Not REGEXP_LIKE(CSCSV.FLEX_VALUE, '^[0-9]+$') Then
                   Null
                  Else
                   TO_NUMBER(CSCSV.FLEX_VALUE)
                End PARTY_SITE_ID,
                CSCSV.BILL_TO_GSTIN_NUMBER PARTY_GSTIN,
                CSCSV.BILL_TO_ADDRESS1 ADDRESS1,
                CSCSV.BILL_TO_ADDRESS2 ADDRESS2,
                CSCSV.BILL_TO_CITY CITY,
                CSCSV.BILL_TO_STATE STATE_CODE,
                CSCSV.BILL_TO_STATE_NAME STATE_NAME,
                CSCSV.BILL_TO_PIN_CODE POSTAL_CODE,
                '' CUSTOMER_TYPE,
                'GL' FROM_SOURCE,
                Null ORG_ID
  From CUX_DC_CUSTOMER_SUPPLIER_V CSCSV
 Where UPPER(SUBSTR(DESCRIPTION,1,1)) IN ('A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z','1','2','3','4','5','6','7','8','9','0')
   And NVL(CUSTOMER_SUPPLIER, 'N') = 'C'
   And Exists (Select 1
          From GL_JE_LINES GJH
         Where ATTRIBUTE4 = CSCSV.FLEX_VALUE
           And TRUNC(CREATION_DATE) >= '25-JUN-2000');
