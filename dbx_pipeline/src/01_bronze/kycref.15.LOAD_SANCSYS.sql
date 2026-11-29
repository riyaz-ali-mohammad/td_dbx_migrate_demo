-- Databricks notebook source
-- MAGIC %md
-- MAGIC # kycref.15.LOAD_SANCSYS
-- MAGIC Replaces the Teradata MultiLoad job `kycref.15.LOAD_SANCSYS.mld`.
-- MAGIC
-- MAGIC | MultiLoad | Databricks |
-- MAGIC |---|---|
-- MAGIC | `.IMPORT INFILE ../data/kycref.sancsys.txt FROM 2 FORMAT VARTEXT '|'` | `read_files(..., format => 'text')`, heading line dropped, `split()` on the pipe. VARTEXT has no quote character, so the file is not read as CSV |
-- MAGIC | empty VARTEXT field = NULL | `NULLIF(field, '')` |
-- MAGIC | `ERRLIMIT 100` (records without exactly 27 fields go to the ERR table) | such records are not loaded; the task fails when there are more than 100 |
-- MAGIC | `DELETE` + load | one `INSERT OVERWRITE` |
-- MAGIC
-- MAGIC Parameters: `catalog`, `landing_path`.

-- COMMAND ----------

USE CATALOG IDENTIFIER(:catalog)

-- COMMAND ----------

/**************************************************************************\
* READ THE SANCTIONS LIST (UTF-8, pipe delimited, 27 fields, heading line)  *
\**************************************************************************/
CREATE OR REPLACE TEMPORARY TABLE VT_SANCSYS_FILE AS
SELECT split (value, '[|]', -1)   AS FLD
FROM   read_files(:landing_path || '/kycref.sancsys.txt', format => 'text', encoding => 'UTF-8')
WHERE  NOT startswith (value, 'Group ID|')

-- COMMAND ----------

/* ------------------------------------------------------------------------ *
 * ERRLIMIT 100: stop when too many records do not have 27 fields           *
 * ------------------------------------------------------------------------ */
BEGIN
  DECLARE v_rej_cnt BIGINT;
  SET v_rej_cnt = (SELECT COUNT(*) FROM VT_SANCSYS_FILE WHERE size (FLD) <> 27);
  IF v_rej_cnt > 100 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'kycref.15.LOAD_SANCSYS: ' || v_rej_cnt || ' records without 27 fields exceed ERRLIMIT 100';
  END IF;
END

-- COMMAND ----------

INSERT OVERWRITE DB_TRANS_IMPORTS.AML_SANCSYS_RAW
(
       GROUP_ID,
       NAME_6,
       NAME_1,
       NAME_2,
       NAME_3,
       NAME_4,
       NAME_5,
       TITLE,
       NAME_NON_LATIN,
       DOB,
       TOWN_OF_BIRTH,
       CTRY_OF_BIRTH,
       NATIONALITY,
       PASSPORT_NR,
       NATIONAL_ID_NR,
       POSITION,
       ADDR_1,
       ADDR_CTRY,
       OTHER_INFO,
       GROUP_TYPE,
       ALIAS_TYPE,
       ALIAS_QUALITY,
       REGIME,
       LISTED_ON,
       UK_SANC_LIST_DT,
       LAST_UPDATED,
       UK_SANC_LIST_REF
)
SELECT NULLIF (FLD[0], ''),
       NULLIF (FLD[1], ''),
       NULLIF (FLD[2], ''),
       NULLIF (FLD[3], ''),
       NULLIF (FLD[4], ''),
       NULLIF (FLD[5], ''),
       NULLIF (FLD[6], ''),
       NULLIF (FLD[7], ''),
       NULLIF (FLD[8], ''),
       NULLIF (FLD[9], ''),
       NULLIF (FLD[10], ''),
       NULLIF (FLD[11], ''),
       NULLIF (FLD[12], ''),
       NULLIF (FLD[13], ''),
       NULLIF (FLD[14], ''),
       NULLIF (FLD[15], ''),
       NULLIF (FLD[16], ''),
       NULLIF (FLD[17], ''),
       NULLIF (FLD[18], ''),
       NULLIF (FLD[19], ''),
       NULLIF (FLD[20], ''),
       NULLIF (FLD[21], ''),
       NULLIF (FLD[22], ''),
       NULLIF (FLD[23], ''),
       NULLIF (FLD[24], ''),
       NULLIF (FLD[25], ''),
       NULLIF (FLD[26], '')
FROM   VT_SANCSYS_FILE
WHERE  size (FLD) = 27

-- COMMAND ----------

SELECT COUNT(*)                     AS FILE_REC_CNT,
       COUNT_IF (size (FLD) <> 27)  AS REJECTED_CNT,
       COUNT_IF (size (FLD) = 27)   AS LOADED_CNT
FROM   VT_SANCSYS_FILE
