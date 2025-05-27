#!/usr/bin/env bash

usage() {
    cat << EOF
Usage: $0 -j JOB_ID [-u URI] [-d DIR]

This script compares two versions of sylva-capi-cluster by comparing each pair of manifests generated using the helm template command.
The local version is compared to the one corresponding to the commit or branch provided via the --ref argument.
The values files used are either supplied locally through the --dir (a values.yaml file per directory) argument, or downloaded from the artifacts of a sylva-core CI job via the --job_id argument
A markdown report is generated in the output directory: report.md

example:
    $0 -j 10097374981 --bmh

    $0 -d charts/sylva-capi-cluster/test-values

-r, --ref           Commit or Branch to checkout as reference
-d, --dir           Folder to search values from.
-u, --uri           Full artifact URL for download. Will be parsed to owner/repo/artifact string. Required if -j is not specified.
-p, --project_path  Project ID. Defaults to 42451983
-j, --job_id        Job ID. Required.
-o, --output        Output folder.
-b, --bmh           Use baremetal host values

\$GITLAB_TOKEN        For private projects, an access token with 'read_api' scope is to be provided through GITLAB_TOKEN variable.
EOF
    exit 1
}

while [[ $# -gt 0 ]]
do
    key="$1"
    case "${key}" in
        -r|--ref)
            COMMIT_OR_BRANCH="${2}"
            shift
            ;;
        -u|--uri)
            URI="${2}"
            shift
            ;;
        -p|--project_id)
            PROJECT_ID="${2}"
            shift
            ;;
        -j|--job_id)
            JOB_ID="${2}"
            shift
            ;;
        -d|--dir)
            TEST_VALUES_DIR="${2}"
            shift
            ;;
        -o|--output)
            OUTPUT_DIR="${2}"
            shift
            ;;
        -b|--bmh)
            BMH="-bmh"
            ;;
        *)
            # unknown option
            usage
            ;;
    esac
    shift
done

: ${PROJECT_ID:="42451983"}
: ${OUTPUT_DIR:=".output"}
: ${COMMIT_OR_BRANCH:="main"}

if [[ -z ${URI} ]] && [[ -z ${JOB_ID} ]] && [[ -z ${TEST_VALUES_DIR} ]]
then
    usage
    exit
fi

function clean {
    FILE=$1

    # sort keys and remove comments
    yq -i '. | sort_keys(..) | ... comments=""' "$FILE"

    # remove sha1 from resource name
    yq -i '. | select(.kind == "OpenStackMachineTemplate" or .kind == "RKE2ConfigTemplate" or .kind == "DockerMachineTemplate" or .kind == "KubeadmConfigTemplate" or .kind == "OpenshiftAssistedConfigTemplate" or .kind == "Metal3DataTemplate" or .kind == "Metal3MachineTemplate" or .kind == "VSphereMachineTemplate" or .kind == "CK8sConfigTemplate").metadata.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

    # remove sha1 from machinedeployment
    yq -i '. | select(.kind == "MachineDeployment").spec.template.spec.bootstrap.configRef.name |= sub("-[a-zA-Z0-9]*$", "-SHA1") | select(.kind == "MachineDeployment").spec.template.spec.infrastructureRef.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

    # remove sha1 from RKE2ControlPlane
    yq -i '. | select(.kind == "RKE2ControlPlane").spec.machineTemplate.infrastructureRef.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

    # remove sha1 from KubeadmControlPlane
    yq -i '. | select(.kind == "KubeadmControlPlane").spec.machineTemplate.infrastructureRef.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

    # remove sha1 from OpenshiftAssistedControlPlane
    yq -i '. | select(.kind == "OpenshiftAssistedControlPlane").spec.machineTemplate.infrastructureRef.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

    # remove sha1 from Metal3MachineTemplate
    yq -i '. | select(.kind == "Metal3MachineTemplate").spec.template.spec.dataTemplate.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

    # remove useless quote on annotation
    sed -i -e 's#"helm.sh/resource-policy"#helm.sh/resource-policy#g' "$FILE"
}

function prepare {
    FILE=$1
    DST_DIR=$2
    clean "$FILE"

    # extract resources in dedicated files to ease comparing and troubleshoot
    cat "$FILE" | yq e '. | select(.metadata | has("namespace")) | .apiVersion + " " + .kind + " " + .metadata.namespace + " " + .metadata.name' | grep -v -e "---" | while read -r line; do
        API_VERSION=$(echo "$line" | cut -d" " -f1)
        KIND=$(echo "$line" | cut -d" " -f2)
        NAMESPACE=$(echo "$line" | cut -d" " -f3)
        NAME=$(echo "$line" | cut -d" " -f4)

        cat "$FILE" | yq e '. | select(.apiVersion == "'$API_VERSION'" and .kind == "'$KIND'" and .metadata.namespace == "'$NAMESPACE'" and .metadata.name == "'$NAME'")' > "${DST_DIR}/$KIND-$NAMESPACE-$NAME.yaml"
    done
}

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

