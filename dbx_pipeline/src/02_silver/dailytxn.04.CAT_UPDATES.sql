-- Databricks notebook source
USE CATALOG IDENTIFIER(:catalog)

-- COMMAND ----------


/**************************************************************************\
* COLLECT STATISTICS ON THE CATEGORY TABLES                                *
\**************************************************************************/

-- Converted from Teradata COLLECT STATISTICS INDEX commands; omitted because Delta has no indexes and maintains table-level statistics automatically.

/**************************************************************************\
* ADD NEW TRANSACTION TYPE CODES TO TXN_TYP_CAT                            *
* ------------------------------------------------------------------------ *
* Codes which are delivered in the daily extract but are not yet known     *
* in the category table are added with a default description and the       *
* AUTO_ADDED_IND set, so that reference data management can complete them. *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive code matching and grouping.
INSERT INTO DB_ODS.TXN_TYP_CAT
(
       CD,
       CD_DESC,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT dtl.TXN_TYP_CD,
       'UNKNOWN - AUTO ADDED',
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       DB_TRANS_IMPORTS.DLYTXN_LOAD       dtl

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS   tms

       LEFT OUTER JOIN
       DB_ODS.TXN_TYP_CAT                 cat
          ON  RTRIM(cat.CD) = RTRIM(dtl.TXN_TYP_CD)
WHERE
       cat.CD IS NULL
AND    dtl.TXN_TYP_CD IS NOT NULL
AND    TRIM (dtl.TXN_TYP_CD) <> ''
GROUP  BY dtl.TXN_TYP_CD

-- COMMAND ----------


/**************************************************************************\
* ADD NEW CHANNEL CODES TO CHNL_CAT                                        *
* ------------------------------------------------------------------------ *
* Codes which are delivered in the daily extract but are not yet known     *
* in the category table are added with a default description and the       *
* AUTO_ADDED_IND set, so that reference data management can complete them. *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive code matching and grouping.
INSERT INTO DB_ODS.CHNL_CAT
(
       CD,
       CD_DESC,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT dtl.CHNL_CD,
       'UNKNOWN - AUTO ADDED',
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       DB_TRANS_IMPORTS.DLYTXN_LOAD       dtl

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS   tms

       LEFT OUTER JOIN
       DB_ODS.CHNL_CAT                    cat
          ON  RTRIM(cat.CD) = RTRIM(dtl.CHNL_CD)
WHERE
       cat.CD IS NULL
AND    dtl.CHNL_CD IS NOT NULL
AND    TRIM (dtl.CHNL_CD) <> ''
GROUP  BY dtl.CHNL_CD

-- COMMAND ----------


/**************************************************************************\
* ADD NEW TRANSACTION STATUS CODES TO TXN_STATUS_CAT                       *
* ------------------------------------------------------------------------ *
* Codes which are delivered in the daily extract but are not yet known     *
* in the category table are added with a default description and the       *
* AUTO_ADDED_IND set, so that reference data management can complete them. *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive code matching and grouping.
INSERT INTO DB_ODS.TXN_STATUS_CAT
(
       CD,
       CD_DESC,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT dtl.TXN_STATUS,
       'UNKNOWN - AUTO ADDED',
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       DB_TRANS_IMPORTS.DLYTXN_LOAD       dtl

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS   tms

       LEFT OUTER JOIN
       DB_ODS.TXN_STATUS_CAT              cat
          ON  RTRIM(cat.CD) = RTRIM(dtl.TXN_STATUS)
WHERE
       cat.CD IS NULL
AND    dtl.TXN_STATUS IS NOT NULL
AND    TRIM (dtl.TXN_STATUS) <> ''
GROUP  BY dtl.TXN_STATUS

-- COMMAND ----------


/**************************************************************************\
* ADD NEW PAYMENT PURPOSE CODES TO PURPOSE_CAT                             *
* ------------------------------------------------------------------------ *
* Codes which are delivered in the daily extract but are not yet known     *
* in the category table are added with a default description and the       *
* AUTO_ADDED_IND set, so that reference data management can complete them. *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive code matching and grouping.
INSERT INTO DB_ODS.PURPOSE_CAT
(
       CD,
       CD_DESC,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT dtl.PURPOSE_CD,
       'UNKNOWN - AUTO ADDED',
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       DB_TRANS_IMPORTS.DLYTXN_LOAD       dtl

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS   tms

       LEFT OUTER JOIN
       DB_ODS.PURPOSE_CAT                 cat
          ON  RTRIM(cat.CD) = RTRIM(dtl.PURPOSE_CD)
WHERE
       cat.CD IS NULL
AND    dtl.PURPOSE_CD IS NOT NULL
AND    TRIM (dtl.PURPOSE_CD) <> ''
GROUP  BY dtl.PURPOSE_CD

-- COMMAND ----------


/**************************************************************************\
* ADD NEW AUTHENTICATION METHOD CODES TO AUTH_METHOD_CAT                   *
* ------------------------------------------------------------------------ *
* Codes which are delivered in the daily extract but are not yet known     *
* in the category table are added with a default description and the       *
* AUTO_ADDED_IND set, so that reference data management can complete them. *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive code matching and grouping.
INSERT INTO DB_ODS.AUTH_METHOD_CAT
(
       CD,
       CD_DESC,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT dtl.AUTH_METHOD,
       'UNKNOWN - AUTO ADDED',
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       DB_TRANS_IMPORTS.DLYTXN_LOAD       dtl

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS   tms

       LEFT OUTER JOIN
       DB_ODS.AUTH_METHOD_CAT             cat
          ON  RTRIM(cat.CD) = RTRIM(dtl.AUTH_METHOD)
WHERE
       cat.CD IS NULL
AND    dtl.AUTH_METHOD IS NOT NULL
AND    TRIM (dtl.AUTH_METHOD) <> ''
GROUP  BY dtl.AUTH_METHOD

-- COMMAND ----------


/**************************************************************************\
* ADD NEW BANK IDENTIFIER CODES TO BIC_DIRECTORY                           *
* ------------------------------------------------------------------------ *
* BICs of the counterparty bank and of any intermediary bank are added.    *
* Only syntactically valid 8 or 11 character BICs are taken. 8 character   *
* BICs are padded with XXX to the primary office BIC. The country is taken *
* from positions 5-6 of the BIC.                                           *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive BIC matching and grouping.
INSERT INTO DB_REFERENCE.BIC_DIRECTORY
(
       BIC_CD,
       BANK_NM,
       CTRY_2_CD,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT new_bic.BIC_CD,
       'UNKNOWN - AUTO ADDED',
       SUBSTR (new_bic.BIC_CD, 5, 2),
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       (SELECT CASE WHEN CHARACTER_LENGTH (TRIM (CPTY_BIC)) = 8
                    THEN TRIM (CPTY_BIC) || 'XXX'
                    ELSE TRIM (CPTY_BIC)
               END                          AS BIC_CD
        FROM   DB_TRANS_IMPORTS.DLYTXN_LOAD
        WHERE  CHARACTER_LENGTH (TRIM (CPTY_BIC)) IN (8, 11)

        UNION

        SELECT CASE WHEN CHARACTER_LENGTH (TRIM (INTERMED_BIC)) = 8
                    THEN TRIM (INTERMED_BIC) || 'XXX'
                    ELSE TRIM (INTERMED_BIC)
               END
        FROM   DB_TRANS_IMPORTS.DLYTXN_LOAD
        WHERE  CHARACTER_LENGTH (TRIM (INTERMED_BIC)) IN (8, 11)
       )                                          new_bic

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS  tms

       LEFT OUTER JOIN
       DB_REFERENCE.BIC_DIRECTORY        bic
          ON  RTRIM(bic.BIC_CD) = RTRIM(new_bic.BIC_CD)
WHERE
       bic.BIC_CD IS NULL
AND    SUBSTR (new_bic.BIC_CD, 5, 2) BETWEEN 'AA' AND 'ZZ'
GROUP  BY new_bic.BIC_CD

-- COMMAND ----------


/**************************************************************************\
* NORMALISE 8 CHARACTER BICS IN THE LOAD TABLE                             *
\**************************************************************************/

