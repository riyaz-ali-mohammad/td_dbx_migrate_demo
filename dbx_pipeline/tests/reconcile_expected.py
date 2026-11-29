"""Compare pipeline results on the warehouse with td_banking_data/expected.
Needs DATABRICKS_HOST, DATABRICKS_WAREHOUSE_ID, DATABRICKS_TOKEN (and optionally CATALOG). See ../README.md for the known differences."""
import csv, os, sys
from decimal import Decimal
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from run_sql import connect
C=os.environ.get('CATALOG','serverless_stable_dwxb7a_catalog'); E=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','td_banking_data','expected','')
cur=connect().cursor(); cur.execute(f'USE CATALOG {C}')
def q(s): cur.execute(s); return cur.fetchall()
def exp(f): return list(csv.DictReader(open(E+f)))
def cmp(name, got, want):
    got,want=set(got),set(want)
    print(f"{name}: expected {len(want)}, got {len(got)}, missing {len(want-got)}, extra {len(got-want)}")
    for r in sorted(want-got)[:40]: print('   MISSING',r)
    for r in sorted(got-want)[:40]: print('   EXTRA  ',r)
D=lambda x: Decimal(x).quantize(Decimal('0.01'))
cmp('alerts',
 [(r[0].strip(),str(r[1]),r[2].strip(),D(r[3]),int(r[4] or 0),r[5].strip().replace('CASED','NEW')) for r in q("SELECT RULE_CD,ACCT_ID,PARTY_ID,HIT_GBP_AMT,HIT_CNT,ALERT_STATUS_CD FROM DB_AML.TM_ALERT WHERE BUSINESS_DT=DATE'2026-11-25'")],
 [(r['RULE_CD'],r['ACCT_ID'],r['PARTY_ID'],D(r['HIT_GBP_AMT']),int(r['HIT_CNT']),{'NEW':'NEW','SUPPR':'SUPPR'}[r['EXPECTED_STATUS']]) for r in exp('expected_alerts.csv')])
cmp('screening hits',
 [(r[0].strip(),r[1].strip(),str(r[2]),r[3].strip(),r[4].strip(),int(r[5]),r[6].strip(),r[7].strip(),float(r[8])) for r in q("SELECT TXN_REF,SUPPLIER_CD,ACCT_ID,NM_ROLE_CD,SCREENED_NM,GROUP_ID,REGIME_NM,MATCH_TYP_CD,MATCH_SCORE FROM DB_AML.SANC_SCREEN_HIT WHERE BUSINESS_DT=DATE'2026-11-25'")],
 [(r['TXN_REF'],r['SUPPLIER_CD'],r['ACCT_ID'],r['NM_ROLE_CD'],r['SCREENED_NM'],int(r['GROUP_ID']),r['REGIME_NM'],r['MATCH_TYP_CD'],float(r['MATCH_SCORE'])) for r in exp('expected_screening_hits.csv')])
print(q("SELECT ALERT_STATUS_CD, SUPPRESS_REASON_CD, COUNT(*) FROM DB_AML.TM_ALERT WHERE BUSINESS_DT=DATE'2026-11-25' GROUP BY 1,2"))
cmp('recon',
 [(r[0].strip(),r[1].strip(),str(r[2]),int(r[3]),int(r[4]),D(r[5]),D(r[6]),D(r[7]),D(r[8]),r[9].strip()) for r in q("SELECT FILE_ID,SUPPLIER_CD,EXTRACT_DT,EXP_REC_CNT,ACT_REC_CNT,EXP_DR_TOTAL,ACT_DR_TOTAL,EXP_CR_TOTAL,ACT_CR_TOTAL,RECON_STATUS_CD FROM DB_STREAM_DATA.INFO_DLYTXN_CTRL_RECON")],
 [(r['FILE_ID'],r['SUPPLIER_CD'],r['EXTRACT_DT'],int(r['REC_CNT']),int(r['REC_CNT']),D(r['DR_TOTAL']),D(r['DR_TOTAL']),D(r['CR_TOTAL']),D(r['CR_TOTAL']),'OK') for r in exp('file_control_totals.csv')])
for s in ["SELECT DUP_REASON_CD, TXN_REF FROM DB_STREAM_DATA.HIST_DLYTXN_LOAD_DUP ORDER BY 1,2",
          "SELECT REJ_REASON, A, substr(B,1,12), substr(C,60,30) FROM DB_TRANS_IMPORTS.AML_REFSYS_REJ",
          "SELECT * FROM DB_STREAM_DATA.INFO_KYC_ERROR_LOG WHERE ERR_NR <> 103 LIMIT 20",
          "SELECT ERR_NR, COUNT(*) FROM DB_STREAM_DATA.INFO_KYC_ERROR_LOG GROUP BY 1 ORDER BY 1",
          
          "SELECT ERR_NR, ERR_CLASS, ERR_FIELD, COUNT(*), MIN(ERR_KEY) FROM DB_STREAM_DATA.INFO_DLYTXN_ERROR_LOG GROUP BY 1,2,3 ORDER BY 1"]:
    print('##',s)
    try:
        for r in q(s): print('  ',tuple(str(x).strip()[:60] for x in r))
    except Exception as e: print('  ERR',str(e)[:300])
