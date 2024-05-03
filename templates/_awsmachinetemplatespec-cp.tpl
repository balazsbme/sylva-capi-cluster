{{ define "AWSMachineTemplateSpec-CP" }}
instanceType: t3a.large
iamInstanceProfile: "control-plane.cluster-api-provider-aws.sigs.k8s.io"
sshKeyName: capi-server
ami:
 id: ami-05a64c4151d99b765
subnet:
 filters:
   - name: availability-zone-id
     values:
     - euw3-az1
     - euw3-az2
   - name: tag:Name
     values:
     - kadm-ctrlp-subnet-0
     - kadm-ctrlp-subnet-1
{{ end }}
