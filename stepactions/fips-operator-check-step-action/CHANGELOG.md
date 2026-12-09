# Changelog

## Unreleased

### Added

- Writes a structured per-image FIPS scan report to `/tekton/home/fips-report.json` with UTC timestamp, summary counters, and per-image result with findings (CLOUDDST-33283)
- Passes `/tekton/home/bundle_image_map.json` to `write_fips_report` as a required eighth argument, enabling bundle-scoped report output (CLOUDDST-33370)

### Fixed

- Records an `ERROR` when architecture discovery fails or a scan worker exits unsuccessfully or without a per-image result, and checks every background worker before aggregating results
- Reordered grep checks to test `---- Successful run with warnings` before `---- Successful run`, making the WARNING branch reachable (previously the SUCCESS substring match shadowed it)
- Bumped `konflux-test` image to `v1.5.14`.
- Bumped `konflux-test` image to `v1.5.12`

## 0.1

### Added

- Initial version of `fips-operator-check-step-action` step-action
- Scans relatedImages for FIPS compliance using `check-payload` with parallel processing via `MAX_PARALLEL`
- Supports mirror resolution via `/tekton/home/related-images-map.txt`
- Supports OCP version exception list via `/tekton/home/target_ocp_version.txt`
