# fbc-fips-prepare-oci-ta task (0.2, binaryless multi-version)

This is the prepare task for `fbc-fips-check-matrix-based-oci-ta` (0.2). Together they provide the same FIPS compliance checking functionality as the standalone `fbc-fips-check-oci-ta` (0.2, binaryless), but with parallel processing support.

This is the **binaryless** variant: the target OCP versions are read from the `com.redhat.fbc.openshift.version` label of the FBC fragment (a **list** of versions), rather than being derived from a base image. Each targeted OCP version is processed independently - unreleased operator bundles are resolved against that version's index and the surviving relatedImages are grouped **per version**. The images are then split into buckets per version and emitted as a flat `BUCKET_IDS` list, so that every branch of the check task's matrix has work to do.

Binaryless FBC fragments are only permitted for OCP versions >= v4.15.

In order to resolve unreleased image pullspecs, this task expects an ImageDigestMirrorSet file located at `.tekton/images-mirror-set.yaml` of your FBC fragment git repo. It should map unreleased `registry.redhat.io` pullspecs of relatedImages to their valid quay.io pullspecs. If the ImageDigestMirrorSet is not provided, the task will attempt to process the `registry.redhat.io` pullspecs as is and might fail.

## Why per-version buckets?

A FIPS scan is version-dependent: `check-payload` applies a per-OCP-version exception list (via `-V=<version>`). The same image can therefore pass for one OCP version and fail for another, so the dedupe key is `(image, version)`, not `image`. Each bucket belongs to exactly one OCP version, and the check task scans it with that version's `-V`.

## Parameters
|name|description|default value|required|
|---|---|---|---|
|SOURCE_ARTIFACT|The Trusted Artifact URI pointing to the artifact with the application source code||true|
|image-digest|Image digest to scan||true|
|image-url|Image URL||true|
|image-mirror-set-path|Path to the image mirror set file.|.tekton/images-mirror-set.yaml|false|
|ociStorage|The OCI repository where the Trusted Artifacts are stored||true|
|NUM_BUCKETS|Maximum number of buckets to create **per OCP version**|1|false|
|SIZE_FETCH_PARALLEL|Number of parallel image size fetches for load balancing|5|false|

## Results
|name|description|
|---|---|
|BUCKETS_ARTIFACT|OCI reference to buckets artifact|
|BUCKET_IDS|Array of work items for matrix expansion, each `"<ocp-version>-<bucket-index>"`, e.g. `["4.18-0","4.18-1","4.19-0"]`|
|TOTAL_IMAGES|Total number of `(image, version)` pairs to scan|

## Additional info

### Bucket file layout
Each bucket is a file named `bucket-<version>-<index>.txt` inside the buckets artifact (e.g. `bucket-4.18-0.txt`). Every entry in `BUCKET_IDS` is one of these filenames with the `bucket-` prefix and `.txt` suffix removed, so the check task resolves its bucket from its bucket ID with no lookup table. Metadata files (`related-images-map.txt`, `images_processed.txt`, and `test_output.txt` for error propagation) are copied alongside the buckets. A per-bucket OCP version file is intentionally **not** written - each check branch derives its version from its bucket ID.

### Load Balancing Strategy
Image sizes are fetched once for the union of every version's relatedImages (the same image routinely appears under several versions, and inspecting it once per version would repeat the registry calls for no benefit). Within each version, images are then distributed across that version's buckets:

1. Fetch image sizes in parallel (controlled by `SIZE_FETCH_PARALLEL`), falling back to mirrors
2. Estimate any image whose size could not be determined at the median of the known sizes, so an uninspectable image is not treated as weightless
3. Sort images by size (largest first)
4. Greedily assign each image to the lightest bucket, breaking ties on image count so equally weighted buckets fill round-robin

### Bucket counts
`NUM_BUCKETS` is the maximum number of buckets per version, capped at that version's image count. Versions are sized independently - a version with one image gets one bucket while another gets the full `NUM_BUCKETS`.

### Error propagation
If extraction fails (e.g. the FBC fragment cannot be rendered, or the label has no valid OCP versions), the error is written to `test_output.txt` and a single sentinel bucket (`BUCKET_IDS=["none-0"]`) is emitted so one check worker runs and reports the error in its `TEST_OUTPUT` result. The sentinel is required because a matrix over an empty array skips the check task entirely, leaving the pipeline with no `TEST_OUTPUT` at all.

### Usage Example
Use together with `fbc-fips-check-matrix-based-oci-ta` (0.2). The check task fans out a matrix over `BUCKET_IDS`:

```yaml
tasks:
  - name: fbc-fips-prepare
    taskRef:
      name: fbc-fips-prepare-oci-ta   # 0.2
    params:
      - name: SOURCE_ARTIFACT
        value: $(tasks.clone-repository.results.SOURCE_ARTIFACT)
      - name: image-digest
        value: $(tasks.build-image-index.results.IMAGE_DIGEST)
      - name: image-url
        value: $(tasks.build-image-index.results.IMAGE_URL)
      - name: ociStorage
        value: $(params.output-image)
      - name: NUM_BUCKETS
        value: "2"

  - name: fbc-fips-check
    runAfter:
      - fbc-fips-prepare
    matrix:
      params:
        - name: BUCKET_ID
          value: $(tasks.fbc-fips-prepare.results.BUCKET_IDS[*])
    taskRef:
      name: fbc-fips-check-matrix-based-oci-ta   # 0.2
    params:
      - name: BUCKETS_ARTIFACT
        value: $(tasks.fbc-fips-prepare.results.BUCKETS_ARTIFACT)
      - name: MAX_PARALLEL
        value: "2"
```

**How it works**: The prepare task returns `BUCKET_IDS` (e.g. `["4.18-0","4.18-1","4.19-0"]`), one entry per bucket that received at least one image. The matrix creates one parallel TaskRun per entry, each scanning its bucket with its own `-V=<version>`.

### Fan-out size
`BUCKET_IDS` is built after assignment, from the bucket files that actually received images, so the fan-out matches the real work and is robust to a bucket that ends up empty for any reason. For versions resolving 9, 7, 2 and 1 images with `NUM_BUCKETS=4`, that is 11 branches with none idle.
