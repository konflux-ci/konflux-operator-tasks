## The version label is invalid

The label value must be a non-empty JSON array of versions, such as `["v4.18","v4.19"]`. Each entry is `4.Y` or `v4.Y`. An empty array, a plain string, or a bad entry fails the task. Fix the label on the fragment image and rebuild.

## The parent image is not allowed

This check still runs when the fragment has no version label, and when a label lists a version older than 4.15. The parent must be an `ose-operator-registry` image from the allowlist in `USAGE.md`.

A label whose versions are all 4.15 or newer does not use this check.

## Bundled opm is missing

The command selects `/usr/local/bin/opm-v<highest>` from the task image, using the highest OpenShift version in the list. A missing file is an error from the tooling. The task does not unpack `opm` from the parent image.
