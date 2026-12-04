# firecrawl-local builds

Prebuilt binaries of [firecrawl-local](https://github.com/firecrawl/firecrawl/tree/main/apps/local),
the local scrape/crawl/map CLI from Firecrawl, for Linux x64, Linux arm64 and Windows x64.
Upstream publishes it only as a crate; this repo builds that crate unmodified.

A workflow checks crates.io daily and releases any new version. Each release carries the
`-source.crate` it was built from and a `SHA256SUMS` file.

## Install and update

Linux:

```sh
curl -fsSL https://raw.githubusercontent.com/CSL426/firecrawl-local-builds/main/install.sh | sh -s -- --schedule
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/CSL426/firecrawl-local-builds/main/install.ps1 -OutFile $env:TEMP\fcl.ps1
powershell -ExecutionPolicy Bypass -File $env:TEMP\fcl.ps1 -Schedule
```

Both scripts verify the checksum, set `FIRECRAWL_CLOUD=off` by default (nothing is sent to
Firecrawl Cloud unless you change it), and with `--schedule` / `-Schedule` re-run daily to pick
up new releases. Drop the flag to install once.

## License

firecrawl-local is AGPL-3.0, (c) Firecrawl. The binaries here are unmodified builds of the
released crate; the matching source is attached to every release.
