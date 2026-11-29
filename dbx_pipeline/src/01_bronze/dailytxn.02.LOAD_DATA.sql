-- Databricks notebook source
-- MAGIC %md
-- MAGIC # dailytxn.02.LOAD_DATA
-- MAGIC Replaces the Teradata MultiLoad job `dailytxn.02.LOAD_DATA.mld`.
-- MAGIC
-- MAGIC | MultiLoad | Databricks |
-- MAGIC |---|---|
-- MAGIC | `.IMPORT INFILE ../data/dailytxn.dat FORMAT TEXT` (read twice, once per layout) | one `read_files(:landing_path || '/dailytxn.dat', format => 'text')` on a Unity Catalog volume |
-- MAGIC | `.LAYOUT ddl_DLYTXN_DATA_RAW` (62 fields, 1243 bytes), `APPLY WHERE txt_RECTYPE = 'D'` | `substring()` into `DLYTXN_DATA_RAW` |
-- MAGIC | `.LAYOUT ddl_DLYTXN_CTRL_RAW` (8 fields + 1150 filler), `APPLY WHERE ctl_RECTYPE IN ('H','T')` | `substring()` into `DLYTXN_CTRL_RAW` |
-- MAGIC | `MARK DUPLICATE INSERT ROWS` / `IGNORE DUPLICATE INSERT ROWS` | both targets are MULTISET tables with a non-unique primary index, so MultiLoad loads every record. No de-duplication is done here; duplicates in the file are handled by `dailytxn.03.TRANSFORM_DATA` as in the legacy batch |
-- MAGIC | `ERRLIMIT 500` | records shorter than 1243 bytes are not loaded; the task fails when there are more than 500 |
-- MAGIC | `DELETE` + load | one `INSERT OVERWRITE` per table |
-- MAGIC | `DROP TABLE` work/error tables, `RELEASE MLOAD`, SESSIONS, TENACITY, SLEEP, CHECKPOINT | not needed |
-- MAGIC
-- MAGIC Parameters: `catalog`, `landing_path`.

-- COMMAND ----------

USE CATALOG IDENTIFIER(:catalog)

-- COMMAND ----------

/**************************************************************************\
* READ THE DAILY TRANSACTION FILE (fixed width, 1243 bytes)                *
* RECTYPE H = supplier header, D = detail, T = supplier trailer            *
\**************************************************************************/
CREATE OR REPLACE TEMPORARY TABLE VT_DLYTXN_FILE AS
SELECT value                  AS REC,
       char_length (value)    AS REC_LEN
FROM   read_files(:landing_path || '/dailytxn.dat', format => 'text')

-- COMMAND ----------

/* ------------------------------------------------------------------------ *
 * ERRLIMIT 500: stop when too many records do not fit the layout           *
 * ------------------------------------------------------------------------ */
BEGIN
  DECLARE v_rej_cnt BIGINT;
  SET v_rej_cnt = (SELECT COUNT(*) FROM VT_DLYTXN_FILE WHERE REC_LEN < 1243);
  IF v_rej_cnt > 500 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'dailytxn.02.LOAD_DATA: ' || v_rej_cnt || ' records shorter than 1243 bytes exceed ERRLIMIT 500';
  END IF;
END

-- COMMAND ----------

