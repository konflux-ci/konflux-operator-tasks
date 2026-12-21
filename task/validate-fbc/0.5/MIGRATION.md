# Migration from 0.4 to 0.5

## What Changed

`validate-fbc` 0.5 calls `operator-foundry fbc validate` for the fragment image.
Versions come from `dev.konflux-ci.fbc.openshift.versions`, then from
`com.redhat.fbc.openshift.version`, then from the parent image tag.
`opm` is taken from the task image.

0.5 does not yet write `RENDERED_CATALOG_DIGEST` or run the related-image
mediaType check from 0.4. Those results stay on 0.3 and 0.4 until the
operator-foundry checks produce them.

## Action from Users

Leave `fbc-builder` on its current `validate-fbc` bundle. Do not retarget a
pipeline at 0.5 until `fbc validate` writes the catalog result the pruning
check reads.

There is no migration script. Pipelines keep the bundle they already pin.

The task image is the current `operator-foundry:0.1` pin used by `validate-fbc` 0.4.
Bump that digest after the label and allowlist change is published in the image.
Until then, `fbc validate` in the pinned image still reads only
`dev.konflux-ci.fbc.openshift.versions` and always checks the parent allowlist.
