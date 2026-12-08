# mime-email development guide

## Dependencies

Run `make check-dev-deps` from the repository root to check that the runtime, test, lint, formatting, and documentation tools are on `PATH`.
The check reports missing tools on standard error and fails if a required tool is missing.

## Tests and source documentation

Run `make test` with Bats on `PATH` to run the CLI tests.
Run `make doc` with shdox on `PATH` to validate the source comments, check their formatting, and regenerate the [source documentation](mime-email.md).
Include the generated file when committing changes to the source documentation comments.

## Choosing a version

Release versions use `MAJOR.MINOR.PATCH`, and development versions append `-dev`.
Increment `PATCH` for backward-compatible fixes.
Increment `MINOR` and reset `PATCH` to zero for backward-compatible features.
During `0.x` development, also increment `MINOR` and reset `PATCH` to zero for breaking changes, for example from `0.2.0` to `0.3.0`.
Starting with `1.0.0`, increment `MAJOR` and reset `MINOR` and `PATCH` to zero for breaking changes.

## Preparing a release

1. Set `VERSION` in [the script](../bin/mime-email) and the version in the [user manual title](contract.md) to the same release number without `-dev`.
2. Run `make test` to verify that `mime-email --version` matches the manual title, then commit the version updates.
3. Tag that commit with the release number prefixed by `v`, such as `v0.3.0`.
4. In a separate commit, set both locations to the next development version with the `-dev` suffix and run `make test` again.
