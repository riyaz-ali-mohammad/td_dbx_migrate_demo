-- Databricks notebook source
-- VX_AML consumption views (legacy_scripts/ddl/PRD_Views/VX_AML).
-- Views live in their own schema VX_AML, so VX_AML.AML_TXN_DAILY / VX_AML.SAR_CANDIDATE no longer collide with
-- the base tables DB_ODS.AML_TXN_DAILY / DB_AML.SAR_CANDIDATE.
-- LOCKING ... FOR ACCESS dropped (Delta readers use snapshot isolation).
USE CATALOG IDENTIFIER(:catalog)

-- COMMAND ----------

-- Consumption view on AML investigation cases.

CREATE OR REPLACE VIEW VX_AML.AML_CASE
DEFAULT COLLATION UTF8_LCASE_RTRIM
AS
SELECT cse.CASE_ID,
       cse.PARTY_ID,
       cse.CASE_OPEN_DT,
       cse.CASE_STATUS_CD,
       cse.CASE_PRIORITY_NR,
       cse.QUEUE_CD,
       cse.SLA_DUE_DT,
       CASE WHEN cse.CASE_STATUS_CD <> 'CLOSD'
             AND cse.SLA_DUE_DT < CURRENT_DATE
            THEN 'Y' ELSE 'N'
       END                                  AS OVER_SLA_IND,
       cse.ALERT_CNT,
       cse.TOTAL_ALERT_SCORE,
       cse.TOTAL_HIT_GBP_AMT,
       cse.RULE_LIST,
       cse.SAR_CANDIDATE_IND,
       cse.RISK_BAND_CD,
       cse.SEGMENT_CD,
       cse.FIRST_ALERT_DT,
       cse.LAST_ALERT_DT,
       cse.CASE_CLOSE_DT,
       cse.CLOSE_REASON_CD,
       cse.CO_UPD_TMS
FROM
       DB_AML.AML_CASE                 cse

-- COMMAND ----------

-- Consumption view on the AML transaction fact.

CREATE OR REPLACE VIEW VX_AML.AML_TXN_DAILY
DEFAULT COLLATION UTF8_LCASE_RTRIM
AS
SELECT
       txn.TXN_REF,
       txn.SUPPLIER_CD,
       txn.BOOKING_DT,
       txn.VALUE_DT,
       txn.TXN_TMS,
       txn.ACCT_ID,
       txn.SORT_CD,
       txn.ACCT_NR,
       txn.PARTY_ID,
       txn.PRDT_CD,
       txn.SEGMENT_CD,
       txn.TXN_TYP_CD,
       txn.PAY_SCHEME_CD,
       txn.CHNL_CD,
       txn.DR_CR_IND,
       txn.TXN_AMT,
       txn.TXN_CCY_CD,
       txn.ORIG_AMT,
       txn.ORIG_CCY_CD,
       txn.GBP_AMT,
       txn.GBP_RATE,
       txn.CASH_IND,
       txn.XBORDER_IND,
       txn.ROUND_AMT_IND,
       txn.NARRATIVE_TXT,
       txn.CPTY_ID,
       txn.CPTY_NM,
       txn.CPTY_SORT_CD,
       txn.CPTY_ACCT_NR,
       txn.CPTY_IBAN,
       txn.CPTY_BIC_CD,
       txn.CPTY_BANK_CTRY_CD,
       txn.CPTY_CTRY_CD,
       txn.CPTY_CTRY_RISK_CD,
       txn.CPTY_INTERNAL_IND,
       txn.CPTY_PARTY_ID,
       txn.ORDERING_CUST_NM,
       txn.BENEF_CUST_NM,
       txn.PAYMENT_REF,
       txn.E2E_ID,
       txn.UETR,
       txn.SWIFT_MSG_TYP_CD,
       txn.INTERMED_BIC_CD,
       txn.MCC_CD,
       txn.MCC_RISK_CD,
       txn.MERCHANT_NM,
       txn.MERCHANT_CTRY_CD,
       txn.CARD_TOKEN,
       txn.CARD_PRESENT_IND,
       txn.ATM_ID,
       txn.BRANCH_SORT_CD,
       txn.CHEQUE_NR,
       txn.DEVICE_ID,
       txn.IP_CTRY_CD,
       txn.AUTH_METHOD_CD,
       txn.COP_RESULT_CD,
       txn.APP_FRAUD_IND,
       txn.RETURN_REASON_CD,
       txn.REVERSAL_IND,
       txn.ORIG_TXN_REF,
       txn.BAL_AFTER_AMT,
       txn.TXN_STATUS_CD,
       txn.FEE_AMT,
       txn.PURPOSE_CD,
       txn.PARTY_RISK_RATING_CD,
       txn.PARTY_PEP_IND,
       txn.HRC_IND,
       txn.SANC_HIT_IND,
       txn.DQ_ERR_IND,
       txn.BATCH_ID,
       txn.FILE_SEQ_NR,
       txn.LOAD_TMS,
       txn.CO_UPD_TMS
