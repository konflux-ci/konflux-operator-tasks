# Changelog

## Unreleased

### Added

- Added `push-fips-report` step to attach `fips-report.json` as an OCI referrer to the operator bundle image after the FIPS scan completes (CLOUDDST-33284).
- Added `bundle_image_map.json` mapping the bundle name to its related image pullspecs, enabling bundle-scoped FIPS report output (CLOUDDST-33370).

### Changed

- Set `use-trusted-artifact` step `computeResources` to 3Gi memory (req=lim) and 50m CPU request (no `limits.cpu`), from the TA generator default (KONFLUX-14671).

### Fixed

- Bumped the `konflux-test` image to `v1.5.14` using the `latest` digest.
- Updated the `fips-operator-check-step-action` revision to `c42cbaa` (`origin/main`).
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

- Initial version of `fips-operator-bundle-check-oci-ta` task
- Trusted Artifacts (`SOURCE_ARTIFACT`) variant of single operator bundle FIPS checking with `check-payload`
- Scans relatedImages from the operator bundle image
- Expects an image digest mirror set at `.tekton/images-mirror-set.yaml` when mirroring is required

### Note

This is the Trusted Artifacts variant of `fips-operator-bundle-check`.
