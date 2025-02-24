## General Functionality Overview

The `sylva-capi-cluster-base` project provides an abstraction for generating CAPI resources through named templates that generate basic resources and a set of overlays dependent on infrastructure and/or bootstrap.

Two named template act as entrypoints :

- `controlplane`: generate the resources of the control plane,
- `machinedeployments`: generate the resources of worker nodes (in case of machine deployments).

Most overlays work in the same way: a named template taking an object parameter that carries the context and returning a YAML file that will be merged with previous layers.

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

This project exposes these functions as a Helm library, allowing new infrastructures and bootstraps to be added by writing a Helm chart that depends on it.

For simplicity reasons, this library provides the implementation of different bootstraps and infrastructure.

## Infrastructure provider

A custom infrastructure is provided throw a named template `xxx-infra-provider` which provide a set of resources overlays.

This named template must return an object with the following properties:

- `cluster-kind`*                          : _kind_ of the `Cluster` resource (ex: `DockerCluster`) [*: mandatory]
- `machinetemplate-kind`*                  : _kind_ of the `MachineTemplate` resource (ex: `DockerMachineTemplate`) [*: mandatory]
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

## Bootstrap provider

A custom bootstrap is provided throw a named template `xxx-bootstrap-provider` which provide a set of resources overlays.

This named template must return an object with the following properties:

- `controlplane-kind`*                     : _kind_ of the `ControlPlane` resource [*: mandatory]
- `configtemplate-kind`*                   : _kind_ of the `ConfigTemplate` resource [*: mandatory]
- `controlplane`
  - `controlplane-def-overlay`             : _named_template_(.) specialize the `controlplande-def` object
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
