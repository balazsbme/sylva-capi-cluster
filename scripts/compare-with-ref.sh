#!/usr/bin/env bash

# Check if the required arguments are passed
if [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ]; then
    echo "Usage: $0 <commit_or_branch> <test_values_dir> <output_dir>"
    exit 1
fi

COMMIT_OR_BRANCH="$1"
TEST_VALUES_DIR="$2"
OUTPUT_DIR="$3"

function clean {
    FILE=$1

    # sort keys and remove comments
    yq -i '. | sort_keys(..) | ... comments=""' "$FILE"

    # remove sha1 from resource name
    yq -i '. | select(.kind == "OpenStackMachineTemplate" or .kind == "RKE2ConfigTemplate" or .kind == "DockerMachineTemplate" or .kind == "KubeadmConfigTemplate" or .kind == "OpenshiftAssistedConfigTemplate" or .kind == "Metal3DataTemplate" or .kind == "Metal3MachineTemplate" or .kind == "VSphereMachineTemplate").metadata.name |= sub("-[a-zA-Z0-9]*$", "-SHA1")' "$FILE"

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
    VALUES_DIR=$1
    REF_DIR=$2
    NEW_DIR=$3
    REF=$4
    NEW=$5

    # Perform the comparison
    DIFF_OUTPUT=$(diff -r --side-by-side --suppress-common-lines "$REF_DIR" "$NEW_DIR")

    if [ -z "$DIFF_OUTPUT" ]; then
        echo -e "│${GREEN}Succeeded.${NC}"
    else
        echo -e "│${RED}Failed.${NC}"
        echo "$DIFF_OUTPUT" | sed -e 's#^#│\t#g'

        rm -rf "$OUTPUT_DIR/$VALUES_DIR"
        mkdir -p "$OUTPUT_DIR/$VALUES_DIR"

        cp "$REF" "$OUTPUT_DIR/$VALUES_DIR/ref.yaml"
        cp "$NEW" "$OUTPUT_DIR/$VALUES_DIR/new.yaml"
        mv "$REF_DIR" "$OUTPUT_DIR/$VALUES_DIR/ref"
        mv "$NEW_DIR" "$OUTPUT_DIR/$VALUES_DIR/new"
    fi
}

REF_CODEBASE=$(mktemp -d)
echo "--- Cloning repository..."
git clone -q git@gitlab.com:sylva-projects/sylva-elements/helm-charts/sylva-capi-cluster.git "$REF_CODEBASE"
WORK_DIR=$(pwd)
cd "$REF_CODEBASE" && git checkout -q "$COMMIT_OR_BRANCH" && cd "$WORK_DIR"
helm dependencies update "$REF_CODEBASE/charts/sylva-capi-cluster"

for VALUES_DIR in $(find "$TEST_VALUES_DIR" -type f -name "*.yaml" -exec dirname {} \; | sort | uniq); do
    if [ -d "$VALUES_DIR" ]; then
        REF=$(mktemp)
        NEW=$(mktemp)
        REF_DIR=$(mktemp -d)
        NEW_DIR=$(mktemp -d)

        echo -e "\n┌── $VALUES_DIR"

        helm template cluster "$REF_CODEBASE/charts/sylva-capi-cluster" --values "$VALUES_DIR/values.yaml" 2> >(sed -e 's#^#│\t#g') > "$REF"
        helm template cluster charts/sylva-capi-cluster --values "$VALUES_DIR/values.yaml" 2> >(sed -e 's#^#│\t#g') > "$NEW"

        prepare "$REF" "$REF_DIR"
        prepare "$NEW" "$NEW_DIR"
        compare "$VALUES_DIR" "$REF_DIR" "$NEW_DIR" "$REF" "$NEW"

        echo -e "└──"

        rm -rf "$REF_DIR" "$NEW_DIR" "$REF" "$NEW"
    fi
done

echo "--- Cleaning up..."
rm -rf "$REF_CODEBASE"
