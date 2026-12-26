set windows-shell := ["pwsh.exe", "-NoLogo", "-NoProfile", "-Command"]

default:
    @just --list

check:
    blood check

lint:
    blood lint

test:
    blood test

harness-test:
    python scripts/tests/test_integrate.py

integrate branch sha:
    python scripts/integrate.py {{branch}} {{sha}}

check-all: check lint test harness-test
