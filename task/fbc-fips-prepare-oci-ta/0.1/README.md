# fbc-fips-prepare-oci-ta task

This is the prepare task for `fbc-fips-check-matrix-based-oci-ta`. Together they provide the same FIPS compliance checking functionality as the standalone `fbc-fips-check-oci-ta`, but with parallel processing support.

The task extracts relatedImages from all unreleased operator bundle images in an FBC fragment, deduplicates them, and distributes them across multiple buckets for parallel FIPS compliance checking.

It processes the FBC fragment to identify unreleased operator bundles (those not present in the Red Hat production Index Image `registry.redhat.io/redhat/redhat-operator-index`), extracts their relatedImages, and intelligently distributes them across buckets using size-based load balancing.

## Target OCP versions

The target OCP version(s) are resolved in one of two modes, selected automatically from the fragment:

- **binaryless** — the fragment carries the `dev.konflux-ci.fbc.openshift.versions` label, which holds a *list* of target OCP versions. Each version is processed independently: unreleased bundles are resolved against that version's `redhat-operator-index` tag and the surviving relatedImages are grouped per version. The fragment render and each bundle render are shared across versions, so the extra versions cost index renders rather than a full re-run.
- **base-image** — the label is absent and a single target OCP version is derived from the fragment's base image, resolving its index through `get_target_fbc_catalog_image`. This is one iteration of the same per-version loop.

The split is per version because `check-payload` applies a different exception set per OCP version, via `-V=<version>`. The scan unit is therefore `(image, version)`, and an image targeted by several versions is scanned once per version rather than deduplicated across them.

In order to resolve unreleased image pullspecs, this task expects an ImageDigestMirrorSet file located at .tekton/images-mirror-set.yaml of your FBC fragment git repo. It should map unreleased registry.redhat.io pullspecs of relatedImages to their valid quay.io pullspecs. If the ImageDigestMirrorSet is not provided, the task will attempt to process the registry.redhat.io pullspecs as is and might fail.

## Parameters
|name|description|default value|required|
|---|---|---|---|
|SOURCE_ARTIFACT|The Trusted Artifact URI pointing to the artifact with the application source code||true|
|image-digest|Image digest to scan||true|
|image-url|Image URL||true|
|image-mirror-set-path|Path to the image mirror set file.|.tekton/images-mirror-set.yaml|false|
|ociStorage|The OCI repository where the Trusted Artifacts are stored||true|
|NUM_BUCKETS|Maximum number of buckets to create per OCP version|1|false|
|SIZE_FETCH_PARALLEL|Number of parallel image size fetches for load balancing|5|false|

## Results
|name|description|
|---|---|
|BUCKETS_ARTIFACT|OCI reference to buckets artifact|
|BUCKET_INDICES|Array of work items for matrix expansion. Each entry is "\<ocp-version\>-\<bucket-index\>" (e.g. "4.18-0") and is also the stem of its bucket file. Only buckets that received at least one image are listed.|
|TOTAL_IMAGES|Total number of (image, version) pairs to scan|


## Additional info

### Load Balancing Strategy
This task always uses load balancing to distribute images across buckets based on their actual sizes. The algorithm:
1. Fetches image sizes in parallel (controlled by SIZE_FETCH_PARALLEL)
2. Sorts images by size (largest first)
3. Uses a greedy algorithm to assign each image to the lightest bucket (bucket with smallest total size)

This ensures that buckets have roughly equal total workloads, preventing situations where one bucket has all the large images and takes significantly longer to process.

### Bucket Distribution
The NUM_BUCKETS parameter controls how many parallel processing buckets are created **per OCP version**. Each version is sized independently and capped at its own image count, so a fragment targeting three versions with NUM_BUCKETS=3 can fan out to as many as nine TaskRuns. For a base-image fragment there is one version, so NUM_BUCKETS is the total.

Each bucket is processed by a separate TaskRun using the fbc-fips-check-matrix-based-oci-ta task, via matrix expansion. Increasing the number of buckets enables more parallelism but also creates more TaskRuns.

Only buckets that received at least one image appear in BUCKET_INDICES, so the matrix never expands to a TaskRun with nothing to do. When there is nothing to scan at all — no related images, or an error during extraction — a single `none-0` sentinel bucket is emitted instead. A matrix over an empty array would skip the check task entirely and leave the pipeline without a TEST_OUTPUT, so the sentinel keeps one reporting worker alive.

### Image Size Fetching
The SIZE_FETCH_PARALLEL parameter controls how many image size fetches run concurrently during load balancing. If image registries are accessible with good network connectivity, this can be increased to speed up the extraction phase.

Sizes are fetched once for the union of every version's relatedImages, not once per `(image, version)` pair. An image whose size cannot be determined (unreachable registry and no usable mirror) is estimated at the median of the known sizes rather than 0, so the balancer does not treat it as weightless and pile every such image into one bucket.

### Usage Example
This task should be used together with fbc-fips-check-matrix-based-oci-ta in a pipeline. Here's how to connect both tasks using matrix expansion:

```yaml
tasks:
  # Step 1: Extract images and split into buckets
  - name: fbc-fips-prepare
    taskRef:
      resolver: git
      params:
        - name: url
          value: https://github.com/konflux-ci/build-definitions
        - name: revision
          value: main
        - name: pathInRepo
          value: task/fbc-fips-prepare-oci-ta/0.1/fbc-fips-prepare-oci-ta.yaml
    params:
      - name: SOURCE_ARTIFACT
        value: $(tasks.clone-repository.results.SOURCE_ARTIFACT)
      - name: image-digest
        value: $(tasks.build-container.results.IMAGE_DIGEST)
      - name: image-url
        value: $(tasks.build-container.results.IMAGE_URL)
      - name: ociStorage
        value: $(params.output-image)
      - name: NUM_BUCKETS
        value: "3"

  # Step 2: Process each bucket in parallel using matrix expansion
  - name: fbc-fips-check
    runAfter:
      - fbc-fips-prepare
    matrix:
      params:
        - name: BUCKET_INDEX
          value: $(tasks.fbc-fips-prepare.results.BUCKET_INDICES[*])
    taskRef:
      resolver: git
      params:
        - name: url
          value: https://github.com/konflux-ci/build-definitions
        - name: revision
          value: main
        - name: pathInRepo
          value: task/fbc-fips-check-matrix-based-oci-ta/0.1/fbc-fips-check-matrix-based-oci-ta.yaml
    params:
      - name: BUCKETS_ARTIFACT
        value: $(tasks.fbc-fips-prepare.results.BUCKETS_ARTIFACT)
      - name: MAX_PARALLEL
        value: "2"
```

**How it works**: The prepare task creates buckets and returns BUCKET_INDICES — e.g. `["4.18-0","4.18-1","4.18-2"]` for a base-image fragment targeting 4.18, or `["4.18-0","4.18-1","4.19-0","4.19-1"]` for a binaryless fragment targeting both. Matrix expansion then creates one parallel fbc-fips-check TaskRun per entry, each scanning its bucket with its own OCP version's check-payload exception set.
