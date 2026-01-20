"""
Airflow DAG: revenue_sql_pipeline

Reads `conf/revenue_sql_job.yaml` and executes SQL steps in order.

Design goals:
- Keep imports lightweight (no hard dependency on warehouse-specific Airflow providers).
- Use a single Python task to run the pipeline so the DAG is easy to deploy.
- The actual SQL execution is delegated to `jobs/revenue_sql_job.py`.
"""

from __future__ import annotations

import os
import subprocess
from datetime import datetime

from airflow import DAG
from airflow.operators.python import PythonOperator


PROJECT_ROOT_DEFAULT = os.environ.get("REVENUE_SQL_PROJECT_ROOT", os.getcwd())
JOB_CONFIG_DEFAULT = os.environ.get(
    "REVENUE_SQL_JOB_CONFIG",
    os.path.join(PROJECT_ROOT_DEFAULT, "conf", "revenue_sql_job.yaml"),
)


def run_revenue_sql_job(**context) -> None:
    """
    Execute the job runner as a subprocess to avoid importing optional DB libs in the scheduler.
    """
    project_root = os.environ.get("REVENUE_SQL_PROJECT_ROOT", PROJECT_ROOT_DEFAULT)
    job_config = os.environ.get("REVENUE_SQL_JOB_CONFIG", JOB_CONFIG_DEFAULT)
    gold_mode = os.environ.get("REVENUE_SQL_GOLD_MODE", "incremental").lower()

    cmd = [
        "python",
        os.path.join(project_root, "jobs", "revenue_sql_job.py"),
        "--config",
        job_config,
        "--project-root",
        project_root,
        "--gold-mode",
        gold_mode,
    ]

    subprocess.run(cmd, check=True)


with DAG(
    dag_id="dag_revenue_sql",
    description="Revenue SQL pipeline: bronze -> silver -> gold (OBT)",
    start_date=datetime(2025, 1, 1),
    schedule=None,
    catchup=False,
    tags=["revenue", "sql", "bronze-silver-gold"],
) as dag:
    run_pipeline = PythonOperator(
        task_id="run_revenue_sql_pipeline",
        python_callable=run_revenue_sql_job,
    )


