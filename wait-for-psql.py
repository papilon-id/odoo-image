#!/usr/bin/env python3
"""Wait until PostgreSQL accepts connections before starting Odoo."""

import argparse
import sys
import time

import psycopg2


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--db_host", required=True)
    parser.add_argument("--db_port", required=True)
    parser.add_argument("--db_user", required=True)
    parser.add_argument("--db_password", required=True)
    parser.add_argument("--timeout", type=int, default=30)
    args = parser.parse_args()

    deadline = time.monotonic() + args.timeout
    last_error = None

    while time.monotonic() < deadline:
        try:
            conn = psycopg2.connect(
                user=args.db_user,
                host=args.db_host,
                port=args.db_port,
                password=args.db_password,
                dbname="postgres",
            )
            conn.close()
            return 0
        except psycopg2.OperationalError as exc:
            last_error = exc
            time.sleep(1)

    print(f"Database connection failure: {last_error}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
