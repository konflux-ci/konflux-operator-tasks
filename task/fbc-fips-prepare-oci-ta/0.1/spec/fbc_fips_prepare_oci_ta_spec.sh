#!/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

eval "$(shellspec - -c) exit 1"

task_path=fbc-fips-prepare-oci-ta.yaml
if [[ -f "../${task_path}" ]]; then
    task_path="../${task_path}"
fi

cleanup=()
trap 'rm -rf "${cleanup[@]}"' EXIT

tekton_home=$(mktemp -d) && cleanup+=("${tekton_home}")
results_dir=$(mktemp -d) && cleanup+=("${results_dir}")
workdir=$(mktemp -d) && cleanup+=("${workdir}")

fake_bin=$(mktemp -d) && cleanup+=("${fake_bin}")
export PATH="${fake_bin}:${PATH}"

# Minimal utils.sh stub so fetch_size can source it without error
mock_utils=$(mktemp --tmpdir mock_utils_XXXXXXXXXX.sh) && cleanup+=("${mock_utils}")
cat > "${mock_utils}" << 'MOCK_EOF'
get_image_registry_and_repository() { echo "registry.redhat.io/test/image"; }
get_image_mirror_list() { printf ''; }
replace_image_pullspec() { echo "$1"; }
MOCK_EOF

# Default skopeo mock: returns valid layer data
cat > "${fake_bin}/skopeo" << 'EOF'
#!/bin/bash
if [ "${MOCK_SKOPEO_EMPTY:-}" = "true" ]; then
  exit 0
fi
echo '{"LayersData": [{"Size": 1048576}]}'
EOF
chmod +x "${fake_bin}/skopeo"

extract_script() {
  local step_name="$1"
  local script
  script="$(mktemp --tmpdir script_XXXXXXXXXX.sh)"
  yq -r ".spec.steps[] | select(.name == \"${step_name}\").script" "${task_path}" > "${script}"

  sed -i "s|\. /utils\.sh|source ${mock_utils}|g" "${script}"
  sed -i 's|$(results.BUCKET_INDICES.path)|'"${results_dir}"'/BUCKET_INDICES|g' "${script}"
  sed -i 's|$(results.TOTAL_IMAGES.path)|'"${results_dir}"'/TOTAL_IMAGES|g' "${script}"
  sed -i "s|/tekton/home/|${tekton_home}/|g" "${script}"
  sed -i "s|/var/workdir/buckets|${workdir}/buckets|g" "${script}"

  chmod +x "${script}"
  echo "${script}"
}

split_script="$(extract_script split-into-buckets)"
cleanup+=("${split_script}")