-- Converted the Teradata database reference to a Unity Catalog catalog.schema.object name.
UPDATE DB_TRANS_IMPORTS.DLYTXN_LOAD
SET
       CPTY_BIC = TRIM (CPTY_BIC) || 'XXX'
WHERE
       CHARACTER_LENGTH (TRIM (CPTY_BIC)) = 8

-- COMMAND ----------


-- Converted the Teradata database reference to a Unity Catalog catalog.schema.object name.
UPDATE DB_TRANS_IMPORTS.DLYTXN_LOAD
SET
       INTERMED_BIC = TRIM (INTERMED_BIC) || 'XXX'
WHERE
       CHARACTER_LENGTH (TRIM (INTERMED_BIC)) = 8

-- COMMAND ----------


/**************************************************************************\
* ADD NEW RETURN REASON CODES                                              *
* ------------------------------------------------------------------------ *
* Returned / rejected payments (BACS ARUCS / ADDACS, FPS returns, SWIFT    *
* returns) carry a reason code. New codes are added to the reference.      *
\**************************************************************************/

-- Converted Teradata database references to Unity Catalog catalog.schema.object names and preserved trailing-space-insensitive reason-code matching and grouping.
INSERT INTO DB_REFERENCE.RETURN_REASON
(
       RETURN_REASON_CD,
       RETURN_REASON_DESC,
       AUTO_ADDED_IND,
       CO_UPD_TMS
)
SELECT dtl.RETURN_REASON_CD,
       'UNKNOWN - AUTO ADDED',
       'Y',
       MAX (tms.LOAD_TMS)
