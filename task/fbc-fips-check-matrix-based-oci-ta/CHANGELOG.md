# Changelog

## Unreleased

### Changed

- `BUCKET_INDEX` now takes a work item of the form `"<ocp-version>-<bucket-index>"` (e.g. `"4.18-0"`), as emitted in `fbc-fips-prepare-oci-ta`'s `BUCKET_INDICES` result. The value is still used as the stem of the bucket file to read, so the parameter's name, type, and role in the matrix are unchanged.
- The branch derives its own OCP version from the bucket ID and writes `target_ocp_version.txt` itself, so `fips-operator-check-step-action` scans with that version's `-V`. This is what lets a binaryless FBC fragment, which targets a list of OCP versions, get the right `check-payload` exception set per branch; a base-image fragment is the single-version case of the same thing.
- A bare index (`"0"`, `"1"`, ...) is still accepted and falls back to the shared `target_ocp_version.txt`, so this task keeps working against an older `fbc-fips-prepare-oci-ta` while MintMaker bumps the two refs independently. Matching the version pattern explicitly rather than splitting on the last dash is what keeps `"0"` from being read as a version and passed as `-V=0`.

### Fixed

- Write a `SKIPPED` `TEST_OUTPUT` for a bucket with no images, including the `none-0` sentinel. Tekton fails a TaskRun whose declared results were never produced.
- Write an `ERROR` `TEST_OUTPUT` before exiting when the bucket file named by `BUCKET_INDEX` is not in the artifact. `output-results` does not run once `prepare-bucket-images` exits non-zero, so the task previously failed without leaving a result for the pipeline to aggregate.
- Drop an inherited shared `target_ocp_version.txt` when the bucket holds no images, so the step action is never handed a version with no work.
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
