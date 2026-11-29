-- Databricks notebook source
USE CATALOG IDENTIFIER(:catalog)

-- COMMAND ----------

/**************************************************************************\
* VERIFY THE REFSYS TIMESTAMP                                              *
* ------------------------------------------------------------------------ *
* Exactly one timestamp row must exist (written by kycref.35).             *
\**************************************************************************/

BEGIN
  DECLARE v_activity_cnt BIGINT;
  SET v_activity_cnt = (SELECT COUNT(*) FROM (
    SELECT COUNT(*)
    FROM   DB_TRANS_IMPORTS.AML_TMS_REFSYS
    HAVING COUNT(*) <> 1
  ));
  IF v_activity_cnt <> 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'kycref.40.REFSYS_ODS (BTEQ .quit 8): AML_TMS_REFSYS must hold exactly one timestamp row - run kycref.35 first';
  END IF;
END

-- COMMAND ----------

/**************************************************************************\
* COUNTRY RISK: RERUN PROTECTION (CTRY)                                    *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.CTRY
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (CTRY_2_CD) IN (SELECT CTRY_2_CD FROM DB_TRANS_IMPORTS.AML_CTRY)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.CTRY AS TGT
USING (SELECT SRC.CTRY_2_CD, TTS.TMS
       FROM (SELECT DISTINCT CTRY_2_CD FROM DB_TRANS_IMPORTS.AML_CTRY) AS SRC
       CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.CTRY_2_CD = SRC.CTRY_2_CD
AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* COUNTRY RISK: CLOSE CHANGED AND DELETED VERSIONS                         *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.CTRY AS TGT
USING (SELECT SRC.*, TTS.TMS
       FROM DB_TRANS_IMPORTS.AML_CTRY AS SRC
       CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON  TGT.CTRY_2_CD = SRC.CTRY_2_CD
AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND
       (   SRC.ACTION_CD = 'D'
        OR COALESCE(TGT.CTRY_3_CD, '~') <> COALESCE(SRC.CTRY_3_CD, '~')
        OR COALESCE(TGT.CTRY_NM, '~') <> COALESCE(SRC.CTRY_NM, '~')
        OR COALESCE(TGT.FATF_STATUS_CD, '~') <> COALESCE(SRC.FATF_STATUS_CD, '~')
        OR COALESCE(TGT.HMT_HIGH_RISK_IND, '~') <> COALESCE(SRC.HMT_HIGH_RISK_IND, '~')
        OR COALESCE(TGT.EU_HIGH_RISK_IND, '~') <> COALESCE(SRC.EU_HIGH_RISK_IND, '~')
        OR COALESCE(TGT.BASEL_AML_SCORE, -1) <> COALESCE(SRC.BASEL_AML_SCORE, -1)
        OR COALESCE(TGT.CPI_SCORE, -1) <> COALESCE(SRC.CPI_SCORE, -1)
        OR COALESCE(TGT.OFFSHORE_IND, '~') <> COALESCE(SRC.OFFSHORE_IND, '~')
        OR COALESCE(TGT.REGION_CD, '~') <> COALESCE(SRC.REGION_CD, '~')
        OR COALESCE(SRC.VALID_TO_DT, DATE '9999-12-31') < CAST(SRC.TMS AS DATE)
        OR COALESCE(TGT.CTRY_RISK_CD, '~') <> CASE WHEN SRC.FATF_STATUS_CD IN ('BL', 'GL')
                                                    OR SRC.HMT_HIGH_RISK_IND = 'Y'
                                                    OR SRC.EU_HIGH_RISK_IND = 'Y'
                                                    OR SRC.BASEL_AML_SCORE >= 6.50 THEN 'H'
                                                WHEN SRC.OFFSHORE_IND = 'Y'
                                                    OR SRC.BASEL_AML_SCORE >= 5.00 THEN 'M'
                                                ELSE 'L' END)
THEN UPDATE SET
    END_DT = CAST(SRC.TMS AS DATE) - 1,
    CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN CTRY'
    FROM DB_ODS.CTRY
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* COUNTRY RISK: INSERT NEW VERSIONS                                        *
\**************************************************************************/