FROM
       DB_ODS.AML_TXN_DAILY            txn

-- COMMAND ----------

-- Consumption view on the customer risk score.

CREATE OR REPLACE VIEW VX_AML.PARTY_RISK_SCORE
DEFAULT COLLATION UTF8_LCASE_RTRIM
AS
SELECT prs.PARTY_ID,
       pty.PARTY_TYP_CD,
       pty.FULL_NM,
       pty.BIRTH_DT,
       pty.SEGMENT_CD,
       pty.RESIDENCE_CTRY_CD,
       pty.NATIONALITY_CD,
       pty.PEP_IND,
       pty.KYC_STATUS_CD,
       pty.KYC_REVIEW_DUE_DT,
       prs.SCORE_DT,
       prs.CTRY_SCORE,
       prs.PEP_SCORE,
       prs.OCCP_SCORE,
       prs.PRDT_SCORE,
       prs.CHNL_SCORE,
       prs.ALERT_SCORE,
       prs.SANC_SCORE,
       prs.KYC_SCORE,
       prs.ADV_MEDIA_SCORE,
       prs.TOTAL_SCORE,
       prs.RISK_BAND_CD,
       prs.PREV_RISK_BAND_CD,
       prs.BAND_CHG_IND,
       prs.EDD_REQUIRED_IND,
       prs.NEXT_REVIEW_DT,
       prs.CO_UPD_TMS
FROM
       DB_AML.PARTY_RISK_SCORE         prs

       INNER JOIN
       DB_ODS.PARTY                    pty
          ON  pty.PARTY_ID = prs.PARTY_ID

-- COMMAND ----------

-- Consumption view on SAR candidates (tipping-off sensitive, POCA 2002 s.333A).

CREATE OR REPLACE VIEW VX_AML.SAR_CANDIDATE
DEFAULT COLLATION UTF8_LCASE_RTRIM
AS
SELECT sar.CASE_ID,
       sar.PARTY_ID,
       cse.SEGMENT_CD,
       cse.CASE_STATUS_CD,
       cse.CASE_PRIORITY_NR,
       cse.QUEUE_CD,
       sar.IDENT_DT,
       sar.SAR_REASON_CD,
       sar.TOTAL_GBP_AMT,
       sar.SANC_HIT_IND,
       sar.DAML_IND,
       sar.NARRATIVE_SUMMARY,
       sar.SAR_STATUS_CD,
       sar.CO_UPD_TMS
FROM
       DB_AML.SAR_CANDIDATE            sar

       INNER JOIN
       DB_AML.AML_CASE                 cse
          ON  cse.CASE_ID = sar.CASE_ID

-- COMMAND ----------

-- Consumption view on transaction monitoring alerts.

CREATE OR REPLACE VIEW VX_AML.TM_ALERT
DEFAULT COLLATION UTF8_LCASE_RTRIM
AS
SELECT al.ALERT_ID,
       al.RULE_CD,
       al.PARTY_ID,
       al.ACCT_ID,
       COALESCE (psn.SEGMENT_CD, 'RET')     AS SEGMENT_CD,
       al.BUSINESS_DT,
       al.ALERT_TMS,
       al.ALERT_SCORE,
       al.HIT_GBP_AMT,
       al.HIT_CNT,
       al.LOOKBACK_START_DT,
       al.LOOKBACK_END_DT,
       al.TRIGGER_TXN_REF,
       al.TRIGGER_SUPPLIER_CD,
       al.ALERT_STATUS_CD,
       al.SUPPRESS_REASON_CD,
       al.CASE_ID,
       al.HIT_DETAIL,
       al.CO_UPD_TMS
FROM
       DB_AML.TM_ALERT                 al

       LEFT OUTER JOIN
       DB_ODS.PARTY_SNAPSHOT           psn
          ON  psn.PARTY_ID = al.PARTY_ID