function compare {
    NAME=$1
    VALUES_DIR=$2
    REF_DIR=$3
    NEW_DIR=$4
    REF=$5
    NEW=$6

    # Perform the comparison
    DIFF_OUTPUT=$(diff -r -U 3 "$REF_DIR" "$NEW_DIR")

    echo -e "\n┌── $NAME ───────"
    if [ -z "$DIFF_OUTPUT" ]; then
        echo -e "│${GREEN}Succeeded.${NC}"
    else
        echo -e "│${RED}Failed.${NC}"
        echo "$DIFF_OUTPUT" | sed -e 's#^#│\t#g'

        echo "- $NAME" >> $OUTPUT_DIR/$NAME/report.md
        echo "  \`\`\`diff" >> $OUTPUT_DIR/$NAME/report.md
        echo "$DIFF_OUTPUT" | sed -e "s#$REF_DIR#$COMMIT_OR_BRANCH#g" -e "s#$NEW_DIR#local#g" | sed -e 's#^#  #g' >> $OUTPUT_DIR/$NAME/report.md
        echo "  \`\`\`" >> $OUTPUT_DIR/$NAME/report.md
        echo "" >> $OUTPUT_DIR/$NAME/report.md
    fi
    echo -e "└────────────────"
}

REF_CODEBASE=$(mktemp -d)
echo "--- Cloning repository..."
git clone -q https://gitlab.com/sylva-projects/sylva-elements/helm-charts/sylva-capi-cluster "$REF_CODEBASE"
WORK_DIR=$(pwd)
cd "$REF_CODEBASE" && git checkout -q "$COMMIT_OR_BRANCH" || exit
cd "$WORK_DIR"
helm dependencies update "$REF_CODEBASE/charts/sylva-capi-cluster" 1> /dev/null

echo "--- Update dependencies..."
helm dependencies update charts/sylva-capi-cluster 1> /dev/null

if [[ -n ${URI} ]] || [[ -n ${JOB_ID} ]]
then
    : ${URI:="https://gitlab.com/api/v4/projects/${PROJECT_ID}/jobs/${JOB_ID}/artifacts/management-cluster-dump/sylva-capi-cluster${BMH}-helm-release-values.yaml"}
    echo "--- Values from $URI"

    TEST_VALUES_DIR=$(mktemp -d)

    curl -s -H "PRIVATE-TOKEN: ${GITLAB_TOKEN}" -L "${URI}" --output "${TEST_VALUES_DIR}/values.yaml"
    sed -i -e '1d' "${TEST_VALUES_DIR}/values.yaml"
    # remove capo.clouds_yaml if capi_providers.infra_provider != 'capo'
    yq -i 'del(. | select(.capi_providers.infra_provider != "capo").capo.clouds_yaml)' "${TEST_VALUES_DIR}/values.yaml"
fi

for VALUES_DIR in $(find "$TEST_VALUES_DIR" -type f -name "*.yaml" -exec dirname {} \; | sort | uniq); do
    if [ -d "$VALUES_DIR" ]; then
        NAME="${JOB_ID:-$VALUES_DIR}"
        REF="$OUTPUT_DIR/$NAME/$COMMIT_OR_BRANCH.yaml"
        NEW="$OUTPUT_DIR/$NAME/local.yaml"
        REF_DIR=$OUTPUT_DIR/$NAME/$COMMIT_OR_BRANCH
        NEW_DIR=$OUTPUT_DIR/$NAME/local

        rm -rf "$OUTPUT_DIR/$NAME"
        mkdir -p "$REF_DIR"
        mkdir -p "$NEW_DIR"

        cp "$VALUES_DIR/values.yaml" "$OUTPUT_DIR/$NAME/values.yaml"

        helm template cluster "$REF_CODEBASE/charts/sylva-capi-cluster" --values "$VALUES_DIR/values.yaml" 2> >(sed -e 's#^#│\t#g') > "$REF"
        helm template cluster charts/sylva-capi-cluster --values "$VALUES_DIR/values.yaml" 2> >(sed -e 's#^#│\t#g') > "$NEW"

        prepare "$REF" "$REF_DIR"
        prepare "$NEW" "$NEW_DIR"
        compare "$NAME" "$VALUES_DIR" "$REF_DIR" "$NEW_DIR" "$REF" "$NEW"
    fi
done

echo -e "\n--- Cleaning up..."
rm -rf "$REF_CODEBASE"

if [[ -n ${URI} ]] || [[ -n ${JOB_ID} ]]
then
    rm -rf "$TEST_VALUES_DIR"
fi
