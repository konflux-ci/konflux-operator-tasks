# Changelog

## Unreleased

### Fixed

- Bumped the `konflux-test` image to `v1.5.13` using the `latest` digest.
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

## 0.2

### Added

- Binaryless, multi-version variant of `fbc-fips-check-matrix-based-oci-ta`.
- New `BUCKET_ID` param, replacing `BUCKET_INDEX`, so each matrix branch scans one bucket. The ID is also the stem of its bucket file, so the branch reads `bucket-<id>.txt` directly and recovers its OCP version as everything before the last dash (unambiguous: `utils.sh` validates OCP versions as `4.x`/`5.x`, which never contain a dash).
- The branch writes `target_ocp_version.txt` itself (the prepare task no longer ships a shared one) so `fips-operator-check-step-action` scans with that version's `-V`. It is deliberately left unwritten for the `none-0` sentinel bucket so `check-payload` can never be invoked with `-V=none`.
- Designed to be paired with a Tekton matrix over `fbc-fips-prepare-oci-ta` 0.2's `BUCKET_IDS` result, which lists only the buckets that received images, so every branch has work to do.
- Write a `SKIPPED` `TEST_OUTPUT` for the sentinel bucket, which runs no scan. Tekton fails a TaskRun whose declared results were never produced.

### Note

Designed to work with `fbc-fips-prepare-oci-ta` 0.2. The per-version split is required because `check-payload` applies a per-OCP-version exception set via `-V=<version>`.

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
