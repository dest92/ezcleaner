set windows-shell := ["pwsh.exe", "-NoLogo", "-NoProfile", "-Command"]

alias file-size := size-check

default:
    @just --list

check:
    blood check

lint:
    blood lint

test:
    blood test

blood-gates: check lint test

harness-test:
    python scripts/tests/test_integrate.py

check-test:
    python scripts/tests/test_check.py

size-check:
    python scripts/check.py file-size

line-endings:
    python scripts/check.py line-endings

spec-names:
    python scripts/check.py spec-names

just-recipes:
    python scripts/check.py just-recipes

toolchain:
    python scripts/check.py toolchain

architecture:
    python scripts/check.py architecture

deletion-gateway:
    python scripts/check.py deletion-gateway

features:
    python scripts/check.py features

regressions:
    python scripts/check.py regressions

links:
    python scripts/check.py links

integrate branch sha:
    python scripts/integrate.py {{branch}} {{sha}}

[parallel]
check-all: blood-gates harness-test check-test size-check line-endings spec-names just-recipes toolchain architecture deletion-gateway features regressions links
