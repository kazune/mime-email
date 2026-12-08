# Changelog

## v0.3.0

- Added this changelog.
- Added `mime-email --help` to print usage successfully, including examples of bare addresses and addresses with display names.
- Added `make install` with support for `PREFIX` and `DESTDIR`.
- Added `make check-deps` and `make check-dev-deps` to report missing runtime and development tools.
- Added `make lint` and `make fmt-check` for the CLI and Bats tests, and `make check` to run both checks and the test suite.

## v0.2.0

- Added `mime-email --version` to print the command name and version.
- Added support for UTF-8 attachment filenames through RFC 2231 MIME parameters.
- Fixed attachment encoding on Bash 3.2.
- Folded address headers across continuation lines and split MIME encoded words at UTF-8 character boundaries.
- Added validation for missing option values, empty addresses, empty date and attachment values, and empty body paths.
- Rejected CR and LF in header option values, malformed UTF-8 in text that requires encoding, and control characters in attachment basenames.
- Enforced the 998-byte line limit for generated address and date headers.
- Consolidated the man page and localized text manuals into the [Markdown user manual](docs/contract.md).
- Added a [development guide](docs/development.md) and GitHub Actions coverage for the CLI tests.
