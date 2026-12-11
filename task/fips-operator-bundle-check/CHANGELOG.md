# Changelog

## Unreleased

### Added

- Added `push-fips-report` step to attach `fips-report.json` as an OCI referrer to the operator bundle image after the FIPS scan completes (CLOUDDST-33284).
- Writes `bundle_image_map.json` mapping the bundle name to its related image pullspecs, enabling bundle-scoped FIPS report output (CLOUDDST-33370).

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

- Initial version of `fips-operator-bundle-check` task
- Single operator bundle FIPS checking with `check-payload`
- Scans relatedImages from the operator bundle image
- Expects an image digest mirror set at `.tekton/images-mirror-set.yaml` when mirroring is required

### Note

Workspace-source variant; the Trusted Artifacts equivalent is `fips-operator-bundle-check-oci-ta`.
