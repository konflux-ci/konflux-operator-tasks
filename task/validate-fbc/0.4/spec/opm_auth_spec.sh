#!/usr/bin/env bash

eval "$(shellspec - -c) exit 1"

# Run the auth selection from the task with the base-image metadata supplied
# by inspect-image. Print the registry seen by the related-image helper.
auth_registry() (
    unset OPM_RENDER_AUTH_REGISTRY
    local task_path=validate-fbc.yaml
    [[ -f "$task_path" ]] || task_path="../$task_path"
    local fixtures script
    fixtures=$(mktemp -d) || return 1
    trap 'rm -rf "$fixtures"' EXIT
    printf '%s' "$1" > "$fixtures/base_image"
    BASE_IMAGE_INSPECT="$fixtures/inspect.json"
    jq -n --arg version "$2" '{Labels: {version: $version}}' > "$BASE_IMAGE_INSPECT"

    script=$(yq -r '.spec.steps[] | select(.name == "extract-and-validate").script' "$task_path" |
        sed -n '/^base_ref=/,/^$/p')
    [[ -n "$script" ]] || return 1
    eval "${script//\/shared\/base_image/$fixtures\/base_image}" || return 1
    printf '%s' "${OPM_RENDER_AUTH_REGISTRY:-default}"
)

Describe "legacy opm registry auth"
    Parameters
        "registry/base:v4.12@sha256:abc" "4.12" quay.io
        "registry/base:v4.13" "" quay.io
        "registry/base@sha256:abc" "4.12.0" quay.io
        "registry/base:v4.14@sha256:abc" "4.14" default
        "registry/base:v4.120" "" default
    End
    It "selects the registry for $1 (version label '$2')"
        When call auth_registry "$1" "$2"
        The output should equal "$3"
        The status should be success
    End
End