setup_split_test() {
  rm -rf "${tekton_home:?}"/*
  rm -rf "${workdir:?}/buckets"
  rm -f "${results_dir:?}"/*
}

Describe "step split-into-buckets: no images"
  export NUM_BUCKETS=4
  export SIZE_FETCH_PARALLEL=2

  BeforeEach setup_split_test

  It "reports no images file found when unique_related_images.txt is absent"
    When call "${split_script}"
    The output should include "No images file found"
    The status should be success
  End

  It "creates exactly one empty bucket when no images file exists"
    "${split_script}" > /dev/null 2>&1
    When run ls "${workdir}/buckets/"
    The output should include "bucket-0.txt"
    The status should be success
  End

  It "writes BUCKET_INDICES result of [\"0\"] when no images file exists"
    "${split_script}" > /dev/null 2>&1
    When run cat "${results_dir}/BUCKET_INDICES"
    The output should equal '["0"]'
    The status should be success
  End

  It "writes TOTAL_IMAGES result of 0 when no images file exists"
    "${split_script}" > /dev/null 2>&1
    When run cat "${results_dir}/TOTAL_IMAGES"
    The output should equal "0"
    The status should be success
  End
End

Describe "step split-into-buckets: image distribution"
  export NUM_BUCKETS=4
  export SIZE_FETCH_PARALLEL=2

  BeforeEach setup_split_test

  It "reports total image count"
    echo 'img1 img2 img3' > "${tekton_home}/unique_related_images.txt"
    When call "${split_script}"
    The output should include "Total images: 3"
    The status should be success
  End

  It "does not create more buckets than images (2 images, 4 configured)"
    echo 'img1 img2' > "${tekton_home}/unique_related_images.txt"
    "${split_script}" > /dev/null 2>&1
    When run cat "${results_dir}/BUCKET_INDICES"
    The output should equal '["0","1"]'
    The status should be success
  End

  It "creates as many buckets as images when fewer images than NUM_BUCKETS"
    echo 'img1 img2 img3' > "${tekton_home}/unique_related_images.txt"
    "${split_script}" > /dev/null 2>&1
    When run cat "${results_dir}/BUCKET_INDICES"
    The output should equal '["0","1","2"]'
    The status should be success
  End

  It "creates NUM_BUCKETS buckets when images >= NUM_BUCKETS"
    echo 'img1 img2 img3 img4 img5' > "${tekton_home}/unique_related_images.txt"
    "${split_script}" > /dev/null 2>&1
    When run cat "${results_dir}/BUCKET_INDICES"
    The output should equal '["0","1","2","3"]'
    The status should be success
  End

  It "writes correct TOTAL_IMAGES result"
    echo 'img1 img2 img3' > "${tekton_home}/unique_related_images.txt"
    "${split_script}" > /dev/null 2>&1
    When run cat "${results_dir}/TOTAL_IMAGES"
    The output should equal "3"
    The status should be success
  End

  It "places every image in exactly one bucket"
    echo 'img1 img2 img3' > "${tekton_home}/unique_related_images.txt"
    "${split_script}" > /dev/null 2>&1
    When run bash -c "cat ${workdir}/buckets/bucket-*.txt | sort"
    The output should include "img1"
    The output should include "img2"
    The output should include "img3"
    The status should be success
  End
End

Describe "step split-into-buckets: metadata propagation"
  export NUM_BUCKETS=2
  export SIZE_FETCH_PARALLEL=2

  BeforeEach setup_split_test

  It "copies bundle_image_map.json to buckets when it exists"
    echo 'img1 img2' > "${tekton_home}/unique_related_images.txt"
    echo '{"bundle-a.v1.0.0": ["img1"]}' > "${tekton_home}/bundle_image_map.json"
    "${split_script}" > /dev/null 2>&1
    When run cat "${workdir}/buckets/bundle_image_map.json"
    The output should include "bundle-a.v1.0.0"
    The status should be success
  End

  It "copies target_ocp_version.txt to buckets when it exists"
    echo 'img1' > "${tekton_home}/unique_related_images.txt"
    echo "4.16" > "${tekton_home}/target_ocp_version.txt"
    "${split_script}" > /dev/null 2>&1
    When run cat "${workdir}/buckets/target_ocp_version.txt"
    The output should equal "4.16"
    The status should be success
  End

  It "copies test_output.txt to buckets when it exists (error propagation)"
    echo 'img1' > "${tekton_home}/unique_related_images.txt"
    echo '{"result":"ERROR"}' > "${tekton_home}/test_output.txt"
    "${split_script}" > /dev/null 2>&1
    When run cat "${workdir}/buckets/test_output.txt"
    The output should include "ERROR"
    The status should be success
  End
End

Describe 'step split-into-buckets: size fetch guard (${size:-0} fix)'
  export NUM_BUCKETS=1
  export SIZE_FETCH_PARALLEL=1

  BeforeEach setup_split_test

  It "succeeds when skopeo returns no output (empty size guard prevents integer error)"
    # skopeo exits 0 with no stdout → jq reads empty stdin → size=""
    # Without ${size:-0}: [ "" -gt 0 ] fails with 'integer expression expected'
    # With ${size:-0}: [ "0" -gt 0 ] is false, falls through cleanly
    echo 'img1' > "${tekton_home}/unique_related_images.txt"
    export MOCK_SKOPEO_EMPTY=true
    When call "${split_script}"
    The output should include "Done!"
    The status should be success
    The error should not include "integer expression expected"
  End
End
