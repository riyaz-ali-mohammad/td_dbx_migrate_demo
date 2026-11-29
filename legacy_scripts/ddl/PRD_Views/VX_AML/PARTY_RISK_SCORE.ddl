----------------------------------------
-- Consumption view on the customer risk score.
----------------------------------------

REPLACE VIEW VX_AML.PARTY_RISK_SCORE
AS
LOCKING TABLE DB_AML.PARTY_RISK_SCORE       FOR ACCESS
LOCKING TABLE DB_ODS.PARTY                  FOR ACCESS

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
          ON  pty.PARTY_ID = prs.PARTY_ID;