FROM
       DB_TRANS_IMPORTS.DLYTXN_LOAD       dtl

       CROSS JOIN
       DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS   tms

       LEFT OUTER JOIN
       DB_REFERENCE.RETURN_REASON         rsn
          ON  RTRIM(rsn.RETURN_REASON_CD) = RTRIM(dtl.RETURN_REASON_CD)
WHERE
       rsn.RETURN_REASON_CD IS NULL
AND    TRIM (dtl.RETURN_REASON_CD) <> ''
GROUP  BY dtl.RETURN_REASON_CD

-- COMMAND ----------


/**************************************************************************\
* REFRESH DESCRIPTIONS OF AUTO ADDED TRANSACTION TYPES                     *
* ------------------------------------------------------------------------ *
* Once reference data management has completed a transaction type in       *
* REFSYS (DB_ODS.TXN_TYP), the auto-added category entry is updated.       *
\**************************************************************************/

-- Converted Teradata UPDATE FROM to Databricks MERGE, retained native QUALIFY, and preserved trailing-space-insensitive code comparisons and partitioning.
MERGE INTO DB_ODS.TXN_TYP_CAT AS cat
USING (
       SELECT typ.TXN_TYP_CD,
              typ.TXN_TYP_DESC,
              tms.LOAD_TMS
       FROM   (
              SELECT TXN_TYP_CD AS TXN_TYP_CD,
                     TXN_TYP_DESC
              FROM   DB_ODS.TXN_TYP
              WHERE  START_DT <= CURRENT_DATE
              AND    END_DT   >  CURRENT_DATE
              QUALIFY SUM (1) OVER (
                          PARTITION BY TXN_TYP_CD
                          ORDER BY START_DT DESC
                          ROWS UNBOUNDED PRECEDING
                      ) = 1
              ) AS typ
       CROSS JOIN DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS AS tms
      ) AS src
ON RTRIM(cat.CD) = RTRIM(src.TXN_TYP_CD)
WHEN MATCHED AND RTRIM(cat.AUTO_ADDED_IND) = 'Y' THEN
UPDATE SET
       cat.CD_DESC        = src.TXN_TYP_DESC,
       cat.AUTO_ADDED_IND = 'N',
       cat.CO_UPD_TMS     = src.LOAD_TMS

-- COMMAND ----------


-- Converted Teradata UPDATE FROM to Databricks MERGE, retained native QUALIFY, and preserved trailing-space-insensitive code comparisons and partitioning.
MERGE INTO DB_ODS.CHNL_CAT AS cat
USING (
       SELECT chn.CHNL_CD,
              chn.CHNL_DESC,
              tms.LOAD_TMS
       FROM   (
              SELECT CHNL_CD AS CHNL_CD,
                     CHNL_DESC
              FROM   DB_ODS.CHNL
              WHERE  START_DT <= CURRENT_DATE
              AND    END_DT   >  CURRENT_DATE
              QUALIFY SUM (1) OVER (
                          PARTITION BY CHNL_CD
                          ORDER BY START_DT DESC
                          ROWS UNBOUNDED PRECEDING
                      ) = 1
              ) AS chn
       CROSS JOIN DB_TRANS_IMPORTS.DLYTXN_LOAD_TMS AS tms
      ) AS src
ON RTRIM(cat.CD) = RTRIM(src.CHNL_CD)
WHEN MATCHED AND RTRIM(cat.AUTO_ADDED_IND) = 'Y' THEN
UPDATE SET
       cat.CD_DESC        = src.CHNL_DESC,
       cat.AUTO_ADDED_IND = 'N',
       cat.CO_UPD_TMS     = src.LOAD_TMS
