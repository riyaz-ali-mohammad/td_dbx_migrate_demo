-- Databricks notebook source
-- MAGIC %md
-- MAGIC # kycref.15.LOAD_KYCSYS
-- MAGIC Replaces the Teradata MultiLoad job `kycref.15.LOAD_KYCSYS.mld`.
-- MAGIC
-- MAGIC | MultiLoad | Databricks |
-- MAGIC |---|---|
-- MAGIC | `.IMPORT INFILE ../data/kycref.kycsys.dat FORMAT TEXT` | `read_files(:landing_path || '/kycref.kycsys.dat', format => 'text')` on a Unity Catalog volume |
-- MAGIC | `.LAYOUT` A CHAR(2), B CHAR(26), C CHAR(472) = 500 bytes | `substring()` on the record |
-- MAGIC | `APPLY ... WHERE A NOT IN ('HD','TR')` | same predicate |
-- MAGIC | `ERRLIMIT 250` (records that do not fit the layout go to the ERR table; the job stops above the limit) | records shorter than 500 are not loaded; the task fails when there are more than 250 |
-- MAGIC | `DELETE` + load | one `INSERT OVERWRITE`, so a failed load leaves the previous content in place |
-- MAGIC | LOG / WORK / ERR / UNQ tables, SESSIONS, CHECKPOINT | not needed |
-- MAGIC
-- MAGIC Parameters: `catalog`, `landing_path`.

-- COMMAND ----------

USE CATALOG IDENTIFIER(:catalog)

-- COMMAND ----------

/**************************************************************************\
* READ THE KYCSYS EXTRACT (fixed width, 500 bytes)                      
* A = record type, B = business key, C = payload                           
\**************************************************************************/
CREATE OR REPLACE TEMPORARY TABLE VT_KYCSYS_FILE AS
SELECT value                  AS REC,
       char_length (value)    AS REC_LEN
FROM   read_files(:landing_path || '/kycref.kycsys.dat', format => 'text')

-- COMMAND ----------

/* ------------------------------------------------------------------------ *
 * ERRLIMIT 250: stop when too many records do not fit the layout             *
 * ------------------------------------------------------------------------ */
BEGIN
  DECLARE v_rej_cnt BIGINT;
  SET v_rej_cnt = (SELECT COUNT(*) FROM VT_KYCSYS_FILE WHERE REC_LEN < 500);
  IF v_rej_cnt > 250 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'kycref.15.LOAD_KYCSYS: ' || v_rej_cnt || ' records shorter than 500 bytes exceed ERRLIMIT 250';
  END IF;
END

-- COMMAND ----------

/**************************************************************************\
* LOAD THE RAW TABLE (header HD and trailer TR records are not applied)    *
\**************************************************************************/
INSERT OVERWRITE DB_TRANS_IMPORTS.AML_KYCSYS_RAW
(
       A,
       B,
       C
)
SELECT SUBSTRING (REC, 1, 2),
       SUBSTRING (REC, 3, 26),
       SUBSTRING (REC, 29, 472)
FROM   VT_KYCSYS_FILE
WHERE  REC_LEN >= 500
  AND  SUBSTRING (REC, 1, 2) NOT IN ('HD', 'TR')

-- COMMAND ----------

SELECT COUNT(*)                                            AS FILE_REC_CNT,
       COUNT_IF (REC_LEN < 500)                             AS REJECTED_CNT,
       COUNT_IF (REC_LEN >= 500 AND SUBSTRING (REC, 1, 2) NOT IN ('HD', 'TR')) AS LOADED_CNT
FROM   VT_KYCSYS_FILE
