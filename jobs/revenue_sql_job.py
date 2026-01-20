"""
Job runner for the revenue SQL pipeline.

Reads `conf/revenue_sql_job.yaml`, resolves SQL file paths, and executes them in order.

Execution backends:
- Snowflake via `snowflake-connector-python` if `engine.type: snowflake`.

Notes:
- This runner is intentionally simple. For production, you'd likely replace this with your warehouse client,
  Airflow provider operators, dbt, or a managed orchestration framework.
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

try:
    import yaml  # type: ignore
except Exception as e:  # pragma: no cover
    raise RuntimeError(
        "Missing dependency `pyyaml`. Install with `pip install pyyaml`."
    ) from e


def _read_text(p: Path) -> str:
    return p.read_text(encoding="utf-8")

def _render_sql(sql_text: str, variables: dict[str, str]) -> str:
    """
    Extremely small templating: replaces `{{ var }}` (and `{{var}}`) with provided values.
    """
    rendered = sql_text
    for k, v in variables.items():
        rendered = rendered.replace(f"{{{{ {k} }}}}", v)
        rendered = rendered.replace(f"{{{{{k}}}}}", v)
    return rendered


def _run_snowflake_sql(engine: dict, sql_text: str) -> None:
    """
    Execute SQL against Snowflake using the Python connector.
    """
    try:
        import snowflake.connector  # type: ignore
        from snowflake.connector.util_text import split_statements  # type: ignore
    except Exception as e:  # pragma: no cover
        raise RuntimeError(
            "Missing dependency `snowflake-connector-python`. Install with "
            "`pip install snowflake-connector-python`."
        ) from e

    ctx = snowflake.connector.connect(
        account=engine.get("account"),
        user=engine.get("user"),
        password=engine.get("password"),
        role=engine.get("role"),
        warehouse=engine.get("warehouse"),
        database=engine.get("database"),
        schema=engine.get("schema"),
    )
    try:
        with ctx.cursor() as cur:
            # Split on semicolons isn't safe in general; Snowflake connector can handle multi-statement
            # via `execute_string`, but keep it simple here with `execute_string`.
            for stmt in split_statements(sql_text):
                s = (stmt or "").strip()
                if s:
                    cur.execute(s)
    finally:
        ctx.close()


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", required=True, help="Path to revenue_sql_job.yaml")
    parser.add_argument("--project-root", required=True, help="Project root path")
    parser.add_argument(
        "--gold-mode",
        choices=["full", "incremental"],
        default="incremental",
        help="Whether to execute gold full load or incremental load step",
    )
    args = parser.parse_args(argv)

    config_path = Path(args.config)
    project_root = Path(args.project_root)

    cfg = yaml.safe_load(_read_text(config_path)) or {}
    job = (cfg.get("job") or {})
    engine = (job.get("engine") or {})
    engine_type = str(engine.get("type") or "").lower()

    sql_base_path = Path(job.get("sql_base_path") or "sql")
    steps = job.get("steps") or []
    if not isinstance(steps, list) or not steps:
        raise RuntimeError("No steps found in job config under `job.steps`.")

    for step in steps:
        step_id = step.get("id")
        step_type = step.get("type")
        rel_path = step.get("path")
        mode = (step.get("mode") or "").lower()

        if step_type != "sql":
            raise RuntimeError(f"Unsupported step type {step_type!r} for step {step_id!r}")

        # Skip gold full vs incremental depending on mode
        if mode == "full" and args.gold_mode != "full":
            continue
        if mode == "incremental" and args.gold_mode != "incremental":
            continue

        sql_file = project_root / sql_base_path / rel_path
        if not sql_file.exists():
            raise FileNotFoundError(f"SQL file not found: {sql_file}")

        sql_text = _read_text(sql_file).strip()
        if not sql_text:
            # Allow empty files to fail loudly
            raise RuntimeError(f"SQL file is empty: {sql_file}")

        # Template variables for Snowflake COPY INTO scripts, etc.
        variables: dict[str, str] = {}
        if engine_type == "snowflake":
            # Ensure these are valid Snowflake identifiers/expressions like @stage/path and my_file_format
            if engine.get("stage"):
                variables["stage"] = str(engine["stage"])
            if engine.get("file_format"):
                variables["file_format"] = str(engine["file_format"])

        sql_text = _render_sql(sql_text, variables)

        if engine_type == "snowflake":
            _run_snowflake_sql(engine, sql_text)
        else:
            raise RuntimeError(f"Unsupported engine.type={engine_type!r}. Expected 'snowflake'.")

    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))


