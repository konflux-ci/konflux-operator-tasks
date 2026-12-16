# fbc-target-index-pruning-check task

Ensures file-based catalog (FBC) components do not remove versions of operators already added to a released catalog. Supports single OCP version fragments and binaryless fragments that target multiple OCP versions. Pruning is allowed only in channels that contain `dev-preview`, `pre-ga`, or `candidate` in their names.

## Parameters
|name|description|default value|required|
|---|---|---|---|
|IMAGE_URL|Fully qualified image name.||true|
|IMAGE_DIGEST|Image digest.||true|
|TARGET_INDEX|Image name of target index, minus tag.|registry.redhat.io/redhat/redhat-operator-index|false|
|RENDERED_CATALOG_DIGEST|Digest for attached json file containing the FBC fragment's opm rendered catalog.||true|

## Results
|name|description|
|---|---|
|TEST_OUTPUT|Tekton task test output.|
|IMAGES_PROCESSED|Images processed in the task.|


## Additional info

### What this check does:
- Resolves target OCP version(s) from the FBC fragment (a single version for single-OCP fragments, or multiple versions when the fragment declares them via the `dev.konflux-ci.fbc.openshift.versions` label).
- Runs `opm render` on the FBC fragment and on each `TARGET_INDEX:OCP_VERSION` image.
- Compares the channel data of the FBC fragment against each version's released target index (index channels are filtered to packages present in the fragment for efficiency).
- Checks if the FBC fragment will remove channels or channel entries previously added to any version's target index.
- Allows pruning only in channels that contain `dev-preview`, `pre-ga`, or `candidate` in their names.
- Aggregates results across all OCP versions into a single `TEST_OUTPUT` result.
- Continues across OCP versions on render or empty-index issues so all problems are reported together (`ERROR` for render/empty-index; `FAILURE` for pruning violations).
- Normalizes OCP versions to a `v` prefix before pulling `TARGET_INDEX` tags (e.g. `4.18` → `v4.18`).

## Source repository for image:
https://github.com/konflux-ci/konflux-test

## Additional links:
https://olm.operatorframework.io/docs/reference/file-based-catalogs/
https://github.com/containers/skopeo
https://docs.openshift.com/container-platform/4.12/cli_reference/opm/cli-opm-install.html
