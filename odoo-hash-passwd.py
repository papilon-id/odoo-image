#!/usr/bin/env python3
"""Generate an Odoo pbkdf2-sha512 hash for `admin_passwd` using Odoo's own CryptContext."""

import argparse
import getpass
import sys

import odoo.tools.config  # noqa: F401 - populates sys.modules["odoo.tools.config"]


def read_password(args: argparse.Namespace) -> str:
    if args.password is not None:
        return args.password

    if not sys.stdin.isatty():
        pw = sys.stdin.read().rstrip("\r\n")
        if not pw:
            raise SystemExit("ERROR: empty password on stdin.")
        return pw

    pw = getpass.getpass("Master password: ")
    if not pw:
        raise SystemExit("ERROR: password cannot be empty.")
    confirm = getpass.getpass("Confirm password: ")
    if pw != confirm:
        raise SystemExit("ERROR: passwords do not match.")
    return pw


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Hash a password for Odoo admin_passwd using Odoo's CryptContext (pbkdf2_sha512)."
    )
    parser.add_argument(
        "password",
        nargs="?",
        help="Password to hash (omit to prompt interactively or read from stdin).",
    )
    args = parser.parse_args()

    crypt_context = sys.modules["odoo.tools.config"].crypt_context
    password = read_password(args)
    print(crypt_context.hash(password))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
