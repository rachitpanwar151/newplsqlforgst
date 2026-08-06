CREATE OR REPLACE VIEW APPS.CUX_RST_DC_SUPPLIER_V AS
Select Distinct APS.VENDOR_NAME PARTY_NAME,
                APS.SEGMENT1 PARTY_NUMBER,
                APS.VENDOR_ID PARTY_ID,
                ASSA.VENDOR_SITE_ID PARTY_SITE_ID,
                ASSA.ATTRIBUTE1 PARTY_GSTIN,
                ASSA.ADDRESS_LINE1 ADDRESS1,
                ASSA.ADDRESS_LINE2 ADDRESS2,
                ASSA.ADDRESS_LINE3 ADDRESS3,
                ASSA.CITY,
                SUBSTR(ASSA.ATTRIBUTE1, 1, 2) STATE_CODE,
                ASSA.STATE STATE_NAME,
                ASSA.ZIP POSTAL_CODE,
                '' CUSTOMER_TYPE,
                'AP' FROM_SOURCE,
                ORG_ID
  From AP_SUPPLIERS APS, AP_SUPPLIER_SITES_ALL ASSA
 Where 1 = 1
   And APS.VENDOR_ID = ASSA.VENDOR_ID
   And ORG_ID In (961, 821, 1062, 1064)
UNION
Select Distinct DESCRIPTION PARTY_NAME,
                FLEX_VALUE PARTY_NUMBER,
                --Modified by zhuguangwei 2026-08-05 Bug fix
                /*TO_NUMBER(FLEX_VALUE) PARTY_ID,
                TO_NUMBER(FLEX_VALUE) PARTY_SITE_ID,*/
                Case
                  When Not REGEXP_LIKE(CSCSV.FLEX_VALUE, '^[0-9]+$') Then
                   Null
                  Else
                   TO_NUMBER(CSCSV.FLEX_VALUE)
                End PARTY_ID,
                Case
                  When Not REGEXP_LIKE(CSCSV.FLEX_VALUE, '^[0-9]+$') Then
                   Null
                  Else
                   TO_NUMBER(CSCSV.FLEX_VALUE)
                End PARTY_SITE_ID,
                BILL_TO_GSTIN_NUMBER PARTY_GSTIN,
                CSCSV.BILL_TO_ADDRESS1 ADDRESS1,
                CSCSV.BILL_TO_ADDRESS2 ADDRESS2,
                '' ADDRESS3,
                CSCSV.BILL_TO_CITY CITY,
                CSCSV.BILL_TO_STATE STATE_CODE,
                CSCSV.BILL_TO_STATE_NAME STATE_NAME,
                CSCSV.BILL_TO_PIN_CODE POSTAL_CODE,
                '' CUSTOMER_TYPE,
                'GL' FROM_SOURCE,
                Null ORG_ID
  From CUX_DC_CUSTOMER_SUPPLIER_V CSCSV
 Where UPPER(SUBSTR(DESCRIPTION,1,1)) IN ('A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z','1','2','3','4','5','6','7','8','9','0')
   And NVL(CUSTOMER_SUPPLIER, 'N') = 'S'
   And Exists (Select 1
          From GL_JE_LINES GJH
         Where ATTRIBUTE4 = CSCSV.FLEX_VALUE
           And TRUNC(CREATION_DATE) >= '25-JUN-2000');
