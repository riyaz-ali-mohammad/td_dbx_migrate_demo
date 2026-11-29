"""Run statements in ONE warehouse session. usage: run.py file.sql [--stop]  (statements split on lines '-- COMMAND ----------')"""
import os, sys, re, time
from databricks import sql
HOST=os.environ.get("DATABRICKS_HOST","fevm-serverless-stable-dwxb7a.cloud.databricks.com").replace("https://","").rstrip("/"); WH=os.environ.get("DATABRICKS_WAREHOUSE_ID","95a3308afcafbcd6")
def connect():
    return sql.connect(server_hostname=HOST, http_path=f"/sql/1.0/warehouses/{WH}", access_token=os.environ["DATABRICKS_TOKEN"])
def cells(text):
    out=[]
    for c in re.split(r'^-- COMMAND -+\s*$', text, flags=re.M):
        c=re.sub(r'^-- Databricks notebook source\s*$','',c,flags=re.M).strip()
        if c and not c.startswith('-- MAGIC'): out.append(c)
    return out
def run(path, params, conn=None, verbose=True):
    own = conn is None
    conn = conn or connect()
    cur = conn.cursor(); ok=True
    for i,c in enumerate(cells(open(path).read())):
        p = {k:v for k,v in params.items() if re.search(r':'+k+r'\b', c)}
        t=time.time()
        try:
            cur.execute(c, p or None)
            rows = cur.fetchmany(5) if cur.description else []
            if verbose: print(f"[{i}] ok {time.time()-t:.1f}s", rows[:3] if rows else "")
        except Exception as e:
            ok=False
            print(f"[{i}] FAIL: {str(e)[:900]}\n--- stmt head: {c[:300]}\n")
            if not os.environ.get("KEEP"): break
    cur.close()
    if own: conn.close()
    return ok
if __name__=="__main__":
    params=dict(a.split("=",1) for a in sys.argv[2:])
    sys.exit(0 if run(sys.argv[1], params) else 1)
