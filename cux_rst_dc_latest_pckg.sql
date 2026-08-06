create or replace PACKAGE "CUX_RST_DC_PKG" is


/*
function GET_PARTY_NUMBER
(  P_PARTY_ID NUMBER,
  P_CODE VARCHAR2
) return VARCHAR2;

*/ ----removed by rpanwar as its useless function

Procedure insert_data_staging
   (
   retcode out number,
   errbuf out varchar2
   );

end CUX_RST_DC_PKG;



/


create or replace PACKAGE BODY "CUX_RST_DC_PKG" is

/*
  function GET_PARTY_NUMBER(P_PARTY_ID NUMBER, P_CODE VARCHAR2)
    return VARCHAR2 is
    L_PARTY_NUMBER VARCHAR2(30);
  BEGIN
    IF P_CODE = 'B2S' THEN
      SELECT TO_CHAR(SEGMENT1)
        INTO L_PARTY_NUMBER
        FROM AP_SUPPLIERS
       WHERE VENDOR_ID = PARTY_ID
         AND ROWNUM = 1;
    ELSE
      SELECT TO_CHAR(PARTY_NUMBER)
        INTO L_PARTY_NUMBER
        FROM CUX_DC_CUSTOMERS_V
       WHERE PARTY_ID = PARTY_ID
         AND ROWNUM = 1;
    END IF;
    RETURN L_PARTY_NUMBER;
  END GET_PARTY_NUMBER;
  
*/ ----removed by rpanwar as its useless function

  Procedure insert_data_staging(retcode out number, errbuf out varchar2) IS
    l_flag Varchar2(2) := 'Y';
    CURSOR inv_cur is
      select *
        from (select DISTINCT CRDH.DC_ID header_id,
                              crdh.from_org_id OU,
                              (select ORGANIZATION_ID
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where OPERATING_UNIT_NAME =
                                      CRDH.FROM_ORG_CODE) INV_ORG,
                              (select gstin_number
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where OPERATING_UNIT_NAME =
                                      CRDH.FROM_ORG_CODE) LOCATION_GSTIN,
                              '' LOCATION_NAME,
                              to_char(CRDH.DC_DATE, 'MMYYYY') RETURN_PERIOD,
                              '' LIABILITY_DIS_RET_PERIOD,
                              '' ITC_CLAIM_RETURN_PERIOD,
                              'EWB' PURPOSE, ---added by rpanwar on 18-05-2026  due to dc not working errot we faced
                              --(SELECT DECODE(AR_PURPOSE,'EWB-G','EWB','EWB-A','EWB','EWB-W','EWB','EWB') FROM CUX_RST_DC_INVOICE_V WHERE AR_HEADER_ID = CRDH.DC_ID ) PURPOSE,
                              (SELECT DECODE(AR_PURPOSE,
                                             'EWB-G',
                                             'EWB',
                                             'EWB-A',
                                             'EWB',
                                             'EWB-W',
                                             'EWB',
                                             'EWB')
                                 FROM CUX_RST_DC_INVOICE_V
                                WHERE AR_HEADER_ID = CRDH.DC_ID) AUTO_PUSH_OR_GENERATE,
                              ------(SELECT DECODE(AR_PURPOSE,'EWB',AR_PURPOSE)  FROM CUX_SW_AR_GL_INVOICE_ID_V WHERE AR_HEADER_ID = RCTA.CUSTOMER_TRX_ID) AUTO_PUSH_OR_GENERATE,
                              'S' SUPPLY_TYPE,
                              '' IRN,
                              'CHL' DOC_TYPE,
                              'OTH' TRANS_TYPE,
                              '' TRANS_NATURE,
                              'Others' TRANS_TYPE_DESCRIPTION,
                              '' TAX_PAYER_TYPE,
                              CRDH.DC_NUMBER DOC_NUMBER,
                              '' DOC_SERIES_CODE,
                              TO_CHAR(CRDH.DC_DATE, 'DD-MM-YYYY') DOC_DATE,
                              (select gstin_number
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where OPERATING_UNIT_NAME =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_GSTIN,
                              (select company_name
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where OPERATING_UNIT_NAME =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_LEGAL_NAME,
                              '' BILL_FROM_TRADE_NAME,
                              '' BILL_FROM_VENDOR_CODE,
                              (select SUBSTR(address_line_1, 1, 100)
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where operating_unit_name =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_ADDRESS1,
                              (select SUBSTR(address_line_2, 1, 100)
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where operating_unit_name =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_ADDRESS2,
                              (select UPPER(city)
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where operating_unit_name =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_CITY,
                              (select STATE_CODE
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where operating_unit_name =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_STATE_CODE,
                              (select STATE
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where operating_unit_name =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_STATE_NAME,
                              (select postal_code
                                 from CUX_SW_AR_ORG_DETAILS_V
                                where operating_unit_name =
                                      CRDH.FROM_ORG_CODE) BILL_FROM_PIN_CODE,
                              '' BILL_FROM_PHONE,
                              '' BILL_FROM_EMAIL,
                              '' DISP_FROM_GSTIN,
                              '' DISP_FROM_TRADE_NAME,
                              '' DISP_FROM_VENDOR_CODE,
                              '' DISP_FROM_ADDRESS1,
                              '' DISP_FROM_ADDRESS2,
                              '' DISP_FROM_CITY,
                              '' DISP_FROM_STATE_CODE,
                              '' DISP_FROM_STATE_NAME,
                              '' DISP_FROM_PIN_CODE,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select gstin_number
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_GSTIN
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_GSTIN
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_TO_GSTIN,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select COMPANY_NAME
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_NAME
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_NAME
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_TO_LEGAL_NAME,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select COMPANY_NAME
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_NAME
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_NAME
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_TO_TRADE_NAME,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select OPERATING_UNIT_NAME
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_NUMBER
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_NUMBER
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_TO_VENDOR_CODE,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select SUBSTR(ADDRESS_LINE_1, 1, 100)
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT SUBSTR(ADDRESS1, 1, 100)
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select SUBSTR(ADDRESS1, 1, 100)
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_TO_ADDRESS1,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select SUBSTR(ADDRESS_LINE_2, 1, 100)
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT SUBSTR(ADDRESS2, 1, 100)
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select SUBSTR(ADDRESS2, 1, 100)
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_TO_ADDRESS2,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select CITY
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT CITY
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select CITY
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_to_CITY,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select STATE_CODE
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT STATE_CODE
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select STATE_CODE
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_to_STATE_CODE,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select STATE
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT STATE_NAME
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select STATE_NAME
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END bill_to_state_name,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select POSTAL_CODE
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT POSTAL_CODE
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select POSTAL_CODE
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END BILL_to_PIN_CODE,
                              '' BILL_TO_PHONE,
                              '' BILL_TO_EMAIL,
                CASE
                WHEN crdh.dc_transaction_type = 'B2B' THEN
                  NVL((SELECT gstin_number
                       FROM CUX_SW_AR_ORG_DETAILS_V
                      WHERE OPERATING_UNIT_NAME = CRDH.TO_ORG_CODE),
                    'URP')
                WHEN crdh.dc_transaction_type = 'B2S' THEN
                  NVL((SELECT PARTY_GSTIN
                       FROM CUX_RST_DC_SUPPLIER_V
                      WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                      AND PARTY_SITE_ID = TO_NUMBER(crdh.party_site_id)),
                    'URP')
                WHEN crdh.dc_transaction_type = 'B2C' THEN
                  NVL((SELECT PARTY_GSTIN
                       FROM CUX_RST_DC_CUSTOMER_V
                      WHERE party_site_id = TO_NUMBER(crdh.party_site_id)),
                    'URP')
                ELSE
                  'URP'
              END SHIP_TO_GSTIN,--ADDED NVL AND URP CONDICTION BY RPANWAR ON 08-06-2026 AS PER GOVT NEW RULE
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select COMPANY_NAME
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_NAME
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_NAME
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_LEGAL_NAME,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select COMPANY_NAME
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_NAME
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_NAME
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_TRADE_NAME,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select OPERATING_UNIT_NAME
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT PARTY_NUMBER
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select PARTY_NUMBER
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_VENDOR_CODE,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select SUBSTR(ADDRESS_LINE_1, 1, 100)
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT SUBSTR(ADDRESS1, 1, 100)
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select SUBSTR(ADDRESS1, 1, 100)
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_ADDRESS1,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select SUBSTR(ADDRESS_LINE_2, 1, 100)
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT SUBSTR(ADDRESS2, 1, 100)
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select SUBSTR(ADDRESS2, 1, 100)
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_ADDRESS2,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select CITY
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT CITY
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select CITY
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_CITY,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select STATE_CODE
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT STATE_CODE
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select STATE_CODE
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_STATE_CODE,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select STATE
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT STATE_NAME
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select STATE_NAME
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_STATE_NAME,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select POSTAL_CODE
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT POSTAL_CODE
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_ID = TO_NUMBER(CRDH.TO_ORG_ID)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select POSTAL_CODE
                                    from CUX_RST_DC_CUSTOMER_V
                                   where PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END SHIP_TO_PIN_CODE,
                              '' PAYMENT_TYPE,
                              '' PAYMENT_MODE,
                              '' PAYMENT_AMOUNT,
                              '' ADVANCE_PAID_AMOUNT,
                              '' PAYMENT_DATE,
                              '' PAYMENT_REMARKS,
                              '' PAYMENT_TERMS,
                              '' PAYMENT_INSTRUCTION,
                              '' PAYEE_NAME,
                              '' PAYEE_ACCOUNT_NUMBER,
                              '' PAYMENT_AMOUNT_DUE,
                              '' IFSC,
                              '' CREDIT_TRANSFER,
                              '' DIRECT_DEBIT,
                              '' CREDIT_DAYS,
                              '' CREDIT_AVAILED_DATE,
                              '' CREDIT_REVERSAL_DATE,
                              '' REF_DOCUMENT_REMARKS,
                              '' REF_DOC_PERIOD_START_DATE,
                              '' REF_DOC_PERIOD_END_DATE,
                              '' REF_PREC_DOC_DETAILS,
                              '' REF_CONTRACT_DETAILS,
                              '' ADDITIONAL_SUPP_DOC_DETL,
                              '' BILL_NUMBER,
                              '' BILL_DATE,
                              '' PORT_CODE,
                              'INR' DOCUMENT_CURRENCY_CODE,
                              'IN' DESTINATION_COUNTRY,
                              '' EXPORT_DUTY,
                              case
                                when crdh.dc_transaction_type = 'B2B' THEN
                                 (select substr(gstin_number, 1, 2)
                                    from CUX_SW_AR_ORG_DETAILS_V
                                   where OPERATING_UNIT_NAME =
                                         CRDH.TO_ORG_CODE)
                                when crdh.dc_transaction_type = 'B2S' THEN
                                 (SELECT substr(PARTY_GSTIN, 1, 2)
                                    FROM CUX_RST_DC_SUPPLIER_V
                                   WHERE PARTY_NUMBER =
                                         (CRDH.TO_ORG_CODE)
                                     AND PARTY_SITE_ID =
                                         to_number(crdh.party_site_id))
                                when crdh.dc_transaction_type = 'B2C' THEN
                                 (select substr(PARTY_GSTIN, 1, 2)
                                    from CUX_RST_DC_CUSTOMER_V
                                   where party_site_id =
                                         to_number(crdh.party_site_id))
                                ELSE
                                 NULL
                              END POS,
                              (select sum(total_amount)
                                 from cux_rst_dc_line
                                where dc_id = crdh.dc_id) DOC_VALUE,
                              '' DOC_DISCOUNT,
                              '' DOC_OTHER_CHARGES,
                              '' DOC_VAL_IN_FOREIGN_CURR,
                              '' ROUND_OFF_AMOUNT,
                              '' DIFFERENTIAL_PERCENTAGE,
                              'N' REVERSE_CHARGE,
                              'N' CLAIM_REFUND,
                              'N' UNDER_IGST_ACT,
                              'N' REFUND_ELIGIBILITY,
                              '' ECOMMERCE_GSTIN,
                              '' TDS_GSTIN,
                              '' PNR_OR_UNIQUE_NUMBER,
                              'N' AVAIL_PROVISIONAL_ITC,
                              '' ORIGINAL_GSTIN,
                              '' ORIGINAL_STATE_CODE,
                              '' ORIGINAL_TRADE_NAME,
                              '' ORIGINAL_DOCUMENT_TYPE,
                              '' ORIGINAL_DOCUMENT_NUMBER,
                              '' ORIGINAL_DOCUMENT_DATE,
                              '' ORIGINAL_RETURN_PERIOD,
                              '' ORIGINAL_TAXABLE_VALUE,
                              '' ORIGINAL_PORT_CODE,
                              '' TRANSPORT_DATE_TIME,
                              (SELECT transporter_gstin
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) TRANSPORTER_ID,
                              (SELECT transporter_NAME
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) TRANSPORTER_NAME,
                              (SELECT Mode_of_transport
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) TRANSPORT_MODE,
                              (SELECT TO_CHAR(DISTANCE)
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) DISTANCE,
                              (SELECT doc_number
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) TRANSPORT_DOCUMENT_NUMBER,
                              (SELECT doc_date
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) TRANSPORT_DOCUMENT_DATE,
                              (SELECT VEHICLE_NUMBER
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) VEHICLE_NUMBER,
                              (SELECT VEHICLE_TYPE
                                 FROM CUX_SW_TRANSPORTER_DETAILS
                                WHERE RECORD_ID = crdh.dc_id) VEHICLE_TYPE,
                              '' TO_EMAIL_ADDRESSES,
                              '' TO_MOBILE_NUMBERS,
                              '' JW_ORIGINAL_DOC_NUMBER,
                              '' JW_ORIGINAL_DOC_DATE,
                              '' JW_DOC_NUMBER,
                              '' JW_DOC_DATE,
                              '' CUSTOM1,
                              to_char(sysdate, 'dd-mm-yyyy, HH24:MI:SS') CUSTOM2, -- RECORD CREATION DATE
                              '' CUSTOM3,
                              '' CUSTOM4,
                              '' CUSTOM5,
                              '' CUSTOM6,
                              '' CUSTOM7,
                              '' CUSTOM8,
                              '' CUSTOM9,
                              '' CUSTOM10,
                              '' REQUEST_JASON,
                              '' RESPONSE_JASON,
                              '' ACK_NUMBER,
                              '' ACK_DATE,
                              '' SIGNED_QR_CODE,
                              '' IRN_STATUS,
                              '' EWAY_BILL_STATUS,
                              '' OGST_STATUS,
                              '' ERROR_MESSAGE,
                              NULL INVOICE_ID,
                              '' ORDER_NUMBER,
                              NULL REQUEST_ID,
                              '' REFEENCE_ID,
                              '' SIGND_INVOICE,
                              '' EWAY_BILL_NUM,
                              '' EWAY_BILL_DATE,
                              '' EWAY_VALIDITY,
                              '' UPI_ID,
                              '' ATTRIBUTE1,
                              '' ATTRIBUTE2,
                              '' ATTRIBUTE3,
                              '' ATTRIBUTE4,
                              '' ATTRIBUTE5,
                              '' ATTRIBUTE6,
                              '' ATTRIBUTE7,
                              '' ATTRIBUTE8,
                              '' ATTRIBUTE9,
                              '' ATTRIBUTE10,
                              '' ATTRIBUTE11,
                              '' ATTRIBUTE12,
                              '' ATTRIBUTE13,
                              '' ATTRIBUTE14,
                              '' ATTRIBUTE15,
                              '' ATTRIBUTE16,
                              '' ATTRIBUTE17,
                              '' ATTRIBUTE18,
                              '' ATTRIBUTE19,
                              '' ATTRIBUTE20,
                              'N' PROCESS_FLAG,
                              --CRDH.DC_TRANSACTION_TYPE||' - '||CRDH.TRX_SOURCE TRX_SOURCE,
                              'DC' TRX_SOURCE,
                              CRDH.EWB_APPLICABLE,
                              (SELECT (AR_PURPOSE)
                                 FROM CUX_RST_DC_INVOICE_V
                                WHERE AR_HEADER_ID = CRDH.DC_ID) PROCESS_DOCUMENT
                FROM CUX_RST_DC_HEADER CRDH, CUX_RST_DC_LINE CRDL
               WHERE CRDH.DC_ID = CRDL.DC_ID
                 and not exists
               (select 1
                        from CUX_RST_DC_STG_HEADER xx
                       where xx.header_id = CRDH.DC_ID
                         AND PROCESS_FLAG in ('P', 'PP', 'Y', 'WIP', 'IP'))) a,
             CUX_RST_DC_INVOICE_V c_inv
       where A.HEADER_ID = c_inv.AR_HEADER_ID
         AND A.OU = c_inv.OU_ID;
    --     and c_inv.AR_HEADER_ID in (934442)
    --and c_inv.ar_purpose in ('EINV','EINV|EWB')
    --and c_inv.AR_INVOICE_NUM in ('5232024070005')

    Cursor inv_line_cur(trx_num number) is
      select crdh.dc_id header_id,
             NULL LINE_ID,
             TO_NUMBER(ROWNUM) serial_number,
             '' is_service,
             CRDL.HSN hsn,
             CRDL.item_id item_id,
             (select segment1
                from apps.mtl_system_items        MSI,
                     ORG_ORGANIZATION_DEFINITIONS OOD
               where MSI.inventory_item_id = CRDL.item_id
                 and MSI.organization_id = OOD.ORGANIZATION_ID
                 AND OOD.OPERATING_UNIT = CRDH.FROM_ORG_ID) product_code,
             /*nvl((select SUBSTR(description,1,99) from apps.mtl_system_items MSI,ORG_ORGANIZATION_DEFINITIONS OOD
             where MSI.inventory_item_id = CRDL.item_id
             and MSI.organization_id = OOD.ORGANIZATION_ID
             AND OOD.OPERATING_UNIT = CRDH.FROM_ORG_ID), SUBSTR(CRDL.ITEM_DESCRIPTION,1,99)) item_name, */
             SUBSTR(CRDL.ITEM_DESCRIPTION, 1, 99) item_name,
             '' item_description,
             '' nature_of_jw_done,
             '' barcode,
             CRDL.UOM_CODE uqc,
             nvl(round(CRDL.QUANTITY, 2), round(abs(CRDL.QUANTITY), 2)) quantity,
             '' free_quantity,
             '' loss_unit_of_measure,
             '' loss_total_quantity,
             CRDL.TAX_RATE RATE,
             '' cess_rate,
             '' state_cess_rate,
             '' cess_nonad_val_or_em_rate,
             CRDL.PRICE price_per_quantity,
             '' discount_amount,
             CRDL.BASE_AMOUNT gross_amount,
             '' other_charges,
             CRDL.BASE_AMOUNT taxable_value,
             '' pre_tax_value,
             CRDL.Igst_Amount igst_amount,
             crdl.cgst_amount cgst_amount,
             crdl.sgst_amount,
             '' cess_amount,
             '' state_cess_amount,
             '' state_ces_non_adv_amount,
             '' cess_non_adv_amount,
             '' order_line_reference,
             '' origin_country,
             '' item_serial_number,
             (nvl(crdl.base_amount, 0) + nvl(crdl.igst_amount, 0) +
             nvl(crdl.cgst_amount, 0) + nvl(crdl.sgst_amount, 0)) item_total,
             '' item_attribute_details,
             '' tax_type,
             '' batch_name_number,
             '' batch_expiry_date,
             '' warranty_date,
             '' itc_eligibility,
             '' itc_igst_amount,
             '' itc_cgst_amount,
             '' itc_sgst_amount,
             '' itc_cess_amount,
             crdl.tax_category custom_item1,
             '' custom_item2,
             '' custom_item3,
             '' custom_item4,
             '' custom_item5,
             '' custom_item6,
             '' custom_item7,
             '' custom_item8,
             '' custom_item9,
             '' custom_item10,
             NULL invoice_id,
             '' process_flag,
             '' ATTRIBUTE1, -- ITEM_CODE
             '' ATTRIBUTE2, -- ITEM_DESCRIPTION
             '' attribute3,
             '' attribute4,
             '' attribute5,
             '' attribute6,
             '' attribute7,
             '' attribute8,
             '' attribute9,
             '' attribute10,
             '' attribute11,
             '' attribute12,
             '' attribute13,
             '' attribute14,
             '' attribute15,
             '' attribute16,
             '' attribute17,
             '' attribute18,
             '' attribute19,
             '' attribute20,
             NULL request_id,
             'DC' TRX_SOURCE,
             NULL other_charges_rate
        from CUX_RST_DC_HEADER crdh, CUX_RST_DC_LINE crdl
       WHERE crdh.dc_id = crdl.dc_id
         and crdh.dc_id = trx_num;

    L_FLAG_TR  VARCHAR2(2) := 'N';
    L_TR_COUNT NUMBER := 0;

  begin
    -- 1
    begin
      -- 2
      mo_global.set_policy_context('S', 961);
      fnd_file.put_line(fnd_file.log,
                        'initialize the session and START of the Process.');
      dbms_output.put_line('initialize the session and START of the Process.');

      begin
        -- 3
        /* insert into cux_sw_einv_stg_hdr_bkp
        select * from cux_sw_einv_stg_header
        where process_flag = 'E';

        insert into cux_sw_einv_stg_line_bkp
        select * from cux_sw_einv_stg_line
        where header_id in (select header_id from cux_sw_einv_stg_header
                                    where process_flag = 'E'); */

        delete from CUX_RST_DC_STG_LINE
         where header_id in (select header_id
                               from CUX_RST_DC_STG_HEADER
                              where process_flag = 'E');

        delete from CUX_RST_DC_STG_HEADER where process_flag = 'E';

        commit;

      end; --3

      if l_flag = 'Y' then

        FOR ih in inv_cur LOOP

          dbms_output.put_line('data   inserted for cusomr trx id :' ||
                               ih.header_id);
          fnd_file.put_line(fnd_file.log,
                            'data   inserted for cusomr trx id :' ||
                            ih.header_id);

          INSERT INTO CUX_RST_DC_STG_HEADER
            (HEADER_ID,
             OU,
             INV_ORG,
             LOCATION_GSTIN,
             LOCATION_NAME,
             RETURN_PERIOD,
             LIABILITY_DIS_RET_PERIOD,
             ITC_CLAIM_RETURN_PERIOD,
             PURPOSE,
             AUTO_PUSH_OR_GENERATE,
             SUPPLY_TYPE,
             IRN,
             DOC_TYPE,
             TRANS_TYPE,
             TRANS_NATURE,
             TRANS_TYPE_DESCRIPTION,
             TAX_PAYER_TYPE,
             DOC_NUMBER,
             DOC_SERIES_CODE,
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
             BILL_FROM_PHONE,
             BILL_FROM_EMAIL,
             DISP_FROM_GSTIN,
             DISP_FROM_TRADE_NAME,
             DISP_FROM_VENDOR_CODE,
             DISP_FROM_ADDRESS1,
             DISP_FROM_ADDRESS2,
             DISP_FROM_CITY,
             DISP_FROM_STATE_CODE,
             DISP_FROM_STATE_NAME,
             DISP_FROM_PIN_CODE,
             BILL_TO_GSTIN,
             BILL_TO_LEGAL_NAME,
             BILL_TO_TRADE_NAME,
             BILL_TO_VENDOR_CODE,
             BILL_TO_ADDRESS1,
             BILL_TO_ADDRESS2,
             BILL_TO_CITY,
             BILL_TO_STATE_CODE,
             BILL_TO_STATE_NAME,
             BILL_TO_PIN_CODE,
             BILL_TO_PHONE,
             BILL_TO_EMAIL,
             SHIP_TO_GSTIN,
             SHIP_TO_LEGAL_NAME,
             SHIP_TO_TRADE_NAME,
             SHIP_TO_VENDOR_CODE,
             SHIP_TO_ADDRESS1,
             SHIP_TO_ADDRESS2,
             SHIP_TO_CITY,
             SHIP_TO_STATE_CODE,
             SHIP_TO_STATE_NAME,
             SHIP_TO_PIN_CODE,
             PAYMENT_TYPE,
             PAYMENT_MODE,
             PAYMENT_AMOUNT,
             ADVANCE_PAID_AMOUNT,
             PAYMENT_DATE,
             PAYMENT_REMARKS,
             PAYMENT_TERMS,
             PAYMENT_INSTRUCTION,
             PAYEE_NAME,
             PAYEE_ACCOUNT_NUMBER,
             PAYMENT_AMOUNT_DUE,
             IFSC,
             CREDIT_TRANSFER,
             DIRECT_DEBIT,
             CREDIT_DAYS,
             CREDIT_AVAILED_DATE,
             CREDIT_REVERSAL_DATE,
             REF_DOCUMENT_REMARKS,
             REF_DOC_PERIOD_START_DATE,
             REF_DOC_PERIOD_END_DATE,
             REF_PREC_DOC_DETAILS,
             REF_CONTRACT_DETAILS,
             ADDITIONAL_SUPP_DOC_DETL,
             BILL_NUMBER,
             BILL_DATE,
             PORT_CODE,
             DOCUMENT_CURRENCY_CODE,
             DESTINATION_COUNTRY,
             EXPORT_DUTY,
             POS,
             DOC_VALUE,
             DOC_DISCOUNT,
             DOC_OTHER_CHARGES,
             DOC_VAL_IN_FOREIGN_CURR,
             ROUND_OFF_AMOUNT,
             DIFFERENTIAL_PERCENTAGE,
             REVERSE_CHARGE,
             CLAIM_REFUND,
             UNDER_IGST_ACT,
             REFUND_ELIGIBILITY,
             ECOMMERCE_GSTIN,
             TDS_GSTIN,
             PNR_OR_UNIQUE_NUMBER,
             AVAIL_PROVISIONAL_ITC,
             ORIGINAL_GSTIN,
             ORIGINAL_STATE_CODE,
             ORIGINAL_TRADE_NAME,
             ORIGINAL_DOCUMENT_TYPE,
             ORIGINAL_DOCUMENT_NUMBER,
             ORIGINAL_DOCUMENT_DATE,
             ORIGINAL_RETURN_PERIOD,
             ORIGINAL_TAXABLE_VALUE,
             ORIGINAL_PORT_CODE,
             TRANSPORT_DATE_TIME,
             TRANSPORTER_ID,
             TRANSPORTER_NAME,
             TRANSPORT_MODE,
             DISTANCE,
             TRANSPORT_DOCUMENT_NUMBER,
             TRANSPORT_DOCUMENT_DATE,
             VEHICLE_NUMBER,
             VEHICLE_TYPE,
             TO_EMAIL_ADDRESSES,
             TO_MOBILE_NUMBERS,
             JW_ORIGINAL_DOC_NUMBER,
             JW_ORIGINAL_DOC_DATE,
             JW_DOC_NUMBER,
             JW_DOC_DATE,
             CUSTOM1,
             CUSTOM2,
             CUSTOM3,
             CUSTOM4,
             CUSTOM5,
             CUSTOM6,
             CUSTOM7,
             CUSTOM8,
             CUSTOM9,
             CUSTOM10,
             REQUEST_JASON,
             RESPONSE_JASON,
             ACK_NUMBER,
             ACK_DATE,
             SIGNED_QR_CODE,
             IRN_STATUS,
             EWAY_BILL_STATUS,
             OGST_STATUS,
             ERROR_MESSAGE,
             INVOICE_ID,
             ORDER_NUMBER,
             REQUEST_ID,
             REFEENCE_ID,
             EWAY_BILL_NUM,
             EWAY_BILL_DATE,
             EWAY_VALIDITY,
             UPI_ID,
             ATTRIBUTE1,
             ATTRIBUTE2,
             ATTRIBUTE3,
             ATTRIBUTE4,
             ATTRIBUTE5,
             ATTRIBUTE6,
             ATTRIBUTE7,
             ATTRIBUTE8,
             ATTRIBUTE9,
             ATTRIBUTE10,
             ATTRIBUTE11,
             ATTRIBUTE12,
             ATTRIBUTE13,
             ATTRIBUTE14,
             ATTRIBUTE15,
             ATTRIBUTE16,
             ATTRIBUTE17,
             ATTRIBUTE18,
             ATTRIBUTE19,
             ATTRIBUTE20,
             PROCESS_FLAG,
             TRX_SOURCE,
             ewb_applicable,
             PROCESS_DOCUMENT)
          values
            (ih.HEADER_ID,
             ih.OU,
             ih.INV_ORG,
             ih.LOCATION_GSTIN,
             ih.LOCATION_NAME,
             ih.RETURN_PERIOD,
             ih.LIABILITY_DIS_RET_PERIOD,
             ih.ITC_CLAIM_RETURN_PERIOD,
             ih.PURPOSE,
             ih.AUTO_PUSH_OR_GENERATE,
             ih.SUPPLY_TYPE,
             ih.IRN,
             ih.DOC_TYPE,
             ih.TRANS_TYPE,
             ih.TRANS_NATURE,
             ih.TRANS_TYPE_DESCRIPTION,
             ih.TAX_PAYER_TYPE,
             ih.DOC_NUMBER,
             ih.DOC_SERIES_CODE,
             ih.DOC_DATE,
             ih.BILL_FROM_GSTIN,
             ih.BILL_FROM_LEGAL_NAME,
             ih.BILL_FROM_TRADE_NAME,
             ih.BILL_FROM_VENDOR_CODE,
             ih.BILL_FROM_ADDRESS1,
             ih.BILL_FROM_ADDRESS2,
             ih.BILL_FROM_CITY,
             ih.BILL_FROM_STATE_CODE,
             ih.BILL_FROM_STATE_NAME,
             ih.BILL_FROM_PIN_CODE,
             ih.BILL_FROM_PHONE,
             ih.BILL_FROM_EMAIL,
             ih.DISP_FROM_GSTIN,
             ih.DISP_FROM_TRADE_NAME,
             ih.DISP_FROM_VENDOR_CODE,
             ih.DISP_FROM_ADDRESS1,
             ih.DISP_FROM_ADDRESS2,
             ih.DISP_FROM_CITY,
             ih.DISP_FROM_STATE_CODE,
             ih.DISP_FROM_STATE_NAME,
             ih.DISP_FROM_PIN_CODE,
             ih.BILL_TO_GSTIN,
             ih.BILL_TO_LEGAL_NAME,
             ih.BILL_TO_TRADE_NAME,
             ih.BILL_TO_VENDOR_CODE,
             ih.BILL_TO_ADDRESS1,
             ih.BILL_TO_ADDRESS2,
             ih.BILL_TO_CITY,
             ih.BILL_TO_STATE_CODE,
             ih.BILL_TO_STATE_NAME,
             ih.BILL_TO_PIN_CODE,
             ih.BILL_TO_PHONE,
             ih.BILL_TO_EMAIL,
             ih.SHIP_TO_GSTIN,
             ih.SHIP_TO_LEGAL_NAME,
             ih.SHIP_TO_TRADE_NAME,
             ih.SHIP_TO_VENDOR_CODE,
             ih.SHIP_TO_ADDRESS1,
             ih.SHIP_TO_ADDRESS2,
             ih.SHIP_TO_CITY,
             ih.SHIP_TO_STATE_CODE,
             ih.SHIP_TO_STATE_NAME,
             ih.SHIP_TO_PIN_CODE,
             ih.PAYMENT_TYPE,
             ih.PAYMENT_MODE,
             ih.PAYMENT_AMOUNT,
             ih.ADVANCE_PAID_AMOUNT,
             ih.PAYMENT_DATE,
             ih.PAYMENT_REMARKS,
             ih.PAYMENT_TERMS,
             ih.PAYMENT_INSTRUCTION,
             ih.PAYEE_NAME,
             ih.PAYEE_ACCOUNT_NUMBER,
             ih.PAYMENT_AMOUNT_DUE,
             ih.IFSC,
             ih.CREDIT_TRANSFER,
             ih.DIRECT_DEBIT,
             ih.CREDIT_DAYS,
             ih.CREDIT_AVAILED_DATE,
             ih.CREDIT_REVERSAL_DATE,
             ih.REF_DOCUMENT_REMARKS,
             ih.REF_DOC_PERIOD_START_DATE,
             ih.REF_DOC_PERIOD_END_DATE,
             ih.REF_PREC_DOC_DETAILS,
             ih.REF_CONTRACT_DETAILS,
             ih.ADDITIONAL_SUPP_DOC_DETL,
             ih.BILL_NUMBER,
             ih.BILL_DATE,
             ih.PORT_CODE,
             ih.DOCUMENT_CURRENCY_CODE,
             ih.DESTINATION_COUNTRY,
             ih.EXPORT_DUTY,
             ih.POS,
             ih.DOC_VALUE,
             ih.DOC_DISCOUNT,
             ih.DOC_OTHER_CHARGES,
             ih.DOC_VAL_IN_FOREIGN_CURR,
             ih.ROUND_OFF_AMOUNT,
             ih.DIFFERENTIAL_PERCENTAGE,
             ih.REVERSE_CHARGE,
             ih.CLAIM_REFUND,
             ih.UNDER_IGST_ACT,
             ih.REFUND_ELIGIBILITY,
             ih.ECOMMERCE_GSTIN,
             ih.TDS_GSTIN,
             ih.PNR_OR_UNIQUE_NUMBER,
             ih.AVAIL_PROVISIONAL_ITC,
             ih.ORIGINAL_GSTIN,
             ih.ORIGINAL_STATE_CODE,
             ih.ORIGINAL_TRADE_NAME,
             ih.ORIGINAL_DOCUMENT_TYPE,
             ih.ORIGINAL_DOCUMENT_NUMBER,
             ih.ORIGINAL_DOCUMENT_DATE,
             ih.ORIGINAL_RETURN_PERIOD,
             ih.ORIGINAL_TAXABLE_VALUE,
             ih.ORIGINAL_PORT_CODE,
             ih.TRANSPORT_DATE_TIME,
             ih.TRANSPORTER_ID,
             ih.TRANSPORTER_NAME,
             ih.TRANSPORT_MODE,
             ih.DISTANCE,
             ih.TRANSPORT_DOCUMENT_NUMBER,
             ih.TRANSPORT_DOCUMENT_DATE,
             ih.VEHICLE_NUMBER,
             ih.VEHICLE_TYPE,
             ih.TO_EMAIL_ADDRESSES,
             ih.TO_MOBILE_NUMBERS,
             ih.JW_ORIGINAL_DOC_NUMBER,
             ih.JW_ORIGINAL_DOC_DATE,
             ih.JW_DOC_NUMBER,
             ih.JW_DOC_DATE,
             ih.CUSTOM1,
             ih.CUSTOM2,
             ih.CUSTOM3,
             ih.CUSTOM4,
             ih.CUSTOM5,
             ih.CUSTOM6,
             ih.CUSTOM7,
             ih.CUSTOM8,
             ih.CUSTOM9,
             ih.CUSTOM10,
             ih.REQUEST_JASON,
             ih.RESPONSE_JASON,
             ih.ACK_NUMBER,
             ih.ACK_DATE,
             ih.SIGNED_QR_CODE,
             ih.IRN_STATUS,
             ih.EWAY_BILL_STATUS,
             ih.OGST_STATUS,
             ih.ERROR_MESSAGE,
             ih.INVOICE_ID,
             ih.ORDER_NUMBER,
             ih.REQUEST_ID,
             ih.REFEENCE_ID,
             ih.EWAY_BILL_NUM,
             ih.EWAY_BILL_DATE,
             ih.EWAY_VALIDITY,
             ih.UPI_ID,
             ih.ATTRIBUTE1,
             ih.ATTRIBUTE2,
             ih.ATTRIBUTE3,
             ih.ATTRIBUTE4,
             ih.ATTRIBUTE5,
             ih.ATTRIBUTE6,
             ih.ATTRIBUTE7,
             ih.ATTRIBUTE8,
             ih.ATTRIBUTE9,
             ih.ATTRIBUTE10,
             ih.ATTRIBUTE11,
             ih.ATTRIBUTE12,
             ih.ATTRIBUTE13,
             ih.ATTRIBUTE14,
             ih.ATTRIBUTE15,
             ih.ATTRIBUTE16,
             ih.ATTRIBUTE17,
             ih.ATTRIBUTE18,
             ih.ATTRIBUTE19,
             ih.ATTRIBUTE20,
             ih.PROCESS_FLAG,
             IH.TRX_SOURCE,
             ih.ewb_applicable,
             ih.process_document);

          BEGIN
            SELECT COUNT(*)
              INTO L_TR_COUNT
              FROM CUX_SW_TRANSPORTER_DETAILS
             WHERE record_ID = ih.HEADER_ID;

            IF L_TR_COUNT > 0 THEN
              L_FLAG_TR := 'N';
            ELSE
              L_FLAG_TR := 'Y';
            END IF;

          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              L_FLAG_TR := 'Y';
            WHEN OTHERS THEN
              L_FLAG_TR := 'N';
          END;

          if L_FLAG_TR = 'Y' then
            BEGIN
              INSERT INTO CUX_SW_TRANSPORTER_DETAILS
                (RECORD_ID, AR_GL_DOC_NUM, RECORD_FROM)
              VALUES
                (IH.HEADER_ID, ih.DOC_NUMBER, IH.TRX_SOURCE);
            EXCEPTION
              WHEN OTHERS THEN
                dbms_output.put_line('Error in insert into CUX_SW_TRANSPORTER_DETAILS  :' ||
                                     ih.header_id || '---' ||
                                     ih.DOC_NUMBER );
            END;
          end if;

          BEGIN
            -- 4
            FOR il in inv_line_cur(ih.HEADER_ID) LOOP
              dbms_output.put_line('trxid :' || ih.header_id);
              fnd_file.put_line(fnd_file.log, 'trxid :' || ih.HEADER_ID);

              dbms_output.put_line('The line record count is   ' ||
                                   inv_line_cur%rowcount);
              fnd_file.put_line(fnd_file.log,
                                'The line record count is   ' ||
                                inv_line_cur%rowcount);

              dbms_output.put_line('in lines loop :' || il.LINE_ID);
              fnd_file.put_line(fnd_file.log,
                                'in lines loop :' || il.LINE_ID);

              INSERT INTO CUX_RST_DC_STG_LINE
                (HEADER_ID,
                 SERIAL_NUMBER,
                 IS_SERVICE,
                 HSN,
                 ITEM_ID,
                 PRODUCT_CODE,
                 ITEM_NAME,
                 ITEM_DESCRIPTION,
                 NATURE_OF_JW_DONE,
                 BARCODE,
                 UQC,
                 QUANTITY,
                 FREE_QUANTITY,
                 LOSS_UNIT_OF_MEASURE,
                 LOSS_TOTAL_QUANTITY,
                 RATE,
                 CESS_RATE,
                 STATE_CESS_RATE,
                 CESS_NONAD_VAL_OR_EM_RATE,
                 PRICE_PER_QUANTITY,
                 DISCOUNT_AMOUNT,
                 GROSS_AMOUNT,
                 OTHER_CHARGES,
                 TAXABLE_VALUE,
                 PRE_TAX_VALUE,
                 IGST_AMOUNT,
                 CGST_AMOUNT,
                 SGST_AMOUNT,
                 CESS_AMOUNT,
                 STATE_CESS_AMOUNT,
                 STATE_CES_NON_ADV_AMOUNT,
                 CESS_NON_ADV_AMOUNT,
                 ORDER_LINE_REFERENCE,
                 ORIGIN_COUNTRY,
                 ITEM_SERIAL_NUMBER,
                 ITEM_TOTAL,
                 ITEM_ATTRIBUTE_DETAILS,
                 TAX_TYPE,
                 BATCH_NAME_NUMBER,
                 BATCH_EXPIRY_DATE,
                 WARRANTY_DATE,
                 ITC_ELIGIBILITY,
                 ITC_IGST_AMOUNT,
                 ITC_CGST_AMOUNT,
                 ITC_SGST_AMOUNT,
                 ITC_CESS_AMOUNT,
                 CUSTOM_ITEM1,
                 CUSTOM_ITEM2,
                 CUSTOM_ITEM3,
                 CUSTOM_ITEM4,
                 CUSTOM_ITEM5,
                 CUSTOM_ITEM6,
                 CUSTOM_ITEM7,
                 CUSTOM_ITEM8,
                 CUSTOM_ITEM9,
                 CUSTOM_ITEM10,
                 INVOICE_ID,
                 PROCESS_FLAG,
                 ATTRIBUTE1,
                 ATTRIBUTE2,
                 ATTRIBUTE3,
                 ATTRIBUTE4,
                 ATTRIBUTE5,
                 ATTRIBUTE6,
                 ATTRIBUTE7,
                 ATTRIBUTE8,
                 ATTRIBUTE9,
                 ATTRIBUTE10,
                 ATTRIBUTE11,
                 ATTRIBUTE12,
                 ATTRIBUTE13,
                 ATTRIBUTE14,
                 ATTRIBUTE15,
                 ATTRIBUTE16,
                 ATTRIBUTE17,
                 ATTRIBUTE18,
                 ATTRIBUTE19,
                 ATTRIBUTE20,
                 REQUEST_ID,
                 LINE_ID,
                 TRX_SOURCE,
                 other_charges_rate)
              values
                (il.HEADER_ID,
                 il.SERIAL_NUMBER,
                 il.IS_SERVICE,
                 il.HSN,
                 il.ITEM_ID,
                 il.PRODUCT_CODE,
                 SUBSTR(il.ITEM_NAME, 1, 99),
                 il.ITEM_DESCRIPTION,
                 il.NATURE_OF_JW_DONE,
                 il.BARCODE,
                 il.UQC,
                 il.QUANTITY,
                 il.FREE_QUANTITY,
                 il.LOSS_UNIT_OF_MEASURE,
                 il.LOSS_TOTAL_QUANTITY,
                 il.RATE,
                 il.CESS_RATE,
                 il.STATE_CESS_RATE,
                 il.CESS_NONAD_VAL_OR_EM_RATE,
                 il.PRICE_PER_QUANTITY,
                 il.DISCOUNT_AMOUNT,
                 il.GROSS_AMOUNT,
                 il.OTHER_CHARGES,
                 il.TAXABLE_VALUE,
                 il.PRE_TAX_VALUE,
                 il.IGST_AMOUNT,
                 il.CGST_AMOUNT,
                 il.SGST_AMOUNT,
                 il.CESS_AMOUNT,
                 il.STATE_CESS_AMOUNT,
                 il.STATE_CES_NON_ADV_AMOUNT,
                 il.CESS_NON_ADV_AMOUNT,
                 il.ORDER_LINE_REFERENCE,
                 il.ORIGIN_COUNTRY,
                 il.ITEM_SERIAL_NUMBER,
                 il.ITEM_TOTAL,
                 il.ITEM_ATTRIBUTE_DETAILS,
                 il.TAX_TYPE,
                 il.BATCH_NAME_NUMBER,
                 il.BATCH_EXPIRY_DATE,
                 il.WARRANTY_DATE,
                 il.ITC_ELIGIBILITY,
                 il.ITC_IGST_AMOUNT,
                 il.ITC_CGST_AMOUNT,
                 il.ITC_SGST_AMOUNT,
                 il.ITC_CESS_AMOUNT,
                 il.CUSTOM_ITEM1,
                 il.CUSTOM_ITEM2,
                 il.CUSTOM_ITEM3,
                 il.CUSTOM_ITEM4,
                 il.CUSTOM_ITEM5,
                 il.CUSTOM_ITEM6,
                 il.CUSTOM_ITEM7,
                 il.CUSTOM_ITEM8,
                 il.CUSTOM_ITEM9,
                 il.CUSTOM_ITEM10,
                 il.INVOICE_ID,
                 il.PROCESS_FLAG,
                 il.ATTRIBUTE1,
                 il.ATTRIBUTE2,
                 il.ATTRIBUTE3,
                 il.ATTRIBUTE4,
                 il.ATTRIBUTE5,
                 il.ATTRIBUTE6,
                 il.ATTRIBUTE7,
                 il.ATTRIBUTE8,
                 il.ATTRIBUTE9,
                 il.ATTRIBUTE10,
                 il.ATTRIBUTE11,
                 il.ATTRIBUTE12,
                 il.ATTRIBUTE13,
                 il.ATTRIBUTE14,
                 il.ATTRIBUTE15,
                 il.ATTRIBUTE16,
                 il.ATTRIBUTE17,
                 il.ATTRIBUTE18,
                 il.ATTRIBUTE19,
                 il.ATTRIBUTE20,
                 il.REQUEST_ID,
                 il.LINE_ID,
                 IL.TRX_SOURCE,
                 il.other_charges_rate);
            END LOOP;

            fnd_file.put_line(fnd_file.log, 'after data loop Line ');
            dbms_output.put_line('after data loop Line ');
          END; -- 4
          fnd_file.put_line(fnd_file.log, 'data inserted ');
          dbms_output.put_line('data inserted ');
        END LOOP;
        commit;
        fnd_file.put_line(fnd_file.log, 'data inserted commited');
        dbms_output.put_line('data   inserted commited');

        fnd_file.put_line(fnd_file.log, 'END of the Process.');
        dbms_output.put_line('END of the Process.');

      end if;
    EXCEPTION
      WHEN OTHERS THEN
        fnd_file.put_line(fnd_file.log,
                          'Error in inserting to temp table ' || sqlerrm);
        dbms_output.put_line('error in insert  = CUX_RST_DC_STG_LINE ' ||
                             sqlerrm||
                        dbms_utility.format_error_backtrace);
    END; -- 2

    ERRBUF  := 'Concurrent Program Run Successfully';
    RETCODE := 0;

  EXCEPTION
    WHEN OTHERS THEN
      fnd_file.put_line(fnd_file.log,
                        'insert_data_staging program failed' ||
                        dbms_utility.format_error_backtrace);
      dbms_output.put_line('insert_data_staging program failed' ||
                           dbms_utility.format_error_backtrace);

      ERRBUF  := 'insert_data_staging program failed';
      RETCODE := 2;

  END insert_data_staging; -- 1

-----------------------------------------------

end CUX_RST_DC_PKG;

