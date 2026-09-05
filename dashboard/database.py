"""
database.py
-----------
Single point of contact between the dashboard and PostgreSQL.
Only the Gold layer is consumed — Bronze and Silver are not visible here.
"""

import os
import pandas as pd
import psycopg


def get_connection():
    return psycopg.connect(
        host="localhost",
        port=5432,
        dbname="datawarehouse",
        user="postgres",
        password=os.getenv("POSTGRES_PASSWORD", "12345"),
    )


def run_query(query: str) -> pd.DataFrame:
    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(query)
            cols = [desc.name for desc in cur.description]
            rows = cur.fetchall()
    return pd.DataFrame(rows, columns=cols)