INSERT INTO DB_ODS.CTRY
(
       CTRY_2_CD,
       START_DT,
       END_DT,
       CTRY_3_CD,
       CTRY_NM,
       FATF_STATUS_CD,
       HMT_HIGH_RISK_IND,
       EU_HIGH_RISK_IND,
       BASEL_AML_SCORE,
       CPI_SCORE,
       OFFSHORE_IND,
       REGION_CD,
       CTRY_RISK_CD,
       CO_UPD_TMS
)
SELECT SRC.CTRY_2_CD,
       CAST(TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.CTRY_3_CD,
       SRC.CTRY_NM,
       SRC.FATF_STATUS_CD,
       SRC.HMT_HIGH_RISK_IND,
       SRC.EU_HIGH_RISK_IND,
       SRC.BASEL_AML_SCORE,
       SRC.CPI_SCORE,
       SRC.OFFSHORE_IND,
       SRC.REGION_CD,
       CASE WHEN SRC.FATF_STATUS_CD IN ('BL', 'GL')
                OR SRC.HMT_HIGH_RISK_IND = 'Y'
                OR SRC.EU_HIGH_RISK_IND  = 'Y'
                OR SRC.BASEL_AML_SCORE  >= 6.50
            THEN 'H'
            WHEN SRC.OFFSHORE_IND = 'Y'
                OR SRC.BASEL_AML_SCORE  >= 5.00
            THEN 'M'
            ELSE 'L'
       END,
       CAST(TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_CTRY AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND COALESCE(SRC.VALID_TO_DT, DATE '9999-12-31') >= CAST(TTS.TMS AS DATE)
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.CTRY   CUR
        WHERE  CUR.CTRY_2_CD = SRC.CTRY_2_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata COLLECT STATISTICS calls; Delta maintains table statistics automatically.

/**************************************************************************\
* CURRENCY: RERUN PROTECTION (CCY)                                         *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.CCY
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (CCY_CD) IN (SELECT CCY_CD FROM DB_TRANS_IMPORTS.AML_CCY)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.CCY AS TGT
USING (SELECT SRC.CCY_CD, TTS.TMS FROM (SELECT DISTINCT CCY_CD FROM DB_TRANS_IMPORTS.AML_CCY) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.CCY_CD = SRC.CCY_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* CURRENCY: CLOSE CHANGED AND DELETED VERSIONS                             *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.CCY AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_CCY AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.CCY_CD = SRC.CCY_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.CCY_NM, '~') <> COALESCE (SRC.CCY_NM, '~')
        OR COALESCE (TGT.MINOR_UNIT_CNT, -1) <> COALESCE (SRC.MINOR_UNIT_CNT, -1)
        OR COALESCE (TGT.CCY_NUM_CD, '~') <> COALESCE (SRC.CCY_NUM_CD, '~')
        OR COALESCE(TGT.ACTIVE_IND, '~') <> COALESCE(SRC.ACTIVE_IND, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN CCY' FROM DB_ODS.CCY
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* CURRENCY: INSERT NEW VERSIONS                                            *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.CCY
(
       CCY_CD,
       START_DT,
       END_DT,
       CCY_NM,
       MINOR_UNIT_CNT,
       CCY_NUM_CD,
       ACTIVE_IND,
       CO_UPD_TMS
)
SELECT SRC.CCY_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.CCY_NM,
       SRC.MINOR_UNIT_CNT,
       SRC.CCY_NUM_CD,
       SRC.ACTIVE_IND,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_CCY AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.CCY   CUR
        WHERE  CUR.CCY_CD = SRC.CCY_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* MERCHANT CATEGORY CODE: RERUN PROTECTION (MCC)                           *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.MCC
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (MCC_CD) IN (SELECT MCC_CD FROM DB_TRANS_IMPORTS.AML_MCC)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.MCC AS TGT
USING (SELECT SRC.MCC_CD, TTS.TMS FROM (SELECT DISTINCT MCC_CD FROM DB_TRANS_IMPORTS.AML_MCC) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.MCC_CD = SRC.MCC_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* MERCHANT CATEGORY CODE: CLOSE CHANGED AND DELETED VERSIONS               *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.MCC AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_MCC AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.MCC_CD = SRC.MCC_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.MCC_DESC, '~') <> COALESCE (SRC.MCC_DESC, '~')
        OR COALESCE (TGT.MCC_RISK_CD, '~') <> COALESCE (SRC.MCC_RISK_CD, '~')
        OR COALESCE (TGT.CASH_LIKE_IND, '~') <> COALESCE (SRC.CASH_LIKE_IND, '~')
        OR COALESCE (TGT.GAMBLING_IND, '~') <> COALESCE (SRC.GAMBLING_IND, '~')
        OR COALESCE(TGT.CRYPTO_IND, '~') <> COALESCE(SRC.CRYPTO_IND, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN MCC' FROM DB_ODS.MCC
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* MERCHANT CATEGORY CODE: INSERT NEW VERSIONS                              *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.MCC
(
       MCC_CD,
       START_DT,
       END_DT,
       MCC_DESC,
       MCC_RISK_CD,
       CASH_LIKE_IND,
       GAMBLING_IND,
       CRYPTO_IND,
       CO_UPD_TMS
)
SELECT SRC.MCC_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.MCC_DESC,
       SRC.MCC_RISK_CD,
       SRC.CASH_LIKE_IND,
       SRC.GAMBLING_IND,
       SRC.CRYPTO_IND,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_MCC AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.MCC   CUR
        WHERE  CUR.MCC_CD = SRC.MCC_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* SORT CODE DIRECTORY: RERUN PROTECTION (SORT_CD_DIR)                      *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.SORT_CD_DIR
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (SORT_CD) IN (SELECT SORT_CD FROM DB_TRANS_IMPORTS.AML_SORT)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.SORT_CD_DIR AS TGT
USING (SELECT SRC.SORT_CD, TTS.TMS FROM (SELECT DISTINCT SORT_CD FROM DB_TRANS_IMPORTS.AML_SORT) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.SORT_CD = SRC.SORT_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* SORT CODE DIRECTORY: CLOSE CHANGED AND DELETED VERSIONS                  *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.SORT_CD_DIR AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_SORT AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.SORT_CD = SRC.SORT_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.BANK_NM, '~') <> COALESCE (SRC.BANK_NM, '~')
        OR COALESCE (TGT.BRANCH_NM, '~') <> COALESCE (SRC.BRANCH_NM, '~')
        OR COALESCE (TGT.BIC_CD, '~') <> COALESCE (SRC.BIC_CD, '~')
        OR COALESCE (TGT.FPS_IND, '~') <> COALESCE (SRC.FPS_IND, '~')
        OR COALESCE (TGT.CHAPS_IND, '~') <> COALESCE (SRC.CHAPS_IND, '~')
        OR COALESCE (TGT.BACS_IND, '~') <> COALESCE (SRC.BACS_IND, '~')
        OR COALESCE (TGT.CLOSED_IND, '~') <> COALESCE (SRC.CLOSED_IND, '~')
        OR COALESCE(TGT.POSTCODE, '~') <> COALESCE(SRC.POSTCODE, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN SORT_CD_DIR' FROM DB_ODS.SORT_CD_DIR
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* SORT CODE DIRECTORY: INSERT NEW VERSIONS                                 *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.SORT_CD_DIR
(
       SORT_CD,
       START_DT,
       END_DT,
       BANK_NM,
       BRANCH_NM,
       BIC_CD,
       FPS_IND,
       CHAPS_IND,
       BACS_IND,
       CLOSED_IND,
       POSTCODE,
       CO_UPD_TMS
)
SELECT SRC.SORT_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.BANK_NM,
       SRC.BRANCH_NM,
       SRC.BIC_CD,
       SRC.FPS_IND,
       SRC.CHAPS_IND,
       SRC.BACS_IND,
       SRC.CLOSED_IND,
       SRC.POSTCODE,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_SORT AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.SORT_CD_DIR   CUR
        WHERE  CUR.SORT_CD = SRC.SORT_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* TRANSACTION TYPE: RERUN PROTECTION (TXN_TYP)                             *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.TXN_TYP
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (TXN_TYP_CD) IN (SELECT TXN_TYP_CD FROM DB_TRANS_IMPORTS.AML_TXTP)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.TXN_TYP AS TGT
USING (SELECT SRC.TXN_TYP_CD, TTS.TMS FROM (SELECT DISTINCT TXN_TYP_CD FROM DB_TRANS_IMPORTS.AML_TXTP) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.TXN_TYP_CD = SRC.TXN_TYP_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* TRANSACTION TYPE: CLOSE CHANGED AND DELETED VERSIONS                     *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.TXN_TYP AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_TXTP AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.TXN_TYP_CD = SRC.TXN_TYP_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.TXN_TYP_DESC, '~') <> COALESCE (SRC.TXN_TYP_DESC, '~')
        OR COALESCE (TGT.PAY_SCHEME_CD, '~') <> COALESCE (SRC.PAY_SCHEME_CD, '~')
        OR COALESCE (TGT.DIRECTION_CD, '~') <> COALESCE (SRC.DIRECTION_CD, '~')
        OR COALESCE (TGT.CASH_IND, '~') <> COALESCE (SRC.CASH_IND, '~')
        OR COALESCE(TGT.XBORDER_IND, '~') <> COALESCE(SRC.XBORDER_IND, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN TXN_TYP' FROM DB_ODS.TXN_TYP
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* TRANSACTION TYPE: INSERT NEW VERSIONS                                    *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.TXN_TYP
(
       TXN_TYP_CD,
       START_DT,
       END_DT,
       TXN_TYP_DESC,
       PAY_SCHEME_CD,
       DIRECTION_CD,
       CASH_IND,
       XBORDER_IND,
       CO_UPD_TMS
)
SELECT SRC.TXN_TYP_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.TXN_TYP_DESC,
       SRC.PAY_SCHEME_CD,
       SRC.DIRECTION_CD,
       SRC.CASH_IND,
       SRC.XBORDER_IND,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_TXTP AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.TXN_TYP   CUR
        WHERE  CUR.TXN_TYP_CD = SRC.TXN_TYP_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* CHANNEL: RERUN PROTECTION (CHNL)                                         *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.CHNL
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (CHNL_CD) IN (SELECT CHNL_CD FROM DB_TRANS_IMPORTS.AML_CHNL)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.CHNL AS TGT
USING (SELECT SRC.CHNL_CD, TTS.TMS FROM (SELECT DISTINCT CHNL_CD FROM DB_TRANS_IMPORTS.AML_CHNL) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.CHNL_CD = SRC.CHNL_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* CHANNEL: CLOSE CHANGED AND DELETED VERSIONS                              *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.CHNL AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_CHNL AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.CHNL_CD = SRC.CHNL_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.CHNL_DESC, '~') <> COALESCE (SRC.CHNL_DESC, '~')
        OR COALESCE(TGT.DIGITAL_IND, '~') <> COALESCE(SRC.DIGITAL_IND, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN CHNL' FROM DB_ODS.CHNL
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* CHANNEL: INSERT NEW VERSIONS                                             *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.CHNL
(
       CHNL_CD,
       START_DT,
       END_DT,
       CHNL_DESC,
       DIGITAL_IND,
       CO_UPD_TMS
)
SELECT SRC.CHNL_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.CHNL_DESC,
       SRC.DIGITAL_IND,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_CHNL AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.CHNL   CUR
        WHERE  CUR.CHNL_CD = SRC.CHNL_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* PRODUCT: RERUN PROTECTION (PRDT)                                         *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.PRDT
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (PRDT_CD) IN (SELECT PRDT_CD FROM DB_TRANS_IMPORTS.AML_PRDT)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.PRDT AS TGT
USING (SELECT SRC.PRDT_CD, TTS.TMS FROM (SELECT DISTINCT PRDT_CD FROM DB_TRANS_IMPORTS.AML_PRDT) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.PRDT_CD = SRC.PRDT_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* PRODUCT: CLOSE CHANGED AND DELETED VERSIONS                              *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.PRDT AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_PRDT AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.PRDT_CD = SRC.PRDT_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.PRDT_DESC, '~') <> COALESCE (SRC.PRDT_DESC, '~')
        OR COALESCE (TGT.PRDT_FAMILY_CD, '~') <> COALESCE (SRC.PRDT_FAMILY_CD, '~')
        OR COALESCE (TGT.SEGMENT_CD, '~') <> COALESCE (SRC.SEGMENT_CD, '~')
        OR COALESCE(TGT.PRDT_RISK_CD, '~') <> COALESCE(SRC.PRDT_RISK_CD, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN PRDT' FROM DB_ODS.PRDT
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* PRODUCT: INSERT NEW VERSIONS                                             *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.PRDT
(
       PRDT_CD,
       START_DT,
       END_DT,
       PRDT_DESC,
       PRDT_FAMILY_CD,
       SEGMENT_CD,
       PRDT_RISK_CD,
       CO_UPD_TMS
)
SELECT SRC.PRDT_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.PRDT_DESC,
       SRC.PRDT_FAMILY_CD,
       SRC.SEGMENT_CD,
       SRC.PRDT_RISK_CD,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_PRDT AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.PRDT   CUR
        WHERE  CUR.PRDT_CD = SRC.PRDT_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* OCCUPATION / INDUSTRY: RERUN PROTECTION (SIC_OCCP)                       *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

DELETE FROM DB_ODS.SIC_OCCP
WHERE  START_DT = (SELECT CAST (TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND    (SIC_CD) IN (SELECT SIC_CD FROM DB_TRANS_IMPORTS.AML_OCCP)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.SIC_OCCP AS TGT
USING (SELECT SRC.SIC_CD, TTS.TMS FROM (SELECT DISTINCT SIC_CD FROM DB_TRANS_IMPORTS.AML_OCCP) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.SIC_CD = SRC.SIC_CD AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* OCCUPATION / INDUSTRY: CLOSE CHANGED AND DELETED VERSIONS                *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.SIC_OCCP AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_OCCP AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.SIC_CD = SRC.SIC_CD AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.SIC_DESC, '~') <> COALESCE (SRC.SIC_DESC, '~')
        OR COALESCE (TGT.SIC_RISK_CD, '~') <> COALESCE (SRC.SIC_RISK_CD, '~')
        OR COALESCE(TGT.CASH_INTENSIVE_IND, '~') <> COALESCE(SRC.CASH_INTENSIVE_IND, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN SIC_OCCP' FROM DB_ODS.SIC_OCCP
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* OCCUPATION / INDUSTRY: INSERT NEW VERSIONS                               *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.SIC_OCCP
(
       SIC_CD,
       START_DT,
       END_DT,
       SIC_DESC,
       SIC_RISK_CD,
       CASH_INTENSIVE_IND,
       CO_UPD_TMS
)
SELECT SRC.SIC_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.SIC_DESC,
       SRC.SIC_RISK_CD,
       SRC.CASH_INTENSIVE_IND,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_OCCP AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.SIC_OCCP   CUR
        WHERE  CUR.SIC_CD = SRC.SIC_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* TRANSACTION MONITORING RULE PARAMETERS: RERUN PROTECTION (TM_RULE_PARAM) *
* ------------------------------------------------------------------------ *
* Versions opened by an earlier run of today are removed and the version   *
* they superseded is re-opened, so that the step can be re-executed.       *
\**************************************************************************/

-- Converted multi-column IN to correlated EXISTS for Databricks SQL.
DELETE FROM DB_ODS.TM_RULE_PARAM AS TGT
WHERE TGT.START_DT = (SELECT CAST(TMS AS DATE) FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)
AND EXISTS (
    SELECT 1 FROM DB_TRANS_IMPORTS.AML_RULE AS SRC
    WHERE SRC.RULE_CD = TGT.RULE_CD
      AND SRC.SEGMENT_CD = TGT.SEGMENT_CD
)

-- COMMAND ----------

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.TM_RULE_PARAM AS TGT
USING (SELECT SRC.RULE_CD, SRC.SEGMENT_CD, TTS.TMS FROM (SELECT DISTINCT RULE_CD, SEGMENT_CD FROM DB_TRANS_IMPORTS.AML_RULE) AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.RULE_CD = SRC.RULE_CD
AND TGT.SEGMENT_CD = SRC.SEGMENT_CD
AND TGT.END_DT = CAST(SRC.TMS AS DATE) - 1
WHEN MATCHED THEN UPDATE SET END_DT = DATE '9999-12-31'

-- COMMAND ----------

/**************************************************************************\
* TRANSACTION MONITORING RULE PARAMETERS: CLOSE CHANGED AND DELETED VERSIONS *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Delta MERGE.
MERGE INTO DB_ODS.TM_RULE_PARAM AS TGT
USING (SELECT SRC.*, TTS.TMS FROM DB_TRANS_IMPORTS.AML_RULE AS SRC CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS) AS SRC
ON TGT.RULE_CD = SRC.RULE_CD
AND TGT.SEGMENT_CD = SRC.SEGMENT_CD
AND TGT.END_DT = DATE '9999-12-31'
WHEN MATCHED AND (   SRC.ACTION_CD = 'D'
        OR COALESCE (TGT.AMT_THRESHOLD, -1) <> COALESCE (SRC.AMT_THRESHOLD, -1)
        OR COALESCE (TGT.CNT_THRESHOLD, -1) <> COALESCE (SRC.CNT_THRESHOLD, -1)
        OR COALESCE (TGT.LOOKBACK_DAYS, -1) <> COALESCE (SRC.LOOKBACK_DAYS, -1)
        OR COALESCE (TGT.PCT_THRESHOLD, -1) <> COALESCE (SRC.PCT_THRESHOLD, -1)
        OR COALESCE (TGT.SCORE_WEIGHT, -1) <> COALESCE (SRC.SCORE_WEIGHT, -1)
        OR COALESCE (TGT.ACTIVE_IND, '~') <> COALESCE (SRC.ACTIVE_IND, '~')
        OR COALESCE(TGT.RULE_DESC, '~') <> COALESCE(SRC.RULE_DESC, '~')
       ) THEN UPDATE SET END_DT = CAST(SRC.TMS AS DATE) - 1,
                         CO_UPD_TMS = CAST(SRC.TMS AS TIMESTAMP_NTZ)

-- COMMAND ----------

-- Preserved the close-count report as a standalone query; Workflows must apply the former ACTIVITYCOUNT branch.
    SELECT 'CLOSED ' || TRIM(CAST(COUNT(*) AS STRING)) || ' VERSIONS IN TM_RULE_PARAM' FROM DB_ODS.TM_RULE_PARAM
    WHERE END_DT = (SELECT CAST(TMS AS DATE) - 1 FROM DB_TRANS_IMPORTS.AML_TMS_REFSYS)

-- COMMAND ----------

/**************************************************************************\
* TRANSACTION MONITORING RULE PARAMETERS: INSERT NEW VERSIONS              *
\**************************************************************************/

-- Bound the timestamp relation explicitly for Databricks SQL.
INSERT INTO DB_ODS.TM_RULE_PARAM
(
       RULE_CD,
       SEGMENT_CD,
       START_DT,
       END_DT,
       AMT_THRESHOLD,
       CNT_THRESHOLD,
       LOOKBACK_DAYS,
       PCT_THRESHOLD,
       SCORE_WEIGHT,
       ACTIVE_IND,
       RULE_DESC,
       CO_UPD_TMS
)
SELECT SRC.RULE_CD,
       SRC.SEGMENT_CD,
       CAST (TTS.TMS AS DATE),
       DATE '9999-12-31',
       SRC.AMT_THRESHOLD,
       SRC.CNT_THRESHOLD,
       SRC.LOOKBACK_DAYS,
       SRC.PCT_THRESHOLD,
       SRC.SCORE_WEIGHT,
       SRC.ACTIVE_IND,
       SRC.RULE_DESC,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM DB_TRANS_IMPORTS.AML_RULE AS SRC
CROSS JOIN DB_TRANS_IMPORTS.AML_TMS_REFSYS AS TTS
WHERE SRC.ACTION_CD <> 'D'
AND    NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.TM_RULE_PARAM   CUR
        WHERE  CUR.RULE_CD = SRC.RULE_CD
        AND    CUR.SEGMENT_CD = SRC.SEGMENT_CD
        AND    CUR.END_DT = DATE '9999-12-31'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* FX RATES: APPLY THE DELIVERED RATES                                      *
* ------------------------------------------------------------------------ *
* FX rates are not versioned - one rate per currency, date and rate type.  *
* Corrections overwrite the previously delivered rate.                     *
\**************************************************************************/

MERGE INTO DB_ODS.FX_RATE   TGT
USING
(
       SELECT FXR.CCY_CD,
              FXR.RATE_DT,
              FXR.RATE_TYP_CD,
              FXR.GBP_RATE,
              CAST (TTS.TMS AS TIMESTAMP_NTZ)   AS LOAD_TMS
       FROM   DB_TRANS_IMPORTS.AML_FXRT   FXR
              CROSS JOIN
              DB_TRANS_IMPORTS.AML_TMS_REFSYS   TTS
       WHERE  FXR.ACTION_CD <> 'D'
       AND    FXR.GBP_RATE   > 0
)   SRC
   ON  TGT.CCY_CD      = SRC.CCY_CD
   AND TGT.RATE_DT     = SRC.RATE_DT
   AND TGT.RATE_TYP_CD = SRC.RATE_TYP_CD
WHEN MATCHED THEN UPDATE
SET    GBP_RATE   = SRC.GBP_RATE,
       CO_UPD_TMS = SRC.LOAD_TMS
WHEN NOT MATCHED THEN INSERT
(
       CCY_CD,
       RATE_DT,
       RATE_TYP_CD,
       GBP_RATE,
       CO_UPD_TMS
)
VALUES
(
       SRC.CCY_CD,
       SRC.RATE_DT,
       SRC.RATE_TYP_CD,
       SRC.GBP_RATE,
       SRC.LOAD_TMS
)

-- COMMAND ----------

/**************************************************************************\
* FX RATES: REMOVE WITHDRAWN RATES                                         *
\**************************************************************************/

-- Converted multi-column IN to correlated EXISTS for Databricks SQL.
DELETE FROM DB_ODS.FX_RATE AS TGT
WHERE EXISTS (
    SELECT 1
    FROM DB_TRANS_IMPORTS.AML_FXRT AS SRC
    WHERE SRC.ACTION_CD = 'D'
      AND SRC.CCY_CD = TGT.CCY_CD
      AND SRC.RATE_DT = TGT.RATE_DT
      AND SRC.RATE_TYP_CD = TGT.RATE_TYP_CD
)

-- COMMAND ----------

/**************************************************************************\
* FX RATES: GBP BASE RATE                                                  *
* ------------------------------------------------------------------------ *
* GBP is the reporting currency and is never delivered by REFSYS.          *
\**************************************************************************/

INSERT INTO DB_ODS.FX_RATE
(
       CCY_CD,
       RATE_DT,
       RATE_TYP_CD,
       GBP_RATE,
       CO_UPD_TMS
)
SELECT 'GBP',
       CAST (TTS.TMS AS DATE),
       'SP',
       1.00000000,
       CAST (TTS.TMS AS TIMESTAMP_NTZ)
FROM   DB_TRANS_IMPORTS.AML_TMS_REFSYS   TTS
WHERE  NOT EXISTS
       (SELECT 1
        FROM   DB_ODS.FX_RATE   FXR
        WHERE  FXR.CCY_CD      = 'GBP'
        AND    FXR.RATE_DT     = CAST (TTS.TMS AS DATE)
        AND    FXR.RATE_TYP_CD = 'SP'
       )

-- COMMAND ----------

-- Dropped routine Teradata statistics maintenance for Delta.

/**************************************************************************\
* FX RATES: PURGE RATES OLDER THAN SEVEN YEARS                             *
* ------------------------------------------------------------------------ *
* Retention aligned to the Money Laundering Regulations 2017 record keeping *
* requirement (5 years) plus two years contingency.                        *
\**************************************************************************/

DELETE FROM DB_ODS.FX_RATE
WHERE  RATE_DT < ADD_MONTHS (CURRENT_DATE, -84)

-- COMMAND ----------

/**************************************************************************\
* RULE PARAMETERS: ENSURE A DEFAULT SEGMENT EXISTS FOR EVERY RULE          *
* ------------------------------------------------------------------------ *
* The rule engine (amlmon.20) falls back to segment ALL when no segment    *
* specific threshold exists. Log rules without an ALL row.                 *
\**************************************************************************/

SELECT RULE_CD
FROM   DB_ODS.TM_RULE_PARAM
WHERE  END_DT = DATE '9999-12-31'
GROUP  BY RULE_CD
HAVING SUM (CASE WHEN SEGMENT_CD = 'ALL' THEN 1 ELSE 0 END) = 0
