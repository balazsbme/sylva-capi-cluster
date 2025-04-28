## General Functionality Overview

The `sylva-capi-cluster-base` Helm chart provides an abstraction for generating Cluster API resources through named templates that generate basic resources and a set of overlays dependent on infrastructure and/or bootstrap.


This library chart is used by a "final" Helm chart that will actually generate resources.
The `sylva-capi-cluster` Helm chart is such a chart, but people outside Sylva upstream project might creates other ones, e.g. to use Cluster API providers not supported upstream in Sylva.

Two named templates act as entrypoints, to be called from the Helm chart that uses `sylva-capi-cluster-base` as a library:

- `controlplane`: generate the resources of the control plane,
- `machinedeployments`: generate the resources of worker nodes (in case of machine deployments).

These two named templates are the only one actually generating resources, they call other named templates, in particular templates which are defined for Cluster API infra providers and bootstrap providers.


The general pattern used here is that the top-level named templates (`controlplane`, `machinedeployments`) construct the top-level generic ClusterAPI objects (`Cluster`, `MachineDeployments`) and then, based on `.Values.capi_providers.infra_provider` and
`.Values.capi_providers.bootstrap_provider`, will call additional "overlay" named templates that are defined for each infra and bootstrap provider and that either **create** the resources specific to these providers, or enrich the definitions for the generic resources.

Most "overlay" named template work in the same way: a named template taking an object parameter that carries the context and returning a YAML file that will be merged with previous layers.

For example, the ControlPlane resource is constructed from three layers:

- A named template `ControlPlaneResourceBase` that defines the basic object
- A layer provided by the bootstrap via the overlay named template `controlplane-resource-overlay`
- A layer provided by the infrastructure via the overlay named template `controlplane-resource-overlay`

These three overlays are merged in this order, using the named template `power-merge`, which allows for fine-grained control over how the merge is performed through a DSL (Please refer to the documentation of this named template for more information).

The overlays are always merged in same order : base + infrastructure + bootstrap but for the control plane and the config template: base + bootstrap + infrastructure

There are also some specific overlays:

- `additional-resources`: to add additional resources
- `machinetemplate-name-spec-preprocess`: to clean spec before evaluating sha1 for machinetemplate name computation
- `post-controlplane-resource`: to apply post treatment on controlplane resource (to convert dict as list for example)
- `post-configtemplate-resource`: to apply post treatment on configtemplate resource (to convert dict as list for example)


For simplicity reasons, this library provides the implementation of the bootstrap/control-plane and infrastructure that are supported by Sylva upstream.

Some of the overlays apply to **Kubernetes resources** (`<infra>Cluster`, `<bootstrap>Config`, `<cp>ControlPlane`, `MachineDeployment`), and some overlays apply to internal sylva-capi-cluster objects that are derived from Helm values (the `controlplande-def` and `machinedeployment-def` mentioned below will be applied on the objects coming from the Helm values  respectively under  `control_plane`, and under `machine_deployment_defaults`/`machine_deployments.xx`).

## Infrastructure provider

An implementation for a Cluster API infrastructure provider is primarily declared by the definition of a `xxx-infra-provider` named template  which provides pointers to the different "overlay" named templates that matter for this infrastructure provider.

This named template must return an object with the following properties:

- `cluster-kind` (mandatory)               : _kind_ of the `Cluster` resource (ex: `DockerCluster`)
- `machinetemplate-kind` (mandatory)       : _kind_ of the `MachineTemplate` resource (ex: `DockerMachineTemplate`)
- `controlplane`
  - `controlplane-def-overlay`             : _named_template_(.) specialize the `controlplande-def` object
  - `cluster-resource-overlay`             : _named_template_(., `controlplane-def`) specialize the cluster resource
  - `x-cluster-resource-overlay`           : _named_template_(., `controlplane-def`) specialize the <cluster-kind> cluster resource
  - `additional-resources`                 : _named_template_(., `controlplane-def`) provide additional resources  (ex: secrets)
    - the group has to be tested accordingly (base, cluster-resources, baremetal-hosts)
  - `machinetemplate-resource-overlay`     : _named_template_(., `controlplane-def`) specialize the <machinetemplate-kind> machinetemplate resource
  - `machinetemplate-name-spec-preprocess` : _named_template_(`machinetemplate.spec`) clean machinetemplate spec to checksum it for building machinetemplate name
  - `controlplane-resource-overlay`        : _named_template_(., `controlplane-def`) specialize the <controlplane-kind> controlplane resource
- `machinedeployment`
  - `machinedeployment-def-overlay`        : _named_template_(.) specialize the `machinedeployment-def` object
  - `additional-resources`                 : _named_template_(., `machinedeployment-def`) provide additional resources  (ex: secrets)
  - `machinetemplate-resource-overlay`     : _named_template_(., `machinedeployment-def`) specialize the <machinetemplate-kind> machinetemplate resource
  - `machinetemplate-name-spec-preprocess` : _named_template_(`machinetemplate.spec`) clean machinetemplate spec to checksum it for building machinetemplate name
  - `configtemplate-resource-overlay`      : _named_template_(., `machinedeployment-def`) specialize the <configtemplate-kind> configtemplate resource
  - `machinedeployment-resource-overlay`   : _named_template_(., `machinedeployment-def`) specialize the machinedeployment resource

## Bootstrap - Controlplane provider

An implementation for a Cluster API bootstrap/control-plane provider is primarily declared by the definition of a `xxx-bootstrap-cp-provider` named template  which provides pointers to the different "overlay" named templates that matter for this bootstrap/control-plane provider.

This named template must return an object with the following properties:

- `controlplane-kind` (mandatory)          : _kind_ of the `ControlPlane` resource
- `configtemplate-kind` (mandatory)        : _kind_ of the `ConfigTemplate` resource
- `controlplane`
  - `controlplane-def-overlay`             : _named_template_(.) specialize the `controlplane-def` object
  - `cluster-resource-overlay`             : _named_template_(., `controlplane-def`) specialize the cluster resource
  - `x-cluster-resource-overlay`           : _named_template_(., `controlplane-def`) specialize the <cluster-kind> cluster resource
  - `additional-resources`                 : _named_template_(., `controlplane-def`) provide additional resources  (ex: secrets)
  - `controlplane-resource-overlay`        : _named_template_(., `controlplane-def`) specialize the <controlplane-kind> controlplane resource
  - `post-controlplane-resource`           : _named_template_(`controlplane_resource`) can overwrite controlplane resource (like transforming dict to list)
- `machinedeployment`
  - `machinedeployment-def-overlay`        : _named_template_(.) specialize the `machinedeployment-def` object
  - `additional-resources`                 : _named_template_(., `machinedeployment-def`) provide additional resources  (ex: secrets)
  - `configtemplate-resource-overlay`      : _named_template_(., `machinedeployment-def`) specialize the <configtemplate-kind> configtemplate resource
  - `post-configtemplate-resource`         : _named_template_(`configtemplate_resource`) can overwrite configtemplate resource (like transforming dict to list)
  - `machinedeployment-resource-overlay`   : _named_template_(., `machinedeployment-def`) specialize the machinedeployment resource
