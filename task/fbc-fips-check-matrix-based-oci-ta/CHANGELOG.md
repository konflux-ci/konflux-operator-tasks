# Changelog

## Unreleased

### Added

- Added `push-partial-fips-report` step to attach a partial `fips-report.json` as an OCI referrer to the FBC fragment image after the FIPS scan completes (CLOUDDST-33306). Each matrix instance produces its own partial report covering only the images in its bucket; consumers must merge all partial reports to get the complete scan results.

### Fixed

- Updated the `fips-operator-check-step-action` revision to `c42cbaa` (`origin/main`).
- Bumped the `konflux-test` image to `v1.5.14` using the `latest` digest.
- Updated the `fips-operator-check-step-action` revision to `f2ef54f` (`origin/main`).
- Bumped the `konflux-test` image to `v1.5.11` using the `latest` digest.
- Updated the `fips-operator-check-step-action` revision to `1bbd699` (`origin/main`).
- Bumped the `konflux-test` image to `v1.5.9`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.4.1`.
- Bumped the `konflux-test` image to `v1.5.7`.
- Updated the `fips-operator-check-step-action` revision parameter to `006b00e`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.17`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.15`.
- Updated the `fips-operator-check-step-action` revision parameter to use `check-payload` release `0.3.14`.

## 0.1

### Added

- Initial version of `fbc-fips-check-matrix-based-oci-ta` task
- Matrix-based parallel FIPS checking with Tekton matrix expansion
- Parameters: `BUCKETS_ARTIFACT`, `BUCKET_INDEX`, `MAX_PARALLEL`
- Error propagation from `fbc-fips-prepare-oci-ta` via bucket artifacts

### Note

This is the matrix version of `fbc-fips-check-oci-ta`. Both tasks have the same FIPS compliance checking functionality:
- `fbc-fips-check-oci-ta` - Standalone mode, single task
- `fbc-fips-check-matrix-based-oci-ta` - Matrix mode, parallel processing with `fbc-fips-prepare-oci-ta`
