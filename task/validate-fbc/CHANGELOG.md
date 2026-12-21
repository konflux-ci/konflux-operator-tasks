# Changelog

## 0.5

### Added

- `validate-fbc` 0.5 runs `operator-foundry fbc validate` on the fragment image.
  OpenShift versions come from `dev.konflux-ci.fbc.openshift.versions`, then
  `com.redhat.fbc.openshift.version`, then the parent image tag. The parent
  allowlist is skipped only for a label list whose versions are all 4.15 or
  newer. `TEST_OUTPUT` is preserved. Catalog digest and the related-image
  mediaType check stay on 0.4 until those checks are produced by the Go command.

## 0.4

### Added

- New `check-related-images-mediatype` step that validates OCI mediaType of
  related images using the `operator-foundry` CLI. This check ensures related
  images use the correct mediaType for the target OCP version, with support
  for ImageDigestMirrorSet-based registry mirroring.
- `image-mirror-set-path` param (default `.tekton/images-mirror-set.yaml`) to
  locate the ImageDigestMirrorSet file for the related-images mediaType check.
- Required `SOURCE_ARTIFACT` param: unpacks the FBC fragment git source via a
  new `use-trusted-artifact` step so `image-mirror-set-path` resolves under
  `/var/workdir/source/` (same contract and layout as `fbc-fips-check-oci-ta`).

### Changed

- The `extract-and-validate` step no longer writes the final `SUCCESS`
  `TEST_OUTPUT`. That responsibility moved to `check-related-images-mediatype`,
  which runs last and merges the extract step's check count with its own result
  (12 + 1 on success).
- The `extract-and-validate` step now persists `check-num` and `ocp-version` to
  `/shared/` so the mediaType step can consume them.
- Bumped the `operator-foundry` image digest to
  `sha256:7316ab8300befbd6ab2e5d2a1306cd3e685ef66cc94d3120850aebb6ef39ffdc`
  (longest-prefix ImageDigestMirrorSet matching for related-image pulls;
  CLOUDDST-33354).
- Bumped the `operator-foundry` image digest to
  `sha256:e5d85c5650bf2c9a016340752bbb3bda87949a59a18b98aa66edf0a268e67597`
  (related-image mediaType manifests fetched via containers/image with
  registry auth; CLOUDDST-33358).

### Fixed

- For OCP 4.12 and 4.13 fragments, keep the task-image `opm` on `PATH` instead
  of the binary extracted from the FBC base image. Those older binaries look up
  Docker credentials by hostname only and can `401` when rendering a private
  fragment that needs a different Quay account.

## 0.3

### Removed

- Removed deprecated 0.1 and 0.2 task versions, Tekton pipelines, and migration scripts.

### Changed

- Migration script now uses `yq` instead of `sed` for all pipeline YAML edits,
  for cross-platform compatibility (macOS + Linux) and safer, structure-aware
  modifications (e.g. distinguishing actual task objects from string matches
  on `bundle_ref` or param values).
- Added `BUILD_ARGS` param wiring to `fbc-inject-lifecycle`, sourced from
  `$(params.build-args[*])` and normalized to a list value.

### Fixed

- Migration script for `fbc-inject-lifecycle-oci-ta` now resolves the task bundle
  digest dynamically at migration time instead of using a hardcoded pin, preventing
  digest-mismatch errors for teams that had not yet merged the MintMaker PR for `0.2`.

## 0.2

### Changed

- Version bump to trigger automated rollout of the new `fbc-inject-lifecycle-oci-ta`
  task to all FBC builder pipelines via MintMaker. No functional changes to this task.
