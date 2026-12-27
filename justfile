set windows-shell := ["pwsh.exe", "-NoLogo", "-NoProfile", "-Command"]

alias file-size := size-check

default:
    @just --list

tools-build:
    $ErrorActionPreference = 'Stop'; $exe = 'target/tools/ezt.exe'; $need = -not (Test-Path $exe); if (-not $need) { $t = (Get-Item $exe).LastWriteTimeUtc; $src = @(Get-ChildItem tools -Filter '*.blood') + @(Get-Item 'workspace.blood'); if ($src | Where-Object { $_.LastWriteTimeUtc -gt $t }) { $need = $true } }; if ($need) { blood build tools.main -o $exe; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }

check:
    blood check

lint:
    blood lint

test: tools-build
    ./target/tools/ezt.exe test

blood-gates: check lint test

size-check: tools-build
    ./target/tools/ezt.exe check file-size

line-endings: tools-build
    ./target/tools/ezt.exe check line-endings

spec-names: tools-build
    ./target/tools/ezt.exe check spec-names

just-recipes: tools-build
    ./target/tools/ezt.exe check just-recipes

toolchain: tools-build
    ./target/tools/ezt.exe check toolchain

architecture: tools-build
    ./target/tools/ezt.exe check architecture

deletion-gateway: tools-build
    ./target/tools/ezt.exe check deletion-gateway

features: tools-build
    ./target/tools/ezt.exe check features

regressions: tools-build
    ./target/tools/ezt.exe check regressions

links: tools-build
    ./target/tools/ezt.exe check links

formal: tools-build
    ./target/tools/ezt.exe test formal/gate

integrate branch sha: tools-build
    ./target/tools/ezt.exe integrate {{branch}} {{sha}}

[parallel]
check-all: blood-gates size-check line-endings spec-names just-recipes toolchain architecture deletion-gateway features regressions links formal
