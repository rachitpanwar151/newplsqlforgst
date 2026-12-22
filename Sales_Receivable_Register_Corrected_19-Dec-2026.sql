SELECT q.SR_NO,
       q.CUSTOMER_NICK_NAME,
       q.INVOICE_NUMBER,
       q.INVOICE_DATE,
       q.DELIVERY_CHALLAN_NUMBER,
       q.CUSTOMER_GSTIN,
       q.PO_NUMBER,
       q.PRODUCT_CODE,
       q.PRODUCT_DETAIL,
       q.QTY,
       q.RATE_EXCLUDE_TAX,
       q.CURRENCY,
       q.AMOUNT_INR,
       q.CGST_AMOUNT,
       q.SGST_AMOUNT,
       q.IGST_AMOUNT,
       q.TCS,
       q.INVOICE_AMOUNT,
       q.EBS_INVOICE_NUMBER,
       q.RECEIPT_STATUS,
       q.RECEIVED_DATE1,
       q.RECEIVED_DATE2,
       q.RECEIPT_AMT1,
       q.RECEIPT_AMT2,
       q.TDS_AMT1,
       q.TDS_AMT2,
       q.BAL_RECEIVABLE_PER_INVOICE,
       q.OVER_DUE_DAYS,
       q.AGEING,
       q.RECEIVABLE_DAYS,
       q.TYPES_OF_MONTHLY_PAYMENT,
       q.DUE_DATE,
       q.EXPIRED_OR_NOT_IN_THIS_PERIOD,
       q.EXPIRE_OR_NOT_FOR_NEXT_MONTH,

       CASE WHEN q.EXPIRE_OR_NOT_FOR_NEXT_MONTH = 'NO'
            THEN q.BAL_RECEIVABLE_PER_INVOICE
            ELSE NULL
       END AS TOT_RECV_AMT_NEXT_MONTH,

       CASE WHEN q.EXPIRE_OR_NOT_FOR_NEXT_MONTH = 'YES'
            THEN q.BAL_RECEIVABLE_PER_INVOICE
            ELSE NULL
       END AS MATURE_AMOUNT_OF_NEXT_MONTH,

       CASE WHEN q.EXPIRED_OR_NOT_IN_THIS_PERIOD = 'YES'
             AND q.BAL_RECEIVABLE_PER_INVOICE IS NOT NULL
            THEN q.BAL_RECEIVABLE_PER_INVOICE
            ELSE NULL
       END AS DUE_DATE_BUT_DIDNT_RECEIVED,

       q.OUTSTANDING_AMOUNT,
       q.AGE_0_30_DAYS,
       q.AGE_31_60_DAYS,
       q.AGE_61_90_DAYS,
       q.AGE_91_120_DAYS,
       q.AGE_121_150_DAYS,
       q.AGE_151_180_DAYS,
       q.AGE_181_365_DAYS,
       q.AGE_OVER_365_DAYS
  FROM (
SELECT ROW_NUMBER() OVER (ORDER BY RCTA.ORG_ID, RCTA.TRX_NUMBER, RCTA.CUSTOMER_TRX_ID) AS SR_NO,

       nvl((SELECT HP.PARTY_NAME
          FROM HZ_CUST_ACCOUNTS HCA,
               HZ_PARTIES HP
         WHERE HCA.PARTY_ID = HP.PARTY_ID
           AND HCA.CUST_ACCOUNT_ID = RCTA.SOLD_TO_CUSTOMER_ID
       ),(SELECT max(CUSTOMER_NAME)
          FROM AR_CUSTOMERS
         WHERE CUSTOMER_ID = RCTA.BILL_TO_CUSTOMER_ID)) AS CUSTOMER_NICK_NAME,

       RCTA.ATTRIBUTE5 AS INVOICE_NUMBER,

       TO_CHAR(RCTA.TRX_DATE, 'DD-MM-RRRR') AS INVOICE_DATE,

       (SELECT COPL.SHIP_TO_NUMBER
          FROM OE_ORDER_HEADERS_ALL OOHA,
               OE_ORDER_LINES_ALL OOLA,
               WSH_DELIVERY_DETAILS WDD,
               WSH_DELIVERY_ASSIGNMENTS WDA,
               WSH_NEW_DELIVERIES WND,
               CUX.CUX_OM_PLAN_LINES_ALL COPL,
               CUX.CUX_OM_PLAN_HEADERS_ALL COPH,
               RA_CUSTOMER_TRX_LINES_ALL RCTLA
         WHERE COPL.HEADER_ID = COPH.HEADER_ID
           AND COPL.LINE_ID = TO_NUMBER(OOLA.ATTRIBUTE5)
           AND OOHA.HEADER_ID = OOLA.HEADER_ID
           AND OOLA.LINE_ID = WDD.SOURCE_LINE_ID
           AND OOLA.HEADER_ID = WDD.SOURCE_HEADER_ID
           AND WDD.DELIVERY_DETAIL_ID = WDA.DELIVERY_DETAIL_ID
           AND WDA.DELIVERY_ID = WND.DELIVERY_ID
           AND RCTLA.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RCTLA.SALES_ORDER = TO_CHAR(OOHA.ORDER_NUMBER)
           AND RCTLA.INTERFACE_LINE_ATTRIBUTE6 = TO_CHAR(OOLA.LINE_ID)
           AND RCTA.INTERFACE_HEADER_ATTRIBUTE3 = TO_CHAR(WND.DELIVERY_ID)
           AND RCTLA.INTERFACE_LINE_CONTEXT = 'ORDER ENTRY'
           AND ROWNUM = 1
       ) AS DELIVERY_CHALLAN_NUMBER,

       (SELECT HCSUA.ATTRIBUTE1
          FROM HZ_CUST_SITE_USES_ALL HCSUA
         WHERE HCSUA.SITE_USE_ID = RCTA.BILL_TO_SITE_USE_ID
       ) AS CUSTOMER_GSTIN,

       (SELECT OOHA.CUST_PO_NUMBER
          FROM OE_ORDER_HEADERS_ALL OOHA,
               RA_CUSTOMER_TRX_LINES_ALL RCTLA
         WHERE RCTLA.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND OOHA.ORDER_NUMBER = TO_NUMBER(RCTLA.SALES_ORDER)
           AND ROWNUM = 1
       ) AS PO_NUMBER,

       (SELECT '''' || MAX(MTL.SEGMENT1)
          FROM RA_CUSTOMER_TRX_LINES_ALL    RCTL,
               MTL_SYSTEM_ITEMS_B           MTL,
               ORG_ORGANIZATION_DEFINITIONS OOD
         WHERE RCTL.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RCTL.CUSTOMER_TRX_LINE_ID =
               (SELECT MIN(L.CUSTOMER_TRX_LINE_ID)
                  FROM RA_CUSTOMER_TRX_LINES_ALL L
                 WHERE L.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                   AND L.LINE_TYPE = 'LINE')
           AND MTL.INVENTORY_ITEM_ID = RCTL.INVENTORY_ITEM_ID
           AND MTL.ORGANIZATION_ID   = OOD.ORGANIZATION_ID
           AND OOD.OPERATING_UNIT    = RCTA.ORG_ID
        HAVING MAX(MTL.SEGMENT1) IS NOT NULL) AS PRODUCT_CODE,

       (SELECT TRIM(REGEXP_REPLACE(MAX(MTL.DESCRIPTION),
                    '[^a-zA-Z!@#$%^&*{}\|+=1234567890:"''<>,.℃± ]'))
          FROM RA_CUSTOMER_TRX_LINES_ALL    RCTL,
               MTL_SYSTEM_ITEMS_B           MTL,
               ORG_ORGANIZATION_DEFINITIONS OOD
         WHERE RCTL.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RCTL.CUSTOMER_TRX_LINE_ID =
               (SELECT MIN(L.CUSTOMER_TRX_LINE_ID)
                  FROM RA_CUSTOMER_TRX_LINES_ALL L
                 WHERE L.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                   AND L.LINE_TYPE = 'LINE')
           AND MTL.INVENTORY_ITEM_ID = RCTL.INVENTORY_ITEM_ID
           AND MTL.ORGANIZATION_ID   = OOD.ORGANIZATION_ID
           AND OOD.OPERATING_UNIT    = RCTA.ORG_ID) AS PRODUCT_DETAIL,

       (SELECT SUM(NVL(RCTL.QUANTITY_INVOICED, RCTL.QUANTITY_CREDITED))
          FROM RA_CUSTOMER_TRX_LINES_ALL RCTL
         WHERE RCTL.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RCTL.LINE_TYPE = 'LINE'
       ) AS QTY,

       (SELECT ROUND(SUM(RCTL.UNIT_SELLING_PRICE * RCTL.QUANTITY_INVOICED)
                     / NULLIF(SUM(RCTL.QUANTITY_INVOICED), 0), 4)
          FROM RA_CUSTOMER_TRX_LINES_ALL RCTL
         WHERE RCTL.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RCTL.LINE_TYPE = 'LINE'
       ) AS RATE_EXCLUDE_TAX,

       RCTA.INVOICE_CURRENCY_CODE AS CURRENCY,

       /* AMOUNT_INR */
       (SELECT ROUND(SUM(RACTL.EXTENDED_AMOUNT), 4)
          FROM RA_CUSTOMER_TRX_LINES_ALL RACTL
         WHERE RACTL.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RACTL.LINE_TYPE = 'LINE'
       ) AS AMOUNT_INR,

       /* CGST_AMOUNT */
       NVL((SELECT SUM(TRXLB.EXTENDED_AMOUNT)
              FROM RA_CUSTOMER_TRX_LINES_ALL TRXLA,
                   RA_CUSTOMER_TRX_LINES_ALL TRXLB,
                   ZX_RATES_B ZR
             WHERE TRXLA.CUSTOMER_TRX_LINE_ID = TRXLB.LINK_TO_CUST_TRX_LINE_ID
               AND TRXLB.VAT_TAX_ID = ZR.TAX_RATE_ID
               AND ZR.TAX = 'CGST_OUT'
               AND TRXLA.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID), 0) AS CGST_AMOUNT,

       /* SGST_AMOUNT */
       NVL((SELECT SUM(TRXLB.EXTENDED_AMOUNT)
              FROM RA_CUSTOMER_TRX_LINES_ALL TRXLA,
                   RA_CUSTOMER_TRX_LINES_ALL TRXLB,
                   ZX_RATES_B ZR
             WHERE TRXLA.CUSTOMER_TRX_LINE_ID = TRXLB.LINK_TO_CUST_TRX_LINE_ID
               AND TRXLB.VAT_TAX_ID = ZR.TAX_RATE_ID
               AND ZR.TAX = 'SGST_OUT'
               AND TRXLA.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID), 0) AS SGST_AMOUNT,

       /* IGST_AMOUNT */
       NVL((SELECT SUM(TRXLB.EXTENDED_AMOUNT)
              FROM RA_CUSTOMER_TRX_LINES_ALL TRXLA,
                   RA_CUSTOMER_TRX_LINES_ALL TRXLB,
                   ZX_RATES_B ZR
             WHERE TRXLA.CUSTOMER_TRX_LINE_ID = TRXLB.LINK_TO_CUST_TRX_LINE_ID
               AND TRXLB.VAT_TAX_ID = ZR.TAX_RATE_ID
               AND ZR.TAX = 'IGST_OUT'
               AND TRXLA.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID), 0) AS IGST_AMOUNT,

       /* TCS */
       (SELECT SUM(RCTLA.EXTENDED_AMOUNT)
          FROM RA_CUSTOMER_TRX_LINES_ALL RCTLA
         WHERE RCTLA.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RCTLA.AUTOTAX IS NULL
           AND RCTLA.AMOUNT_INCLUDES_TAX_FLAG = 'N'
       ) AS TCS,

       /* INVOICE_AMOUNT - RECEIVABLE DISTRIBUTION AMOUNT */
       (SELECT SUM(RACD.AMOUNT)
          FROM RA_CUST_TRX_LINE_GL_DIST_ALL RACD
         WHERE RACD.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND RACD.ACCOUNT_CLASS = 'REC'
           AND RACD.LATEST_REC_FLAG = 'Y'
       ) AS INVOICE_AMOUNT,

       RCTA.TRX_NUMBER AS EBS_INVOICE_NUMBER,

       /* CHANGED BY RPANWAR ON 14-DEC-2026: Receipt status as of selected cutoff date */
       (SELECT CASE WHEN COUNT(*) > 0 THEN 'RECEIPT APPLIED' ELSE 'NO RECEIPT' END
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
       ) AS RECEIPT_STATUS,

       /* RECEIPT DATE 1 = MIN */
       (SELECT to_char(MIN(ACR.RECEIPT_DATE),'DD-MM-RRRR')
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           /* ADDED BY RPANWAR ON 14-DEC-2026: Exclude receipts dated/booked after P_DATE */
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
       ) AS RECEIVED_DATE1,

       /* RECEIPT DATE 2 = MAX (only if different from MIN) */
       (SELECT CASE WHEN MAX(ACR.RECEIPT_DATE) > MIN(ACR.RECEIPT_DATE)
                    THEN to_char(MAX(ACR.RECEIPT_DATE),'DD-MM-RRRR') END
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           /* ADDED BY RPANWAR ON 14-DEC-2026: Exclude receipts dated/booked after P_DATE */
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
       ) AS RECEIVED_DATE2,

       /* cash amount on MIN date */
       (SELECT SUM(ARA.AMOUNT_APPLIED)
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           /* ADDED BY RPANWAR ON 14-DEC-2026: Exclude receipts dated/booked after P_DATE */
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ACR.RECEIPT_METHOD_ID <> 1002
           AND ACR.RECEIPT_DATE = (SELECT MIN(A2.RECEIPT_DATE)
                                     FROM AR_CASH_RECEIPTS_ALL A2,
                                          AR_RECEIVABLE_APPLICATIONS_ALL B2
                                    WHERE A2.CASH_RECEIPT_ID = B2.CASH_RECEIPT_ID
                                      AND B2.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                                      AND B2.APPLICATION_TYPE = 'CASH'
                                      AND B2.STATUS  = 'APP'
                                      AND B2.DISPLAY = 'Y'
                                       /* ADDED BY RPANWAR ON 14-DEC-2026: MIN receipt as of P_DATE */
                                       AND A2.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
                                       AND B2.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1)
       ) AS RECEIPT_AMT1,

       /* cash amount after MIN date */
       (SELECT SUM(ARA.AMOUNT_APPLIED)
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           /* ADDED BY RPANWAR ON 14-DEC-2026: Exclude receipts dated/booked after P_DATE */
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ACR.RECEIPT_METHOD_ID <> 1002
           AND ACR.RECEIPT_DATE > (SELECT MIN(A2.RECEIPT_DATE)
                                     FROM AR_CASH_RECEIPTS_ALL A2,
                                          AR_RECEIVABLE_APPLICATIONS_ALL B2
                                    WHERE A2.CASH_RECEIPT_ID = B2.CASH_RECEIPT_ID
                                      AND B2.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                                      AND B2.APPLICATION_TYPE = 'CASH'
                                      AND B2.STATUS  = 'APP'
                                      AND B2.DISPLAY = 'Y'
                                       /* ADDED BY RPANWAR ON 14-DEC-2026: MIN receipt as of P_DATE */
                                       AND A2.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
                                       AND B2.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1)
       ) AS RECEIPT_AMT2,

       /* TDS amount on MIN date */
       (SELECT SUM(ARA.AMOUNT_APPLIED)
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           /* ADDED BY RPANWAR ON 14-DEC-2026: Exclude receipts dated/booked after P_DATE */
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ACR.RECEIPT_METHOD_ID = 1002
           AND ACR.RECEIPT_DATE = (SELECT MIN(A2.RECEIPT_DATE)
                                     FROM AR_CASH_RECEIPTS_ALL A2,
                                          AR_RECEIVABLE_APPLICATIONS_ALL B2
                                    WHERE A2.CASH_RECEIPT_ID = B2.CASH_RECEIPT_ID
                                      AND B2.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                                      AND B2.APPLICATION_TYPE = 'CASH'
                                      AND B2.STATUS  = 'APP'
                                      AND B2.DISPLAY = 'Y'
                                       /* ADDED BY RPANWAR ON 14-DEC-2026: MIN receipt as of P_DATE */
                                       AND A2.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
                                       AND B2.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1)
       ) AS TDS_AMT1,

       /* TDS amount after MIN date */
       (SELECT SUM(ARA.AMOUNT_APPLIED)
          FROM AR_CASH_RECEIPTS_ALL ACR,
               AR_RECEIVABLE_APPLICATIONS_ALL ARA
         WHERE ACR.CASH_RECEIPT_ID = ARA.CASH_RECEIPT_ID
           AND ARA.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
           AND ARA.APPLICATION_TYPE = 'CASH'
           AND ARA.STATUS  = 'APP'
           AND ARA.DISPLAY = 'Y'
           /* ADDED BY RPANWAR ON 14-DEC-2026: Exclude receipts dated/booked after P_DATE */
           AND ACR.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
           AND ACR.RECEIPT_METHOD_ID = 1002
           AND ACR.RECEIPT_DATE > (SELECT MIN(A2.RECEIPT_DATE)
                                     FROM AR_CASH_RECEIPTS_ALL A2,
                                          AR_RECEIVABLE_APPLICATIONS_ALL B2
                                    WHERE A2.CASH_RECEIPT_ID = B2.CASH_RECEIPT_ID
                                      AND B2.APPLIED_CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                                      AND B2.APPLICATION_TYPE = 'CASH'
                                      AND B2.STATUS  = 'APP'
                                      AND B2.DISPLAY = 'Y'
                                       /* ADDED BY RPANWAR ON 14-DEC-2026: MIN receipt as of P_DATE */
                                       AND A2.RECEIPT_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
                                       AND B2.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1)
       ) AS TDS_AMT2,

/* CHANGED BY RPANWAR ON 19-DEC-2026:
   Use the same cutoff-based schedule balance for invoice balance and ageing.
   Credit memo schedules are retained (APS.CLASS <> 'PMT' only). */
       NVL(AG.OUTSTANDING, 0) AS BAL_RECEIVABLE_PER_INVOICE,
       AG.OVER_DUE_DAYS,

       CASE
         WHEN AG.OPEN_DUE_DATE IS NULL                 THEN NULL
         WHEN AG.OUTSTANDING = 0                  THEN 'Closed'
         WHEN AG.DAYS < 0                         THEN 'Not yet due'
         WHEN AG.DAYS BETWEEN 0   AND 30          THEN '0-30 days'
         WHEN AG.DAYS BETWEEN 31  AND 60          THEN '31-60 days'
         WHEN AG.DAYS BETWEEN 61  AND 90          THEN '61-90 days'
         WHEN AG.DAYS BETWEEN 91  AND 120         THEN '91-120 days'
         WHEN AG.DAYS BETWEEN 121 AND 150         THEN '121-150 days'
         WHEN AG.DAYS BETWEEN 151 AND 180         THEN '151-180 days'
         WHEN AG.DAYS BETWEEN 181 AND 365         THEN '181-365 days'
         ELSE 'More than 1 year'
       END AS AGEING,

       (SELECT CASE
                 WHEN RT.NAME LIKE '%150%' THEN 150
                 WHEN RT.NAME LIKE '%90%'  THEN 90
                 WHEN RT.NAME LIKE '%60%'  THEN 60
                 WHEN RT.NAME LIKE '%45%'  THEN 45
                 WHEN RT.NAME LIKE '%30%'  THEN 30
                 WHEN RT.NAME LIKE '%0%'   THEN 0
                 ELSE NULL
               END
          FROM RA_TERMS_VL RT
         WHERE RT.TERM_ID = RCTA.TERM_ID
       ) AS RECEIVABLE_DAYS,

       (SELECT RT.NAME
          FROM RA_TERMS_VL RT
         WHERE RT.TERM_ID = RCTA.TERM_ID
       ) AS TYPES_OF_MONTHLY_PAYMENT,

       /* CHANGED BY RPANWAR ON 14-DEC-2026: Due-date status calculated as of selected P_DATE */
       to_char(NVL(AG.OPEN_DUE_DATE, AG.DUE_DATE),'DD-MM-RRRR') AS DUE_DATE,

       CASE
         WHEN TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) > (SELECT MAX(APS.DUE_DATE)
                                  FROM AR_PAYMENT_SCHEDULES_ALL APS
                                 WHERE APS.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                                   AND APS.CLASS = 'INV')
         THEN 'YES'
         ELSE 'NO'
       END AS EXPIRED_OR_NOT_IN_THIS_PERIOD,

       CASE
         WHEN ADD_MONTHS(TRUNC(TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)), 'MM'), 1) > (SELECT MAX(APS.DUE_DATE)
                                                       FROM AR_PAYMENT_SCHEDULES_ALL APS
                                                      WHERE APS.CUSTOMER_TRX_ID = RCTA.CUSTOMER_TRX_ID
                                                        AND APS.CLASS = 'INV')
         THEN 'YES'
         ELSE 'NO'
       END AS EXPIRE_OR_NOT_FOR_NEXT_MONTH,

       AG.OUTSTANDING  AS OUTSTANDING_AMOUNT,
       AG.AGE_0_30     AS AGE_0_30_DAYS,
       AG.AGE_31_60    AS AGE_31_60_DAYS,
       AG.AGE_61_90    AS AGE_61_90_DAYS,
       AG.AGE_91_120   AS AGE_91_120_DAYS,
       AG.AGE_121_150  AS AGE_121_150_DAYS,
       AG.AGE_151_180  AS AGE_151_180_DAYS,
       AG.AGE_181_365  AS AGE_181_365_DAYS,
       AG.AGE_OVER_365 AS AGE_OVER_365_DAYS
  FROM RA_CUSTOMER_TRX_ALL RCTA,

       /* CHANGED BY RPANWAR ON 19-DEC-2026:
          Schedule-wise historical outstanding as of P_DATE.
          Credit memos are included; payment schedules (PMT) are excluded.
          Ageing buckets are calculated per open schedule before invoice aggregation. */
       (SELECT G.ORG_ID,
               G.CUSTOMER_TRX_ID,
               MIN(G.DUE_DATE) AS DUE_DATE,
               MIN(CASE WHEN G.SCHEDULE_BALANCE <> 0 THEN G.DUE_DATE END) AS OPEN_DUE_DATE,
               SUM(G.SCHEDULE_BALANCE) AS OUTSTANDING,
               CASE
                 WHEN MAX(CASE WHEN G.SCHEDULE_BALANCE <> 0
                                    AND G.DUE_DATE <= TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE))
                               THEN TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE END) IS NOT NULL
                 THEN MAX(CASE WHEN G.SCHEDULE_BALANCE <> 0
                                    AND G.DUE_DATE <= TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE))
                               THEN TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE END)
                 ELSE TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE))
                      - MIN(CASE WHEN G.SCHEDULE_BALANCE <> 0 THEN G.DUE_DATE END)
               END AS DAYS,
               NVL(MAX(CASE WHEN G.SCHEDULE_BALANCE <> 0
                                  AND G.DUE_DATE <= TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE))
                            THEN TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE END),0) AS OVER_DUE_DAYS,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 0 AND 30
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_0_30,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 31 AND 60
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_31_60,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 61 AND 90
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_61_90,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 91 AND 120
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_91_120,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 121 AND 150
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_121_150,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 151 AND 180
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_151_180,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE BETWEEN 181 AND 365
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_181_365,
               SUM(CASE WHEN G.SCHEDULE_BALANCE <> 0
                              AND TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) - G.DUE_DATE > 365
                        THEN G.SCHEDULE_BALANCE ELSE 0 END) AS AGE_OVER_365
          FROM (SELECT APS.ORG_ID,
                       APS.CUSTOMER_TRX_ID,
                       TRUNC(APS.DUE_DATE) AS DUE_DATE,
                       ROUND(NVL(APS.AMOUNT_DUE_ORIGINAL * NVL(APS.EXCHANGE_RATE,1),0)
                         + NVL((SELECT SUM(ADJ.ACCTD_AMOUNT)
                                  FROM AR_ADJUSTMENTS_ALL ADJ
                                 WHERE ADJ.PAYMENT_SCHEDULE_ID = APS.PAYMENT_SCHEDULE_ID
                                   AND ADJ.STATUS = 'A'
                                   AND ADJ.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1),0)
                         - NVL((SELECT SUM(ARA.ACCTD_AMOUNT_APPLIED_TO)
                                  FROM AR_RECEIVABLE_APPLICATIONS_ALL ARA
                                 WHERE ARA.APPLIED_PAYMENT_SCHEDULE_ID = APS.PAYMENT_SCHEDULE_ID
                                   AND ARA.STATUS = 'APP'
                                   AND ARA.GL_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1),0),2) AS SCHEDULE_BALANCE
                  FROM AR_PAYMENT_SCHEDULES_ALL APS
                 WHERE APS.ORG_ID IN (821, 961, 1064, 1062)
                   AND APS.CLASS <> 'PMT'
                   AND APS.DUE_DATE IS NOT NULL) G
         GROUP BY G.ORG_ID, G.CUSTOMER_TRX_ID) AG

 WHERE AG.CUSTOMER_TRX_ID(+) = RCTA.CUSTOMER_TRX_ID
   AND AG.ORG_ID(+) = RCTA.ORG_ID
    /* CHANGED BY RPANWAR ON 14-DEC-2026: Show invoices created and dated up to selected P_DATE only */
    AND RCTA.CREATION_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
    AND RCTA.TRX_DATE < TRUNC(NVL(TO_DATE(SUBSTR(REPLACE(REPLACE(REPLACE(:P_DATE,'-',''),'/',''),' ',''),1,8),'YYYYMMDD'), SYSDATE)) + 1
    /* CHANGED BY RPANWAR ON 19-DEC-2026: Aging workbook starts from 02-Jan-2023 */
    AND RCTA.TRX_DATE >= DATE '2023-01-02'
   --AND RCTA.ATTRIBUTE5='523202610001'
   AND RCTA.ORG_ID IN (821, 961, 1064, 1062)
   AND RCTA.COMPLETE_FLAG = 'Y'
       ) q
 ORDER BY q.EBS_INVOICE_NUMBER;
 
 