/**************************************************************************\
* DATA LOAD - DETAIL RECORDS                                               *
\**************************************************************************/
INSERT OVERWRITE DB_TRANS_IMPORTS.DLYTXN_DATA_RAW
(
       RECTYPE,
       SUPPLIER_CD,
       FILE_SEQ_NR,
       TXN_REF,
       TXN_SEQ_NR,
       SORT_CD,
       ACCT_NR,
       TXN_TYP_CD,
       CHNL_CD,
       DR_CR_IND,
       TXN_AMT,
       TXN_CCY,
       ORIG_AMT,
       ORIG_CCY,
       BOOKING_DT,
       VALUE_DT,
       TXN_TMS,
       NARRATIVE,
       CPTY_NM,
       CPTY_SORT_CD,
       CPTY_ACCT_NR,
       CPTY_IBAN,
       CPTY_BIC,
       CPTY_BANK_CTRY,
       CPTY_CTRY,
       ORDERING_CUST_NM,
       BENEF_CUST_NM,
       PAYMENT_REF,
       E2E_ID,
       UETR,
       SWIFT_MSG_TYP,
       CHARGE_BEARER,
       INTERMED_BIC,
       MCC,
       MERCHANT_NM,
       MERCHANT_CTRY,
       MERCHANT_ID,
       TERMINAL_ID,
       ATM_ID,
       CARD_TOKEN,
       POS_ENTRY_MODE,
       CARD_PRESENT_IND,
       BRANCH_SORT_CD,
       TELLER_ID,
       CASH_IND,
       CHEQUE_NR,
       DEVICE_ID,
       IP_ADDR,
       IP_CTRY,
       SESSION_ID,
       AUTH_METHOD,
       COP_RESULT,
       APP_FRAUD_IND,
       RETURN_REASON_CD,
       REVERSAL_IND,
       ORIG_TXN_REF,
       BAL_AFTER,
       TXN_STATUS,
       FEE_AMT,
       PURPOSE_CD,
       BATCH_ID,
       EXTRACT_DT
)
SELECT SUBSTRING (REC, 1, 1),
       SUBSTRING (REC, 2, 4),
       SUBSTRING (REC, 6, 9),
       SUBSTRING (REC, 15, 35),
       SUBSTRING (REC, 50, 4),
       SUBSTRING (REC, 54, 6),
       SUBSTRING (REC, 60, 8),
       SUBSTRING (REC, 68, 4),
       SUBSTRING (REC, 72, 3),
       SUBSTRING (REC, 75, 1),
       SUBSTRING (REC, 76, 16),
       SUBSTRING (REC, 92, 3),
       SUBSTRING (REC, 95, 16),
       SUBSTRING (REC, 111, 3),
       SUBSTRING (REC, 114, 8),
       SUBSTRING (REC, 122, 8),
       SUBSTRING (REC, 130, 14),
       SUBSTRING (REC, 144, 140),
       SUBSTRING (REC, 284, 140),
       SUBSTRING (REC, 424, 6),
       SUBSTRING (REC, 430, 8),
       SUBSTRING (REC, 438, 34),
       SUBSTRING (REC, 472, 11),
       SUBSTRING (REC, 483, 2),
       SUBSTRING (REC, 485, 2),
       SUBSTRING (REC, 487, 140),
       SUBSTRING (REC, 627, 140),
       SUBSTRING (REC, 767, 35),
       SUBSTRING (REC, 802, 35),
       SUBSTRING (REC, 837, 36),
       SUBSTRING (REC, 873, 3),
       SUBSTRING (REC, 876, 3),
       SUBSTRING (REC, 879, 11),
       SUBSTRING (REC, 890, 4),
       SUBSTRING (REC, 894, 40),
       SUBSTRING (REC, 934, 2),
       SUBSTRING (REC, 936, 15),
       SUBSTRING (REC, 951, 8),
       SUBSTRING (REC, 959, 8),
       SUBSTRING (REC, 967, 19),
       SUBSTRING (REC, 986, 2),
       SUBSTRING (REC, 988, 1),
       SUBSTRING (REC, 989, 6),
       SUBSTRING (REC, 995, 8),
       SUBSTRING (REC, 1003, 1),
       SUBSTRING (REC, 1004, 6),
       SUBSTRING (REC, 1010, 40),
       SUBSTRING (REC, 1050, 45),
       SUBSTRING (REC, 1095, 2),
       SUBSTRING (REC, 1097, 36),
       SUBSTRING (REC, 1133, 2),
       SUBSTRING (REC, 1135, 2),
       SUBSTRING (REC, 1137, 1),
       SUBSTRING (REC, 1138, 4),
       SUBSTRING (REC, 1142, 1),
       SUBSTRING (REC, 1143, 35),
       SUBSTRING (REC, 1178, 16),
       SUBSTRING (REC, 1194, 2),
       SUBSTRING (REC, 1196, 16),
       SUBSTRING (REC, 1212, 4),
       SUBSTRING (REC, 1216, 20),
       SUBSTRING (REC, 1236, 8)
FROM   VT_DLYTXN_FILE
WHERE  REC_LEN >= 1243
  AND  SUBSTRING (REC, 1, 1) = 'D'

-- COMMAND ----------

/**************************************************************************\
* DATA LOAD - HEADER AND TRAILER RECORDS                                   *
\**************************************************************************/
INSERT OVERWRITE DB_TRANS_IMPORTS.DLYTXN_CTRL_RAW
(
       RECTYPE,
       SUPPLIER_CD,
       FILE_ID,
       EXTRACT_DT,
       REC_CNT,
       DR_TOTAL,
       CR_TOTAL,
       CREATED_TMS
)
SELECT SUBSTRING (REC, 1, 1),
       SUBSTRING (REC, 2, 4),
       SUBSTRING (REC, 6, 20),
       SUBSTRING (REC, 26, 8),
       SUBSTRING (REC, 34, 10),
       SUBSTRING (REC, 44, 18),
       SUBSTRING (REC, 62, 18),
       SUBSTRING (REC, 80, 14)
FROM   VT_DLYTXN_FILE
WHERE  REC_LEN >= 1243
  AND  SUBSTRING (REC, 1, 1) IN ('H', 'T')

-- COMMAND ----------

SELECT COUNT(*)                                                      AS FILE_REC_CNT,
       COUNT_IF (REC_LEN < 1243)                                     AS REJECTED_CNT,
       COUNT_IF (REC_LEN >= 1243 AND SUBSTRING (REC, 1, 1) = 'D')    AS DETAIL_CNT,
       COUNT_IF (REC_LEN >= 1243 AND SUBSTRING (REC, 1, 1) IN ('H', 'T')) AS CONTROL_CNT
FROM   VT_DLYTXN_FILE
