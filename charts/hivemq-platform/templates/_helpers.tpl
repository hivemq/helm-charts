{{/*
Creates a qualified name, based on the release name.
Params:
- name: The custom name to append to the default prefix `hivemq-platform-operator`.
- releaseName: The .Release.Name value.
Returns:
- The resource name based on the custom name argument and on the release name with a default prefix of `hivemq-platform`.
Format: "hivemq-platform"-<custom-name>-<.Release.Name> | "hivemq-platform"-<.Release.Name>
Usage: {{ include "hivemq-platform.name" (dict "name" "my-custom-name" "releaseName" .Release.Name) }}
*/}}
{{- define "hivemq-platform.name" -}}
{{- $customName := .name }}
{{- $releaseName := .releaseName }}
{{- $prefix := "hivemq-platform" }}
{{- $name := "" }}
{{- if $customName -}}
{{- $name = printf "%s-%s-%s" $prefix $customName $releaseName }}
{{- else -}}
{{- $name = printf "%s-%s" $prefix $releaseName }}
{{- end -}}
{{- printf "%s" $name | trimAll "-" | trunc 63 | trimSuffix "-" | trim }}
{{- end -}}

{{/*
Builds a container image reference.
Params:
- repository: The image repository path.
- name:       The image name.
- tag:        The image tag.
- digest:     The optional image digest.
Usage: {{ include "hivemq-platform.image-reference" (dict "repository" .Values.image.repository "name" .Values.image.name "tag" .Values.image.tag "digest" .Values.image.digest) }}
*/}}
{{- define "hivemq-platform.image-reference" -}}
{{- if not .repository -}}
{{- fail (printf "\n`repository` is required to build the HiveMQ Platform container image reference.") -}}
{{- end -}}
{{- if not .name -}}
{{- fail (printf "\n`name` is required to build the HiveMQ Platform container image reference.") -}}
{{- end -}}
{{- printf "%s/%s" .repository .name -}}
{{- with .tag }}:{{ . }}{{- end -}}
{{- with .digest }}@{{ . }}{{- end -}}
{{- end -}}

{{/*
Returns a string containing the HiveMQ configuration ConfigMap or Secret name, depending on the `.Values.config.create` value.
It will return the default ConfigMap or Secret name for the HiveMQ Platform configuration or will reuse the ConfigMap or Secret name defined in the `.Values.config.name` if present.
Otherwise, an validation error will displayed.
Usage: {{ include "hivemq-platform.configuration-name" . }}
*/}}
{{- define "hivemq-platform.configuration-name" -}}
{{- if .Values.config.create -}}
{{- printf "%s-%s" "hivemq-configuration" .Release.Name }}
{{- else }}
    {{- if .Values.config.name -}}
    {{- printf "%s" .Values.config.name }}
    {{- else }}
        {{- $kind := .Values.config.createAs }}
        {{- fail (printf "\nHiveMQ configuration %s name cannot be empty when using an existing %s" $kind $kind) }}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Common labels.
*/}}
{{- define "hivemq-platform.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{ include "hivemq-platform.selector-labels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Selector labels.
*/}}
{{- define "hivemq-platform.selector-labels" -}}
app.kubernetes.io/name: "hivemq-platform"
app.kubernetes.io/instance: {{ .Release.Name | quote }}
{{- end -}}

{{/*
Checks whether a license is in use by the platform.
Returns:
- `true` if it's reusing an existing license created in a separate Secret or if it's creating a new one. Empty string otherwise.
Usage: {{ include "hivemq-platform.has-license" . }}
*/}}
{{- define "hivemq-platform.has-license" -}}
{{- $licenseExists := "" -}}
{{- if or (and (not .Values.license.create) .Values.license.name) .Values.license.create -}}
    {{- $licenseExists = true -}}
{{- end -}}
{{- $licenseExists -}}
{{- end -}}

{{/*
Returns the default license name for the platform.
*/}}
{{- define "hivemq-platform.default-license-name" -}}
{{- printf "%s-%s" "hivemq-license" .Release.Name }}
{{- end -}}

{{/*
Checks whether HiveMQ Data Intelligence log-based clustering is enabled.
Returns:
- `true` if the `dataIntelligence.clustering.enabled` value is set. Empty string otherwise.
Usage: {{ include "hivemq-platform.has-data-intelligence-clustering" . }}
*/}}
{{- define "hivemq-platform.has-data-intelligence-clustering" -}}
{{- $clusteringEnabled := "" -}}
{{- if ((.Values.dataIntelligence).clustering).enabled -}}
    {{- $clusteringEnabled = true -}}
{{- end -}}
{{- $clusteringEnabled -}}
{{- end -}}

{{/*
Gets the HiveMQ Data Intelligence log-based clustering port.
Usage: {{ include "hivemq-platform.data-intelligence-clustering-port" . }}
*/}}
{{- define "hivemq-platform.data-intelligence-clustering-port" -}}
{{- .Values.dataIntelligence.clustering.port | default 7557 -}}
{{- end -}}

{{/*
Gets the name of the cluster Service that the HiveMQ Platform Operator creates for the platform.
The name must match the Service created by the operator. It is also the StatefulSet `serviceName`
unless a `config.patchStatefulSet` or `config.overrideStatefulSet` value sets another one.
Usage: {{ include "hivemq-platform.cluster-service-name" . }}
*/}}
{{- define "hivemq-platform.cluster-service-name" -}}
{{- printf "hivemq-%s-cluster" .Release.Name -}}
{{- end -}}

{{/*
Checks whether a HiveMQ Data Intelligence connection string Secret is configured.
Returns:
- `true` if the `dataIntelligence.server.connectionStringSecretName` value is set. Empty string otherwise.
Usage: {{ include "hivemq-platform.has-data-intelligence-connection-string" . }}
*/}}
{{- define "hivemq-platform.has-data-intelligence-connection-string" -}}
{{- $connectionStringExists := "" -}}
{{- if ((.Values.dataIntelligence).server).connectionStringSecretName -}}
    {{- $connectionStringExists = true -}}
{{- end -}}
{{- $connectionStringExists -}}
{{- end -}}

{{/*
Gets the automatically monitored HiveMQ Data Intelligence Secret as a rendered `monitoredResources`
entry. Returns an empty string when no connection string Secret is configured.
Usage: {{ include "hivemq-platform.data-intelligence-monitored-resources" . }}
*/}}
{{- define "hivemq-platform.data-intelligence-monitored-resources" -}}
{{- if include "hivemq-platform.has-data-intelligence-connection-string" . }}
- name: {{ .Values.dataIntelligence.server.connectionStringSecretName | quote }}
  type: "SECRET"
  files:
    - {{ .Values.dataIntelligence.server.connectionStringSecretKey | default "connection-string" | quote }}
{{- end }}
{{- end -}}

{{/*
Validates the HiveMQ Data Intelligence configuration so:
 - The retired `pulse` values are not used anymore.
 - A `config.overrideStatefulSet` value defines the connection string environment variable when a
   connection string Secret is configured.
 - A `config.overrideHiveMQConfig` value (only rendered with `config.create=true`) or an existing
   HiveMQ configuration (`config.create=false`) contains the connection string placeholder when a
   connection string Secret is configured, as the connection string is silently ignored otherwise.
   The existing configuration is read via `lookup`, so this check needs cluster access and is
   skipped by client-side rendering such as `helm template`, where `lookup` returns nothing.
 - When clustering is enabled, the default HiveMQ configuration and StatefulSet are in use, a
   `config.patchStatefulSet` value does not change `spec.serviceName` or `spec.ordinals.start`, and
   the `initialMemberCount` value is set, not greater than the `nodes.replicaCount` value, and at
   least 2 when more than one replica runs.
 - The clustering port does not conflict with any of the predefined HiveMQ Platform ports.
 - The release name fits the DNS label limit of the cluster Service used for the initial member list.
 - The `initialMemberCount` value is not changed and the clustering is not disabled on an existing
   installation, compared against the deployed HiveMQ configuration via `lookup`. Both checks only
   apply to chart-managed configurations and are skipped by client-side rendering such as
   `helm template`, where `lookup` returns nothing.
Usage: {{ include "hivemq-platform.validate-data-intelligence" . }}
*/}}
{{- define "hivemq-platform.validate-data-intelligence" -}}
{{- if or (.Values.pulse).create (.Values.pulse).name (.Values.pulse).data (.Values.pulse).overridePulseConfig -}}
    {{- fail (printf "\nThe `pulse` values are retired: the HiveMQ Data Intelligence configuration moved into the HiveMQ configuration (config.xml). Use the `dataIntelligence` values instead and remove the `pulse` values (`--set pulse=null` when reusing values)") -}}
{{- end -}}
{{- $hasConnectionString := include "hivemq-platform.has-data-intelligence-connection-string" . -}}
{{- if and $hasConnectionString .Values.config.overrideStatefulSet -}}
    {{- if not (contains "HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING" .Values.config.overrideStatefulSet) -}}
        {{- fail (printf "\nThe `dataIntelligence.server.connectionStringSecretName` value requires the `HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING` environment variable, which the `config.overrideStatefulSet` value does not define. Define the environment variable in your custom StatefulSet, or remove one of the two values") -}}
    {{- end -}}
{{- end -}}
{{- if and $hasConnectionString .Values.config.create .Values.config.overrideHiveMQConfig -}}
    {{- if not (contains "${HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING}" .Values.config.overrideHiveMQConfig) -}}
        {{- fail (printf "\nThe `dataIntelligence.server.connectionStringSecretName` value requires the `${HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING}` placeholder, which the `config.overrideHiveMQConfig` value does not contain. Reference the placeholder in your custom HiveMQ configuration, or remove one of the two values") -}}
    {{- end -}}
{{- end -}}
{{- if and $hasConnectionString (not .Values.config.create) -}}
    {{- $existingConfig := include "hivemq-platform.deployed-hivemq-configuration" . -}}
    {{- if and $existingConfig (not (contains "${HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING}" $existingConfig)) -}}
        {{- fail (printf "\nThe `dataIntelligence.server.connectionStringSecretName` value requires the `${HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING}` placeholder, which the existing HiveMQ configuration `%s` does not contain. Reference the placeholder in your existing HiveMQ configuration, or remove the `dataIntelligence.server.connectionStringSecretName` value" (include "hivemq-platform.configuration-name" .)) -}}
    {{- end -}}
{{- end -}}
{{- if include "hivemq-platform.has-data-intelligence-clustering" . -}}
    {{- $clustering := .Values.dataIntelligence.clustering -}}
    {{- if .Values.config.overrideHiveMQConfig -}}
        {{- fail (printf "\nHiveMQ Data Intelligence clustering cannot be combined with the `config.overrideHiveMQConfig` value. Configure log-based clustering directly in your custom HiveMQ configuration instead") -}}
    {{- end -}}
    {{- if .Values.config.overrideStatefulSet -}}
        {{- fail (printf "\nHiveMQ Data Intelligence clustering cannot be combined with the `config.overrideStatefulSet` value. The initial member list is rendered from the default StatefulSet") -}}
    {{- end -}}
    {{- $patchSpec := dig "spec" dict (.Values.config.patchStatefulSet | default dict) -}}
    {{- $clusterServiceName := include "hivemq-platform.cluster-service-name" . -}}
    {{- $patchedServiceName := dig "serviceName" nil $patchSpec -}}
    {{- if kindIs "invalid" $patchedServiceName -}}
        {{- $patchedServiceName = $clusterServiceName -}}
    {{- end -}}
    {{- $patchedStart := dig "start" nil (dig "ordinals" dict $patchSpec | default dict) | default 0 -}}
    {{- if or (ne (toString $patchedServiceName) $clusterServiceName) (ne (int $patchedStart) 0) -}}
        {{- fail (printf "\nHiveMQ Data Intelligence clustering cannot be combined with a `config.patchStatefulSet` value that changes `spec.serviceName` or `spec.ordinals.start`. The initial member list is rendered from the default StatefulSet Pod names") -}}
    {{- end -}}
    {{- if not .Values.config.create -}}
        {{- fail (printf "\nHiveMQ Data Intelligence clustering cannot be combined with the `config.create=false` value. Configure log-based clustering directly in your existing HiveMQ configuration instead") -}}
    {{- end -}}
    {{- if not $clustering.initialMemberCount -}}
        {{- fail (printf "\nThe `dataIntelligence.clustering.initialMemberCount` value is required when HiveMQ Data Intelligence clustering is enabled") -}}
    {{- end -}}
    {{- if and (gt (int .Values.nodes.replicaCount) 0) (gt (int $clustering.initialMemberCount) (int .Values.nodes.replicaCount)) -}}
        {{- fail (printf "\nThe `dataIntelligence.clustering.initialMemberCount` value (%d) cannot be greater than the `nodes.replicaCount` value (%d). Increase `nodes.replicaCount`, or lower `initialMemberCount` before the initial installation, as it cannot be changed afterwards" (int $clustering.initialMemberCount) (int .Values.nodes.replicaCount)) -}}
    {{- end -}}
    {{- if and (eq (int $clustering.initialMemberCount) 1) (gt (int .Values.nodes.replicaCount) 1) -}}
        {{- fail (printf "\nThe `dataIntelligence.clustering.initialMemberCount` value must be at least 2 when the `nodes.replicaCount` value (%d) is greater than 1. Set `initialMemberCount` to at least 2 before the initial installation, as it cannot be changed afterwards, or keep running a single replica" (int .Values.nodes.replicaCount)) -}}
    {{- end -}}
    {{- $clusteringPort := include "hivemq-platform.data-intelligence-clustering-port" . | int64 -}}
    {{- $predefinedPortsList := list (include "hivemq-platform.operator-rest-api-port" . | int64) (include "hivemq-platform.health-api-port" . | int64) (include "hivemq-platform.cluster-transport-port" . | int64) (include "hivemq-platform.metrics-port" . | int64) -}}
    {{- if has $clusteringPort $predefinedPortsList -}}
        {{- fail (printf "\nThe `dataIntelligence.clustering.port` value (%d) already exists as part of one of the predefined ports (%s)" $clusteringPort (join ", " $predefinedPortsList)) -}}
    {{- end -}}
    {{- range $service := .Values.services -}}
        {{- if and $service.exposed (eq (int64 $service.containerPort) $clusteringPort) -}}
            {{- fail (printf "\nThe `dataIntelligence.clustering.port` value (%d) already exists as the container port of the exposed service type `%s`" $clusteringPort $service.type) -}}
        {{- end -}}
    {{- end -}}
    {{- if gt (len .Release.Name) 48 -}}
        {{- fail (printf "\nThe release name `%s` exceeds 48 characters, so the cluster Service name `hivemq-%s-cluster` of the initial member list would exceed the DNS label limit of 63 characters" .Release.Name .Release.Name) -}}
    {{- end -}}
    {{- $deployedConfig := include "hivemq-platform.deployed-hivemq-configuration" . -}}
    {{- if contains "<initial-members>" $deployedConfig -}}
        {{- $initialMembers := regexFind "(?s)<initial-members>.*?</initial-members>" $deployedConfig -}}
        {{- $deployedMemberCount := len (regexFindAll "<member>" $initialMembers -1) -}}
        {{- if ne $deployedMemberCount (int $clustering.initialMemberCount) -}}
            {{- fail (printf "\nThe `dataIntelligence.clustering.initialMemberCount` value (%d) cannot be changed on an existing installation (deployed with %d initial members)" (int $clustering.initialMemberCount) $deployedMemberCount) -}}
        {{- end -}}
    {{- end -}}
{{- else if and .Values.config.create (not .Values.config.overrideHiveMQConfig) -}}
    {{- $deployedConfig := include "hivemq-platform.deployed-hivemq-configuration" . -}}
    {{- if contains "<log-based>" $deployedConfig -}}
        {{- fail (printf "\nHiveMQ Data Intelligence clustering cannot be disabled on an existing installation") -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Gets the HiveMQ configuration (config.xml) of the deployed installation via `lookup`, preferring the
kind configured by the `config.createAs` value and only consulting the other kind when the preferred
one yields no config.xml, so a switched `config.createAs` value is still found, a stale leftover of
the other kind cannot shadow the current configuration, and the second API read is skipped when the
preferred kind delivers. Returns an empty string when no configuration is deployed or when rendering
client-side (`helm template`), where `lookup` returns nothing.
Usage: {{ include "hivemq-platform.deployed-hivemq-configuration" . }}
*/}}
{{- define "hivemq-platform.deployed-hivemq-configuration" -}}
{{- $configName := include "hivemq-platform.configuration-name" . -}}
{{- $configuration := "" -}}
{{- if eq .Values.config.createAs "Secret" -}}
    {{- $configuration = dig "data" "config.xml" "" (lookup "v1" "Secret" .Release.Namespace $configName) | b64dec -}}
    {{- if not $configuration -}}
        {{- $configuration = dig "data" "config.xml" "" (lookup "v1" "ConfigMap" .Release.Namespace $configName) -}}
    {{- end -}}
{{- else -}}
    {{- $configuration = dig "data" "config.xml" "" (lookup "v1" "ConfigMap" .Release.Namespace $configName) -}}
    {{- if not $configuration -}}
        {{- $configuration = dig "data" "config.xml" "" (lookup "v1" "Secret" .Release.Namespace $configName) | b64dec -}}
    {{- end -}}
{{- end -}}
{{- $configuration -}}
{{- end -}}

{{/*
Checks whether the HiveMQ Platform persistence is configured.
Returns:
- `true` if any `persistence` value is set. Empty string otherwise.
Usage: {{ include "hivemq-platform.has-persistence" . }}
*/}}
{{- define "hivemq-platform.has-persistence" -}}
{{- $persistenceConfigured := "" -}}
{{- if .Values.persistence -}}
    {{- $persistenceConfigured = true -}}
{{- end -}}
{{- $persistenceConfigured -}}
{{- end -}}

{{/*
Validates the HiveMQ Platform persistence configuration, then adds the generated storage to the
`additionalVolumes` and `volumeClaimTemplates` values, so the existing volume handling renders them
as if the user had configured them. The generated `sharedPersistentVolumeClaim` volume redirects the
HiveMQ data, log and audit folders into the PersistentVolume of each Pod, and the backup folder
unless `persistence.backupFolder` is `false`.
Validation runs first, so the user values are checked before the generated volume is added.
Must be included exactly once, before the volumes are rendered, as it modifies the values.
Usage: {{ include "hivemq-platform.add-persistence-volumes" . }}
*/}}
{{- define "hivemq-platform.add-persistence-volumes" -}}
{{- include "hivemq-platform.validate-persistence" . -}}
{{- if include "hivemq-platform.has-persistence" . -}}
    {{- $hivemqFolders := dict "data" "data" "log" "log" "audit" "audit" -}}
    {{- if ne .Values.persistence.backupFolder false -}}
        {{- $_ := set $hivemqFolders "backup" "backup" -}}
    {{- end -}}
    {{- $volume := dict "type" "sharedPersistentVolumeClaim" "name" "persistence" "path" "/opt/hivemq/persistence" "hivemqFolders" $hivemqFolders -}}
    {{- $_ := set .Values "additionalVolumes" (append (.Values.additionalVolumes | default list) $volume) -}}
    {{- $claim := dict "kind" "PersistentVolumeClaim" "apiVersion" "v1" "metadata" (dict "name" "persistence" "labels" (dict "hivemq/platform-persistence" "true")) "spec" (dict "accessModes" (list "ReadWriteOnce") "storageClassName" .Values.persistence.storageClass "resources" (dict "requests" (dict "storage" .Values.persistence.storageSize))) -}}
    {{- $_ := set .Values "volumeClaimTemplates" (append (.Values.volumeClaimTemplates | default list) $claim) -}}
{{- end -}}
{{- end -}}

{{/*
Validates the HiveMQ Platform persistence configuration so:
 - The `storageClass` and `storageSize` values are set and the default StatefulSet is in use.
 - No user-defined `sharedPersistentVolumeClaim` volume conflicts with the generated one.
 - The reserved `persistence` name is not used in the `additionalVolumes` and `volumeClaimTemplates` values.
 - The persistence is not enabled, removed or changed on an existing installation, as Kubernetes
   does not allow changing the PersistentVolumeClaims of an existing StatefulSet. Compared against
   the deployed HiveMQPlatform resource via `lookup`, so the check runs on `helm install` and
   `helm upgrade` with cluster access, and is skipped by client-side rendering (`helm template`)
   and when the HiveMQ Platform CRD is not installed.
Usage: {{ include "hivemq-platform.validate-persistence" . }}
*/}}
{{- define "hivemq-platform.validate-persistence" -}}
{{- if and (include "hivemq-platform.has-persistence" .) .Values.config.overrideStatefulSet -}}
    {{- fail (printf "\nThe `persistence` value cannot be combined with the `config.overrideStatefulSet` value. Configure the PersistentVolumeClaims and the HiveMQ folder environment variables directly in your custom StatefulSet instead") -}}
{{- end -}}
{{- $deployedPlatform := dict -}}
{{- if .Capabilities.APIVersions.Has "hivemq.com/v1" -}}
    {{- $deployedPlatform = lookup "hivemq.com/v1" "HiveMQPlatform" .Release.Namespace .Release.Name -}}
{{- end -}}
{{- if $deployedPlatform -}}
    {{- $deployedClaim := dict -}}
    {{- range $volumeClaimTemplate := (dig "spec" "statefulSet" "spec" "volumeClaimTemplates" list $deployedPlatform) -}}
        {{- if eq (dig "metadata" "labels" "hivemq/platform-persistence" "" $volumeClaimTemplate) "true" -}}
            {{- $deployedClaim = $volumeClaimTemplate -}}
        {{- end -}}
    {{- end -}}
    {{- if include "hivemq-platform.has-persistence" . -}}
        {{- if not $deployedClaim -}}
            {{- fail (printf "\nThe `persistence` value cannot be enabled on an existing installation, as the PersistentVolumeClaims of an existing StatefulSet cannot be changed. Reinstall the HiveMQ Platform to add persistence") -}}
        {{- end -}}
        {{- $deployedStorageClass := dig "spec" "storageClassName" "" $deployedClaim -}}
        {{- if ne (printf "%v" $deployedStorageClass) (printf "%v" .Values.persistence.storageClass) -}}
            {{- fail (printf "\nThe `persistence.storageClass` value cannot be changed on an existing installation (deployed StorageClass: %v)" $deployedStorageClass) -}}
        {{- end -}}
        {{- $deployedStorageSize := dig "spec" "resources" "requests" "storage" "" $deployedClaim -}}
        {{- if ne (printf "%v" $deployedStorageSize) (printf "%v" .Values.persistence.storageSize) -}}
            {{- fail (printf "\nThe `persistence.storageSize` value cannot be changed on an existing installation (deployed storage size: %v)" $deployedStorageSize) -}}
        {{- end -}}
    {{- else if $deployedClaim -}}
        {{- fail (printf "\nThe `persistence` value cannot be removed on an existing installation, as the PersistentVolumeClaims of an existing StatefulSet cannot be changed") -}}
    {{- end -}}
{{- end -}}
{{- if include "hivemq-platform.has-persistence" . -}}
    {{- if not .Values.persistence.storageClass -}}
        {{- fail (printf "\nThe `persistence.storageClass` value is required when the HiveMQ Platform persistence is configured. Set it to a StorageClass available in your Kubernetes cluster") -}}
    {{- end -}}
    {{- if not .Values.persistence.storageSize -}}
        {{- fail (printf "\nThe `persistence.storageSize` value is required when the HiveMQ Platform persistence is configured (`storageSize: 10Gi` for example)") -}}
    {{- end -}}
    {{- range .Values.additionalVolumes -}}
        {{- if eq (.type | default "") "sharedPersistentVolumeClaim" -}}
            {{- fail (printf "\nThe HiveMQ Platform persistence generates a `sharedPersistentVolumeClaim` volume and cannot be combined with a user-defined `sharedPersistentVolumeClaim` volume") -}}
        {{- end -}}
        {{- if or (eq (.name | default "") "persistence") (eq (.mountName | default "") "persistence") -}}
            {{- fail (printf "\n`persistence` is a reserved volume name for the HiveMQ Platform persistence. Rename the `additionalVolumes` entry") -}}
        {{- end -}}
    {{- end -}}
    {{- range .Values.volumeClaimTemplates -}}
        {{- if eq (dig "metadata" "name" "" .) "persistence" -}}
            {{- fail (printf "\n`persistence` is a reserved PersistentVolumeClaim name for the HiveMQ Platform persistence. Rename the `volumeClaimTemplates` entry") -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates the normalized `config.patchStatefulSet` value (see `hivemq-platform.statefulset-patch`):
 - A patch cannot be combined with the `config.overrideStatefulSet` value.
 - A patch cannot change `spec.ordinals.start` together with the `migration.statefulSet` value, as the migration expects
   the Pod names of the legacy StatefulSet.
 - `operator-field` rules reject a non-null value for a field the HiveMQ Platform Operator sets itself on every
   reconciliation, as the patched value would never reach the StatefulSet.
 - `dedicated-value` rules reject a field, null included, that a dedicated chart value sets and a patch would silently
   override or wipe: a scalar, a list, or a map whose content sits in lists, such as `affinity`. Maps that merge key by
   key, such as `nodeSelector`, have `merged-map` rules instead.
 - `merged-map` rules reject a key that the chart value of the map also sets, null included, and the whole map set to
   null while the chart value sets any key, as the patch would silently override or remove the chart value. The other
   keys merge with the chart value. A null `spec.template.metadata` counts as null Pod labels and annotations.
 - `dedicated-list` rules reject a list that other chart values render into, null included, as the patched list would
   replace the generated one, including the volumes, volume mounts and environment variables of the other values.
 - `conflicting-value` rules reject a list, null included, when a chart value that renders into it is set.
Params:
- root: the chart root context.
- patch: the normalized patch.
Usage: {{ include "hivemq-platform.validate-statefulset-patch" (dict "root" . "patch" $statefulSetPatch) }}
*/}}
{{- define "hivemq-platform.validate-statefulset-patch" -}}
{{- $root := .root -}}
{{- if .patch -}}
    {{- if $root.Values.config.overrideStatefulSet -}}
        {{- fail (printf "\nThe `config.patchStatefulSet` value cannot be combined with the `config.overrideStatefulSet` value. Set the fields directly in your custom StatefulSet instead") -}}
    {{- end -}}
    {{- $spec := dig "spec" dict .patch -}}
    {{- $patchedStartOrdinal := get (get $spec "ordinals" | default dict) "start" | default 0 -}}
    {{- if and (include "hivemq-platform.has-legacy-statefulset-migration" $root) (ne (int $patchedStartOrdinal) 0) -}}
        {{- fail (printf "\nThe `config.patchStatefulSet` value cannot change `spec.ordinals.start` together with the `migration.statefulSet` value, as the migration expects the Pod names of the legacy StatefulSet, which start at 0") -}}
    {{- end -}}
    {{- $podSpec := dig "template" "spec" dict $spec -}}
    {{- $rules := list (dict "kind" "operator-field" "parent" $spec "key" "updateStrategy" "field" "spec.updateStrategy") -}}
    {{- $rules = append $rules (dict "kind" "operator-field" "parent" $spec "key" "selector" "field" "spec.selector") -}}
    {{- $rules = append $rules (dict "kind" "operator-field" "parent" $podSpec "key" "terminationGracePeriodSeconds" "field" "spec.template.spec.terminationGracePeriodSeconds") -}}
    {{- $podMetadata := dig "template" "metadata" dict $spec | default dict -}}
    {{- $podLabelsField := "spec.template.metadata.labels" -}}
    {{- $podAnnotationsField := "spec.template.metadata.annotations" -}}
    {{- $podTemplate := dig "template" dict $spec -}}
    {{- if and (hasKey $podTemplate "metadata") (kindIs "invalid" (get $podTemplate "metadata")) -}}
        {{- $podMetadata = dict "labels" nil "annotations" nil -}}
        {{- $podLabelsField = "spec.template.metadata" -}}
        {{- $podAnnotationsField = "spec.template.metadata" -}}
    {{- end -}}
    {{- $podLabels := dig "labels" dict $podMetadata | default dict -}}
    {{- range $label := list "app.kubernetes.io/name" "app.kubernetes.io/instance" "app.kubernetes.io/version" "app.kubernetes.io/managed-by" "hivemq-platform" -}}
        {{- $rules = append $rules (dict "kind" "operator-field" "parent" $podLabels "key" $label "field" (printf "spec.template.metadata.labels.%s" $label)) -}}
    {{- end -}}
    {{- $podAnnotations := dig "annotations" dict $podMetadata | default dict -}}
    {{- $rules = append $rules (dict "kind" "operator-field" "parent" $podAnnotations "key" "kubernetes-resource-versions" "field" "spec.template.metadata.annotations.kubernetes-resource-versions") -}}
    {{- $statefulSetAnnotations := dig "metadata" "annotations" dict .patch | default dict -}}
    {{- $rules = append $rules (dict "kind" "operator-field" "parent" $statefulSetAnnotations "key" "operator.platform.hivemq.com/last-controller-revision-hash" "field" "metadata.annotations.operator.platform.hivemq.com/last-controller-revision-hash") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-value" "parent" $spec "key" "replicas" "field" "spec.replicas" "value" "nodes.replicaCount") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-value" "parent" $podSpec "key" "serviceAccountName" "field" "spec.template.spec.serviceAccountName" "value" "nodes.serviceAccountName") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-value" "parent" $podSpec "key" "priorityClassName" "field" "spec.template.spec.priorityClassName" "value" "podScheduling.priorityClassName") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-value" "parent" $podSpec "key" "affinity" "field" "spec.template.spec.affinity" "value" "podScheduling.affinity") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-value" "parent" $podSpec "key" "tolerations" "field" "spec.template.spec.tolerations" "value" "podScheduling.tolerations") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-list" "parent" $spec "key" "volumeClaimTemplates" "field" "spec.volumeClaimTemplates" "values" "the `volumeClaimTemplates` or `persistence` values") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-list" "parent" $podSpec "key" "containers" "field" "spec.template.spec.containers" "values" "the `nodes` and `additionalContainers` values") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-list" "parent" $podSpec "key" "initContainers" "field" "spec.template.spec.initContainers" "values" "the `additionalInitContainers` or `config.overrideInitContainers` values") -}}
    {{- $rules = append $rules (dict "kind" "dedicated-list" "parent" $podSpec "key" "volumes" "field" "spec.template.spec.volumes" "values" "the `additionalVolumes` value") -}}
    {{- $rules = append $rules (dict "kind" "conflicting-value" "parent" $podSpec "key" "imagePullSecrets" "field" "spec.template.spec.imagePullSecrets" "value" "image.pullSecretName" "isSet" (not (empty $root.Values.image.pullSecretName)) "replaces" "generated pull secret" "hint" "List all pull secrets in the patch and remove the `image.pullSecretName` value") -}}
    {{- $podSecurityContextValue := dict -}}
    {{- if $root.Values.nodes.podSecurityContext.enabled -}}
        {{- $podSecurityContextValue = omit $root.Values.nodes.podSecurityContext "enabled" -}}
    {{- end -}}
    {{- $rules = append $rules (dict "kind" "merged-map" "parent" $podSpec "key" "nodeSelector" "field" "spec.template.spec.nodeSelector" "value" "podScheduling.nodeSelector" "chartValue" ($root.Values.podScheduling.nodeSelector | default dict)) -}}
    {{- $rules = append $rules (dict "kind" "merged-map" "parent" $podSpec "key" "securityContext" "field" "spec.template.spec.securityContext" "value" "nodes.podSecurityContext" "chartValue" $podSecurityContextValue) -}}
    {{- $rules = append $rules (dict "kind" "merged-map" "parent" $podMetadata "key" "labels" "field" $podLabelsField "value" "nodes.labels" "chartValue" ($root.Values.nodes.labels | default dict)) -}}
    {{- $rules = append $rules (dict "kind" "merged-map" "parent" $podMetadata "key" "annotations" "field" $podAnnotationsField "value" "nodes.annotations" "chartValue" ($root.Values.nodes.annotations | default dict)) -}}
    {{- $rules = append $rules (dict "kind" "merged-map" "parent" $spec "key" "persistentVolumeClaimRetentionPolicy" "field" "spec.persistentVolumeClaimRetentionPolicy" "value" "nodes.persistentVolumeClaimRetentionPolicy" "chartValue" ($root.Values.nodes.persistentVolumeClaimRetentionPolicy | default dict)) -}}
    {{- range $rule := $rules -}}
        {{- if hasKey $rule.parent $rule.key -}}
            {{- $isNull := kindIs "invalid" (get $rule.parent $rule.key) -}}
            {{- if and (eq $rule.kind "operator-field") (not $isNull) -}}
                {{- fail (printf "\nThe `config.patchStatefulSet` value cannot set `%s`, as the HiveMQ Platform Operator sets it itself and would overwrite the patched value" $rule.field) -}}
            {{- else if eq $rule.kind "dedicated-value" -}}
                {{- fail (printf "\nThe `config.patchStatefulSet` value cannot set `%s`, use the `%s` value instead" $rule.field $rule.value) -}}
            {{- else if eq $rule.kind "dedicated-list" -}}
                {{- fail (printf "\nThe `config.patchStatefulSet` value cannot set `%s`, as the patched list would replace the generated list that other chart values render into. Use %s, or the `config.overrideStatefulSet` value for a fully custom StatefulSet" $rule.field $rule.values) -}}
            {{- else if and (eq $rule.kind "conflicting-value") $rule.isSet -}}
                {{- fail (printf "\nThe `config.patchStatefulSet` value cannot set `%s` together with the `%s` value, as the patched list would replace the %s. %s" $rule.field $rule.value $rule.replaces $rule.hint) -}}
            {{- else if and (eq $rule.kind "merged-map") $isNull $rule.chartValue -}}
                {{- fail (printf "\nThe `config.patchStatefulSet` value cannot set `%s` to null, as that removes what the `%s` value sets. Remove the `%s` value instead" $rule.field $rule.value $rule.value) -}}
            {{- else if eq $rule.kind "merged-map" -}}
                {{- $patchedMap := get $rule.parent $rule.key -}}
                {{- if kindIs "map" $patchedMap -}}
                    {{- range $key, $_ := $patchedMap -}}
                        {{- if hasKey $rule.chartValue $key -}}
                            {{- fail (printf "\nThe `config.patchStatefulSet` value cannot set `%s.%s`, as the `%s` value sets it. Set it in only one of the two values" $rule.field $key $rule.value) -}}
                        {{- end -}}
                    {{- end -}}
                {{- end -}}
            {{- end -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates that a `config.patchStatefulSet` value keeps the value of the StatefulSet fields that Kubernetes does not allow
to change on an existing StatefulSet: `spec.podManagementPolicy`, `spec.serviceName`, `spec.ordinals.start` and, before
Kubernetes 1.33, `spec.revisionHistoryLimit`. The chart only renders these fields from the patch, so setting, changing or
removing one of them is compared against the live StatefulSet via `lookup`, not against the HiveMQPlatform resource, which
can hold a change the HiveMQ Platform Operator refused and that a `helm upgrade` has to be able to revert. Only a
StatefulSet the HiveMQ Platform Operator created, recognised by its `hivemq-platform` selector label, is compared, as the
operator replaces the legacy StatefulSet of a `migration.statefulSet` migration. A field set outside of the chart has to
be repeated in the patch to keep it. A changed `spec.ordinals.start` is allowed by
Kubernetes, but makes the StatefulSet replace the Pods outside the new ordinal range with new Pods on new
PersistentVolumeClaims. The check runs on `helm upgrade` with cluster access, and is skipped by client-side rendering
(`helm template`), before the HiveMQ Platform Operator created the StatefulSet and with the `config.overrideStatefulSet`
value.
Params:
- root: the chart root context.
- patch: the normalized patch.
Usage: {{ include "hivemq-platform.validate-immutable-statefulset-fields" (dict "root" . "patch" $statefulSetPatch) }}
*/}}
{{- define "hivemq-platform.validate-immutable-statefulset-fields" -}}
{{- $root := .root -}}
{{- $deployedStatefulSet := dict -}}
{{- if not $root.Values.config.overrideStatefulSet -}}
    {{- $deployedStatefulSet = lookup "apps/v1" "StatefulSet" $root.Release.Namespace $root.Release.Name -}}
{{- end -}}
{{- $deployedSelector := dig "spec" "selector" "matchLabels" dict $deployedStatefulSet | default dict -}}
{{- if eq (get $deployedSelector "hivemq-platform" | toString) $root.Release.Name -}}
    {{- $deployedSpec := dig "spec" dict $deployedStatefulSet | default dict -}}
    {{- $patchedSpec := dig "spec" dict .patch | default dict -}}
    {{- $fields := list (dict "key" "podManagementPolicy" "default" "OrderedReady") -}}
    {{- $fields = append $fields (dict "key" "serviceName" "default" (include "hivemq-platform.cluster-service-name" $root)) -}}
    {{- if semverCompare "<1.33-0" $root.Capabilities.KubeVersion.Version -}}
        {{- $fields = append $fields (dict "key" "revisionHistoryLimit" "default" 10) -}}
    {{- end -}}
    {{- $fields = append $fields (dict "key" "start" "default" 0 "parent" "ordinals") -}}
    {{- range $field := $fields -}}
        {{- $deployedParent := $deployedSpec -}}
        {{- $patchedParent := $patchedSpec -}}
        {{- if $field.parent -}}
            {{- $deployedParent = get $deployedSpec $field.parent | default dict -}}
            {{- $patchedParent = get $patchedSpec $field.parent | default dict -}}
        {{- end -}}
        {{- $deployedValue := include "hivemq-platform.field-or-default" (dict "map" $deployedParent "key" $field.key "default" $field.default) -}}
        {{- $patchedValue := include "hivemq-platform.field-or-default" (dict "map" $patchedParent "key" $field.key "default" $field.default) -}}
        {{- if ne $deployedValue $patchedValue -}}
            {{- $fieldPath := ternary (printf "spec.%s.%s" $field.parent $field.key) (printf "spec.%s" $field.key) (not (empty $field.parent)) -}}
            {{- fail (printf "\nThe `%s` field of the existing StatefulSet cannot change from `%s` to `%s`, as Kubernetes does not allow changing it or replaces Pods for it. Set the `config.patchStatefulSet.%s` value to `%s` to keep it, or reinstall the HiveMQ Platform to change it" $fieldPath $deployedValue $patchedValue $fieldPath $deployedValue) -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Returns a field of a map, or the given default when the map does not have the field or the field is null. A float is
returned as an integer, so a number decoded from JSON prints like the same number from the Kubernetes API.
Params:
- map: the map.
- key: the name of the field.
- default: the value returned for a missing or null field.
Usage: {{ include "hivemq-platform.field-or-default" (dict "map" $spec "key" "podManagementPolicy" "default" "OrderedReady") }}
*/}}
{{- define "hivemq-platform.field-or-default" -}}
{{- $value := get .map .key -}}
{{- if or (not (hasKey .map .key)) (kindIs "invalid" $value) -}}
    {{- $value = .default -}}
{{- end -}}
{{- if kindIs "float64" $value -}}
    {{- $value = int64 $value -}}
{{- end -}}
{{- $value -}}
{{- end -}}

{{/*
Returns the `config.patchStatefulSet` value as JSON, without the empty maps outside of its lists, so such a map changes
nothing. A patched list replaces the generated one, so it is kept as written. The result is a copy, it can be modified
without changing the values.
Usage: {{ include "hivemq-platform.statefulset-patch" . | fromJson }}
*/}}
{{- define "hivemq-platform.statefulset-patch" -}}
{{- $patch := deepCopy (.Values.config.patchStatefulSet | default dict) -}}
{{- include "hivemq-platform.remove-empty-maps" $patch -}}
{{- toJson $patch -}}
{{- end -}}

{{/*
Removes the empty maps from a map and its nested maps, including maps that only contain empty maps.
Usage: {{ include "hivemq-platform.remove-empty-maps" $map }}
*/}}
{{- define "hivemq-platform.remove-empty-maps" -}}
{{- $map := . -}}
{{- range $key, $value := $map -}}
    {{- if kindIs "map" $value -}}
        {{- include "hivemq-platform.remove-empty-maps" $value -}}
        {{- if not $value -}}
            {{- $_ := unset $map $key -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Removes the fields that a `config.patchStatefulSet` value sets to null from the merged StatefulSet, so they are left out
of the rendered resource instead of being sent to the Kubernetes API server, which rejects a null in a server-side apply.
Only the paths of the patch are visited, so generated content outside of them is kept as it is. A nested map that is
empty once its patched null fields are removed is removed as well. A patched list replaces the generated one, so only
its nulls are left out, as `hivemq-platform.remove-null-values` describes.
Params:
- patch: the normalized patch.
- target: the merged StatefulSet, modified in place.
Usage: {{ include "hivemq-platform.remove-patched-null-values" (dict "patch" $patch "target" $statefulSet) }}
*/}}
{{- define "hivemq-platform.remove-patched-null-values" -}}
{{- $target := .target -}}
{{- range $key, $patchValue := .patch -}}
    {{- if kindIs "invalid" $patchValue -}}
        {{- $_ := unset $target $key -}}
    {{- else if and (kindIs "map" $patchValue) (kindIs "map" (get $target $key)) -}}
        {{- $nested := get $target $key -}}
        {{- include "hivemq-platform.remove-patched-null-values" (dict "patch" $patchValue "target" $nested) -}}
        {{- if not $nested -}}
            {{- $_ := unset $target $key -}}
        {{- end -}}
    {{- else if kindIs "slice" $patchValue -}}
        {{- $patchedField := pick $target $key -}}
        {{- include "hivemq-platform.remove-null-values" $patchedField -}}
        {{- $_ := set $target $key (get $patchedField $key) -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Removes the null fields of a map and the null elements of its lists, recursing into its nested maps and into the maps of
its lists. A map is kept even when it ends up empty, since an empty map can mean something other than a missing one (an
empty label selector matches every Pod, a missing one none).
Usage: {{ include "hivemq-platform.remove-null-values" $map }}
*/}}
{{- define "hivemq-platform.remove-null-values" -}}
{{- $map := . -}}
{{- range $key, $value := $map -}}
    {{- if kindIs "invalid" $value -}}
        {{- $_ := unset $map $key -}}
    {{- else if kindIs "map" $value -}}
        {{- include "hivemq-platform.remove-null-values" $value -}}
    {{- else if kindIs "slice" $value -}}
        {{- $elements := list -}}
        {{- range $element := $value -}}
            {{- if kindIs "map" $element -}}
                {{- include "hivemq-platform.remove-null-values" $element -}}
            {{- end -}}
            {{- if not (kindIs "invalid" $element) -}}
                {{- $elements = append $elements $element -}}
            {{- end -}}
        {{- end -}}
        {{- $_ := set $map $key $elements -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Returns the kind of a value: `map`, `list` or `scalar`.
Usage: {{ include "hivemq-platform.value-kind" $value }}
*/}}
{{- define "hivemq-platform.value-kind" -}}
{{- $kind := kindOf . -}}
{{- if eq $kind "map" -}}
    {{- print "map" -}}
{{- else if eq $kind "slice" -}}
    {{- print "list" -}}
{{- else -}}
    {{- print "scalar" -}}
{{- end -}}
{{- end -}}

{{/*
Validates that each `config.patchStatefulSet` field has the same kind (map, list or scalar) as the generated StatefulSet
field it is merged into, as `mergeOverwrite` replaces a field of another kind, or drops the patched value on older Helm
versions, without an error. A null patch value removes the field and is accepted.
Usage: {{ include "hivemq-platform.validate-statefulset-patch-kinds" (dict "patch" $patch "generated" $generated "path" "") }}
*/}}
{{- define "hivemq-platform.validate-statefulset-patch-kinds" -}}
{{- $generated := .generated -}}
{{- $path := .path -}}
{{- range $key, $patchValue := .patch -}}
    {{- $generatedValue := get $generated $key -}}
    {{- if and (hasKey $generated $key) (not (kindIs "invalid" $patchValue)) (not (kindIs "invalid" $generatedValue)) -}}
        {{- $fieldPath := ternary $key (printf "%s.%s" $path $key) (empty $path) -}}
        {{- $patchKind := include "hivemq-platform.value-kind" $patchValue -}}
        {{- $generatedKind := include "hivemq-platform.value-kind" $generatedValue -}}
        {{- if ne $patchKind $generatedKind -}}
            {{- fail (printf "\nThe `config.patchStatefulSet` value sets `%s` to a %s, but the generated StatefulSet has a %s there. Patch the field with a value of the same kind" $fieldPath $patchKind $generatedKind) -}}
        {{- else if eq $patchKind "map" -}}
            {{- include "hivemq-platform.validate-statefulset-patch-kinds" (dict "patch" $patchValue "generated" $generatedValue "path" $fieldPath) -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Has additional volumes.
*/}}
{{- define "hivemq-platform.has-additional-volumes" -}}
{{- if .Values.additionalVolumes }}
    {{- printf "true" }}
{{- end -}}
{{- end -}}

{{/*
Does the `hivemq` container have additional volume mounts.
Returns:
- `true` if the main `hivemq` container is not explicitily set in any element of the `.Values.additionalVolumes` array
    as a `.Values.additionalVolumes.containerName` (default value), empty string otherwise.
Usage: {{ include "hivemq-platform.has-additional-volume-mounts" . }}
*/}}
{{- define "hivemq-platform.has-additional-volume-mounts" -}}
{{- $hasAdditionalVolumeMount := "" }}
{{- range $additionalVolume := .Values.additionalVolumes }}
  {{- if or (not (hasKey $additionalVolume "containerName")) (and (hasKey $additionalVolume "containerName") (eq $additionalVolume.containerName "hivemq")) }}
    {{- $hasAdditionalVolumeMount = true }}
    {{- break }}
  {{- end }}
{{- end -}}
{{- $hasAdditionalVolumeMount }}
{{- end -}}

{{/*
Returns the service port name inside a range of the service values, truncating the name up to 63 characters (no truncation
for legacy services).
Legacy format: <.Values.services.legacyPortName>
Platform format: <.Values.services.type>-<.Values.services.containerPort>
Usage: {{ include "hivemq-platform.service-port-name" . }}
*/}}
{{- define "hivemq-platform.service-port-name" -}}
{{- if .legacyPortName }}
  {{- printf "%s" .legacyPortName | trim }}
{{- else }}
  {{- $type := "mqtt" }}
  {{- if eq .type "control-center" }}
    {{- $type = "cc" }}
  {{- else if eq .type "rest-api" }}
    {{- $type = "rest" }}
  {{- else if eq .type "websocket" }}
    {{- $type = "ws" }}
  {{- else if eq .type "metrics" }}
    {{- $type = "metrics" }}
  {{- else if .keystoreSecretName }}
    {{- $type = "mqtts" }}
  {{- end -}}
  {{- printf "%s-%s" $type (toString .containerPort) | trimAll "-" | trunc 63 | trimSuffix "-" | trim }}
{{- end -}}
{{- end -}}

{{/*
Returns the container port name inside a range of the service values, truncating the name up to 15 characters (no truncation
for legacy services).
Legacy format: <.Values.services.legacyPortName>
Platform format: <.Values.services.type>-<.Values.services.containerPort>
Usage: {{ include "hivemq-platform.container-port-name" . }}
*/}}
{{- define "hivemq-platform.container-port-name" -}}
{{- if .legacyPortName }}
  {{- printf "%s" .legacyPortName | trim }}
{{- else }}
  {{- $type := "mqtt" }}
  {{- if eq .type "control-center" }}
    {{- $type = "cc" }}
  {{- else if eq .type "rest-api" }}
    {{- $type = "rest" }}
  {{- else if eq .type "websocket" }}
    {{- $type = "ws" }}
  {{- else if eq .type "metrics" }}
    {{- $type = "metrics" }}
  {{- else if .keystoreSecretName }}
    {{- $type = "mqtts" }}
  {{- end -}}
  {{- printf "%s-%s" $type (toString .containerPort) | trimAll "-" | trunc 15 | trimSuffix "-" | trim }}
{{- end -}}
{{- end -}}

{{/*
Get the service name inside a range of the service values. It truncates the service name to 63 characters (no truncation for
legacy services).
Legacy format: hivemq-<.Release.Name>-<.Values.services.type>-<.Values.services.port | .Values.services.containerPort>
Platform format: hivemq-<.Release.Name>-<.Values.services.legacyPortName>
Usage: {{ include "hivemq-platform.range-service-name" (dict "name" .name "releaseName" $.Release.Name "type" .type "port" .port "containerPort" .containerPort "legacyPortName" .legacyPortName) }}
*/}}
{{- define "hivemq-platform.range-service-name" -}}
{{- if .name }}
  {{- printf "%s" .name }}
{{- else if .legacyPortName }}
  {{- printf "hivemq-%s-%s" .releaseName .legacyPortName | trim }}
{{- else }}
  {{- $type := "mqtt" }}
  {{- $port := (toString .containerPort) }}
  {{- if eq .type "control-center" }}
    {{- $type = "cc" }}
  {{- else if eq .type "rest-api" }}
    {{- $type = "rest" }}
  {{- else if eq .type "websocket" }}
    {{- $type = "ws" }}
  {{- else if eq .type "metrics" }}
    {{- $type = "metrics" }}
  {{- else if .keystoreSecretName }}
    {{- $type = "mqtts" }}
  {{- end -}}
  {{- if (.port) }}
    {{- $port = (toString .port) }}
  {{- end }}
  {{- printf "hivemq-%s-%s-%s" (trunc 42 .releaseName | trimSuffix "-") $type $port | trimAll "-" | trunc 63 | trimSuffix "-" | trim }}
{{- end }}
{{- end -}}

{{/*
Checks if a particular service type exists and is exposed within the services values.
Params:
- services: The array of services to check.
- expectedType: The expected type to check for.
Returns:
- `true` if the desired type is found and the service is marked as `exposed`, empty string otherwise.
Usage: {{ include "hivemq-platform.has-service-type" (dict "services" .Values.services "expectedType" "mqtt") }}
*/}}
{{- define "hivemq-platform.has-service-type" -}}
{{- $services := .services }}
{{- $expectedType := .expectedType }}
{{- $typeExists := "" }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (eq $service.type $expectedType) }}
    {{- $typeExists = true }}
    {{- break }}
  {{- end }}
{{- end }}
{{- $typeExists }}
{{- end -}}

{{/*
Checks if there is default metrics service available as part of the `.Values.services` based on the `.Values.metrics.port` used,
regardless of whether it is exposed or not.
Params:
- services: The array of services to check.
Returns:
- `true` if a default `metrics` service is found, empty string otherwise.
Usage: {{ include "hivemq-platform.has-default-metrics-service" . }}
*/}}
{{- define "hivemq-platform.has-default-metrics-service" -}}
{{- $metricsServiceExists := "" }}
{{- $metricsPort := (include "hivemq-platform.metrics-port" .) }}
{{- range $service := .Values.services }}
  {{- if and (eq $service.type "metrics") (eq (int64 $service.containerPort) (int64 $metricsPort)) }}
    {{- $metricsServiceExists = true }}
    {{- break }}
  {{- end }}
{{- end }}
{{- $metricsServiceExists }}
{{- end -}}

{{/*
Checks if there is a `migration.statefulSet` value set to `true`..
Returns:
- `true` if a `.Values.migration.statufSet` flag is set to true, empty string otherwise.
Usage: {{ include "hivemq-platform.has-legacy-statefulset-migration" . }}
*/}}
{{- define "hivemq-platform.has-legacy-statefulset-migration" -}}
{{- $hasStatefulSetMigration := "" -}}
{{- if and (hasKey .Values "migration") (hasKey .Values.migration "statefulSet") (eq .Values.migration.statefulSet true) -}}
    {{- $hasStatefulSetMigration = true -}}
{{- end -}}
{{- $hasStatefulSetMigration -}}
{{- end -}}

{{/*
Decodes the base64 encoded password value of a service and fails when the value is not base64 encoded UTF-8 text.
Params:
- service: the service values.
- key: the name of the password value, for example `keystorePassword`.
Usage: {{ include "hivemq-platform.decoded-password" (dict "service" $service "key" "keystorePassword") }}
*/}}
{{- define "hivemq-platform.decoded-password" -}}
{{- $encodedPassword := get .service .key | toString | replace "\n" "" | replace "\r" "" -}}
{{- $password := b64dec $encodedPassword -}}
{{- $jsonPassword := get (dict "password" $password | toJson | fromJson) "password" -}}
{{- if or (ne (b64enc $password) $encodedPassword) (ne $password $jsonPassword) -}}
    {{- fail (printf "\nThe `%s` value for service type `%s` with container port `%v` is not a base64 encoded password" .key .service.type .service.containerPort) -}}
{{- end -}}
{{- trim $password -}}
{{- end -}}

{{/*
Returns the placeholder/EnvVar name to be used by the `config.xml` file for the key password used by the TLS listeners.
This can only be used within a range of service values.
Format:
    - <.Values.services.type>_<.Release.Name>_<.Values.services.keystoreSecretName>_<keystore_pass>
    - <.Values.services.type>_<.Release.Name>_<.Values.services.keystorePasswordSecretName>_<.Values.services.keystorePasswordSecretKey>_<keystore_pass>
Usage: {{ include "hivemq-platform.keystore-password" (dict "releaseName" $.Release.Name "service" $service) }}
*/}}
{{- define "hivemq-platform.keystore-password" -}}
{{- if .service -}}
    {{- if .service.keystorePasswordSecretName -}}
        {{- $secretKey := .service.keystorePasswordSecretKey | default "keystore_password" | replace "." "_" -}}
        {{- printf "%s_%s_%s_%s_%s" .service.type .releaseName .service.keystorePasswordSecretName $secretKey "keystore_pass" -}}
    {{- else -}}
        {{- printf "%s_%s_%s_%s" .service.type .releaseName .service.keystoreSecretName "keystore_pass" -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Returns the placeholder name/EnvVar name to be used by the `config.xml` file for the private key password used by the TLS listeners.
This can only be used within a range of service values.
Format: <.Values.services.type>_<.Release.Name>_<.Values.services.keystoreSecretName>_<keystore_pass | keystore_private_pass>
Usage: {{ include "hivemq-platform.keystore-private-password" (dict "releaseName" $.Release.Name "service" $service ) }}
*/}}
{{- define "hivemq-platform.keystore-private-password" -}}
{{- if .service -}}
    {{- if or .service.keystorePrivatePassword .service.keystorePrivatePasswordSecretKey -}}
        {{- if .service.keystorePasswordSecretName -}}
            {{- $secretKey := .service.keystorePrivatePasswordSecretKey | default "keystore_password" | replace "." "_" -}}
            {{- printf "%s_%s_%s_%s_%s" .service.type .releaseName .service.keystorePasswordSecretName $secretKey "keystore_private_pass" -}}
        {{- else -}}
            {{- printf "%s_%s_%s_%s" .service.type .releaseName .service.keystoreSecretName "keystore_private_pass" -}}
        {{- end -}}
    {{- else -}}
        {{- printf "%s" (include "hivemq-platform.keystore-password" (dict "releaseName" .releaseName "service" .service)) -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Returns the placeholder name/EnvVar name to be used by the `config.xml` file for the truststore password used by the TLS listeners.
This can only be used within a range of service values.
Format:
    - <.Values.services.type>_<.Release.Name>_<.Values.services.truststoreSecretName>_<truststore_pass>
    - <.Values.services.type>_<.Release.Name>_<.Values.services.truststorePasswordSecretName>_<.Values.services.truststorePasswordSecretKey>_<truststore_pass>
Usage: {{ include "hivemq-platform.truststore-password" (dict "releaseName" $.Release.Name "service" $service) }}
*/}}
{{- define "hivemq-platform.truststore-password" -}}
{{- if .service -}}
    {{- if .service.truststorePasswordSecretName -}}
        {{- $secretKey := .service.truststorePasswordSecretKey | default "truststore_password" | replace "." "_" -}}
        {{- printf "%s_%s_%s_%s_%s" .service.type .releaseName .service.truststorePasswordSecretName $secretKey "truststore_pass" -}}
    {{- else -}}
        {{- printf "%s_%s_%s_%s" .service.type .releaseName .service.truststoreSecretName "truststore_pass" -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Gets the default Operator REST API port value.
Usage: {{ include "hivemq-platform.operator-rest-api-port" . }}
*/}}
{{- define "hivemq-platform.operator-rest-api-port" -}}
{{- 7979 }}
{{- end -}}

{{/*
Gets the default Health API port value.
Usage: {{ include "hivemq-platform.health-api-port" . }}
*/}}
{{- define "hivemq-platform.health-api-port" -}}
{{- 8889 }}
{{- end -}}

{{/*
Gets the metrics port value from the .Values.metrics value.
If metrics is disabled, the metrics port will be 0. Otherwise, it will use the `port` value defined for the metrics.
Usage: {{ include "hivemq-platform.metrics-port" . }}
*/}}
{{- define "hivemq-platform.metrics-port" -}}
{{- $metrics := .Values.metrics }}
{{- $metricsPort := 0 }}
{{- if $metrics.enabled }}
  {{- $metricsPort = $metrics.port }}
{{- end }}
{{- $metricsPort }}
{{- end -}}

{{/*
Gets the default cluster transport port value.
Usage: {{ include "hivemq-platform.cluster-transport-port" . }}
*/}}
{{- define "hivemq-platform.cluster-transport-port" -}}
{{- 7000 }}
{{- end -}}

{{/*
Normalizes extension input into a list.
- Starts with the `extensions` array as the base list.
- For each `extensionMap` entry with a matching array extension, merges the map entry on top (map wins per-field).
- For each `extensionMap` entry with no match in the array, appends it as a new extension (in alphabetical order of the map key).
- `extensionMap` entries set to null are skipped, so a null in an override values file removes an extension defined
  through `extensionMap`. A same-named entry in the `extensions` array is kept unchanged.
- Null-valued fields in the merged result are removed to avoid rendering empty values.
Usage: {{ include "hivemq-platform.normalize-extensions" . }}
*/}}
{{- define "hivemq-platform.normalize-extensions" -}}
  {{- $extensionMap := default (dict) .Values.extensionMap -}}
  {{- $extensions := list -}}
  {{- $processedExtensions := list -}}
  {{- range $extension := .Values.extensions -}}
    {{- if hasKey $extensionMap $extension.name -}}
      {{- $overriddenExtension := deepCopy $extension -}}
      {{- range $key, $val := index $extensionMap $extension.name -}}
        {{- if kindIs "invalid" $val -}}
          {{- $_ := unset $overriddenExtension $key -}}
        {{- else -}}
          {{- $_ := set $overriddenExtension $key $val -}}
        {{- end -}}
      {{- end -}}
      {{- $extensions = append $extensions $overriddenExtension -}}
    {{- else -}}
      {{- $extensions = append $extensions $extension -}}
    {{- end -}}
    {{- $processedExtensions = append $processedExtensions $extension.name -}}
  {{- end -}}
  {{- range $name, $extension := $extensionMap -}}
    {{- if and (not (kindIs "invalid" $extension)) (not (has $name $processedExtensions)) -}}
      {{- $extensions = append $extensions (merge (dict "name" $name) $extension) -}}
    {{- end -}}
  {{- end -}}
  {{- $extensions | toYaml -}}
{{- end -}}

{{/*
Validates all the exposed extensions.
- No duplicated extension names are defined.
- No extension contains `configMapName` and `secretName` defined simultaneously.
Expects the normalized extensions list as input.
Usage: {{ include "hivemq-platform.validate-extensions" $extensions }}
*/}}
{{- define "hivemq-platform.validate-extensions" -}}
{{- include "hivemq-platform.validate-duplicated-extension-names" . -}}
{{- include "hivemq-platform.validate-configmap-secret-extensions" . -}}
{{- end -}}

{{/*
Checks whether a PodDisruptionBudget value is set (key exists in the map and value is non-empty).
Returns "true" if the value is set, empty string otherwise.
Usage: {{ include "hivemq-platform.has-pdb-value" (dict "pdb" .Values.podDisruptionBudget "field" "minAvailable") }}
*/}}
{{- define "hivemq-platform.has-pdb-value" -}}
{{- if and (hasKey .pdb .field) (ne (toString (get .pdb .field)) "") -}}
true
{{- end -}}
{{- end -}}

{{/*
Validates the podDisruptionBudget configuration:
- If enabled, at least one of minAvailable/maxUnavailable must be set.
- minAvailable and maxUnavailable are mutually exclusive (K8s policy API requirement).
Usage: {{ include "hivemq-platform.validate-pod-disruption-budget" . }}
*/}}
{{- define "hivemq-platform.validate-pod-disruption-budget" -}}
{{- $pdb := .Values.podDisruptionBudget -}}
{{- if $pdb.enabled -}}
  {{- $hasMin := include "hivemq-platform.has-pdb-value" (dict "pdb" $pdb "field" "minAvailable") -}}
  {{- $hasMax := include "hivemq-platform.has-pdb-value" (dict "pdb" $pdb "field" "maxUnavailable") -}}
  {{- if and (not $hasMin) (not $hasMax) -}}
    {{- fail "`podDisruptionBudget.enabled` is `true` but neither `minAvailable` nor `maxUnavailable` was set. Set exactly one." -}}
  {{- end -}}
  {{- if and $hasMin $hasMax -}}
    {{- fail "`podDisruptionBudget.minAvailable` and `podDisruptionBudget.maxUnavailable` are mutually exclusive. Set exactly one." -}}
  {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates there is no duplicated extension names defined.
Expects the normalized extensions list as input.
Usage: {{ include "hivemq-platform.validate-duplicated-extension-names" $extensions }}
*/}}
{{- define "hivemq-platform.validate-duplicated-extension-names" -}}
{{- $extensionNamesList := list }}
{{- range $extension := . }}
  {{- if (has $extension.name $extensionNamesList) }}
    {{- fail (printf "\nFound duplicated extension name `%s`" $extension.name) }}
  {{- else }}
    {{- $extensionNamesList = $extension.name | append $extensionNamesList}}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates there is no enabled extension which defines both `configMapName` and `secretName` simultaneously.
Expects the normalized extensions list as input.
Usage: {{ include "hivemq-platform.validate-configmap-secret-extensions" $extensions }}
*/}}
{{- define "hivemq-platform.validate-configmap-secret-extensions" -}}
{{- range $extension := . }}
  {{- if and $extension.configMapName $extension.secretName }}
    {{- fail (printf "\nBoth `configMapName` and `secretName` values are set for extension `%s`. Only one can be defined at a time" $extension.name) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates all the exposed services.
- No duplicated service names are defined as part of the `.Values.services` values list.
- No duplicated HiveMQ listener names are defined as part of the `.Values.services` values list.
- No default ports (7979, 8889, 7000) are defined as part of the `containerPort` defined in the `.Values.services` values list.
- When migration.statefulSet flag is enabled, `.Values.services.legacyPortName` is mandatory.
- TLS/mTLS configuration values.
Usage: {{ include "hivemq-platform.validate-services" (dict "services" .Values.services "releaseName" $.Release.Name) }}
*/}}
{{- define "hivemq-platform.validate-services" -}}
{{- $services := .Values.services }}
{{- $releaseName := .Release.Name }}
{{- include "hivemq-platform.validate-duplicated-service-names" . -}}
{{- include "hivemq-platform.validate-duplicated-listener-names" . -}}
{{- include "hivemq-platform.validate-service-container-ports" . -}}
{{- include "hivemq-platform.validate-default-service-ports" . -}}
{{- include "hivemq-platform.validate-service-node-ports" . -}}
{{- include "hivemq-platform.validate-metrics-services" . -}}
{{- include "hivemq-platform.validate-hivemq-proxy-protocol-services" . -}}
{{- include "hivemq-platform.validate-hivemq-listener-name-services" . -}}
{{- include "hivemq-platform.validate-tls-protocols-services" . -}}
{{- include "hivemq-platform.validate-cipher-suites-services" . -}}
{{- include "hivemq-platform.validate-client-authentication-mode-services" . -}}
{{- include "hivemq-platform.validate-hivemq-connect-overload-protection" . -}}
{{- include "hivemq-platform.validate-hivemq-websocket-path" . -}}
{{- include "hivemq-platform.validate-external-traffic-policy" . -}}
{{- include "hivemq-platform.validate-legacy-services" . -}}
{{- include "hivemq-platform.validate-truststore" . }}
{{- include "hivemq-platform.validate-keystore" . }}
{{- end -}}

{{/*
Validates there is no duplicated service name defined on exposed services.
Usage: {{ include "hivemq-platform.validate-duplicated-service-ports" . }}
*/}}
{{- define "hivemq-platform.validate-duplicated-service-names" -}}
{{- $services := .Values.services }}
{{- $releaseName := .Release.Name }}
{{- $serviceNamesDict := dict }}
{{- $serviceName := "" }}
{{- range $service := $services }}
  {{- $serviceName = (include "hivemq-platform.range-service-name" (dict "name" $service.name "releaseName" $releaseName "type" $service.type "port" $service.port "containerPort" $service.containerPort "legacyPortName" $service.legacyPortName)) }}
  {{- if (hasKey $serviceNamesDict $serviceName) }}
    {{- $matchingService := get $serviceNamesDict $serviceName }}
    {{- if not (eq $matchingService.exposed $service.exposed) }}
        {{- fail (printf "\nAmbiguous definition found for service %s (set as exposed and not exposed)" $serviceName) }}
    {{- else }}
        {{- fail (printf "\nFound duplicated service name %s" $serviceName) }}
    {{- end }}
  {{- else }}
    {{- $serviceNamesDict = set $serviceNamesDict $serviceName $service }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates there is no duplicated HiveMQ listener name defined on exposed services.
Usage: {{ include "hivemq-platform.validate-duplicated-listener-names" . }}
*/}}
{{- define "hivemq-platform.validate-duplicated-listener-names" -}}
{{- $services := .Values.services }}
{{- $listenerNamesList := list }}
{{- $listenerName := "" }}
{{- range $service := $services }}
  {{- $listenerName = $service.hivemqListenerName }}
  {{- if and $listenerName $service.exposed (has $listenerName $listenerNamesList) }}
    {{- fail (printf "\nFound duplicated HiveMQ listener name `%s`" $listenerName) }}
  {{- end }}
  {{- $listenerNamesList = $listenerName | append $listenerNamesList}}
{{- end }}
{{- end -}}

{{/*
Validates there is no duplicated container port for different service types.
Usage: {{ include "hivemq-platform.validate-service-container-ports" . }}
*/}}
{{- define "hivemq-platform.validate-service-container-ports" -}}
{{- $services := .Values.services }}
{{- $servicesDict := dict }}
{{- range $service := $services }}
  {{- $containerPort := $service.containerPort | toString }}
  {{- if (hasKey $servicesDict $containerPort) }}
    {{- $matchingServiceContainerPort := get $servicesDict $containerPort }}
    {{- if and ($service.exposed) (not (eq $matchingServiceContainerPort.type $service.type)) }}
        {{- fail (printf "\nServices with same container port (%s) but different types cannot be set" $containerPort) }}
    {{- end }}
  {{- else if $service.exposed }}
    {{- $servicesDict = set $servicesDict $containerPort $service }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates there is no default `containerPort` (7979, 8889, 7000) defined as part of the exposed services ports.
Usage: {{ include "hivemq-platform.validate-default-service-ports" . }}
*/}}
{{- define "hivemq-platform.validate-default-service-ports" -}}
{{- $services := .Values.services }}
{{- $defaultPortsList := list }}
{{- $defaultPortsList = ( include "hivemq-platform.operator-rest-api-port" . | int64 ) | append $defaultPortsList }}
{{- $defaultPortsList = ( include "hivemq-platform.health-api-port" . | int64 ) | append $defaultPortsList }}
{{- $defaultPortsList = ( include "hivemq-platform.cluster-transport-port" . | int64 ) | append $defaultPortsList }}
{{- range $service := $services }}
  {{- if and $service.exposed (has (int64 $service.containerPort) $defaultPortsList) }}
    {{- fail (printf "\nContainer port %d in service `%s` already exists as part of one of the predefined ports (%s)" (int64 $service.containerPort) $service.type (join ", " $defaultPortsList)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates `nodePort` value is only set with serviceType `NodePort`.
Usage: {{ include "hivemq-platform.validate-service-node-ports" . }}
*/}}
{{- define "hivemq-platform.validate-service-node-ports" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- $serviceType := ternary $service.serviceType $service.type (hasKey $service "serviceType") -}}
  {{- if and $service.exposed $service.nodePort (not (eq $serviceType "NodePort")) }}
    {{- fail (printf "\nService type `%s` with container port `%d` cannot use `nodePort` value" $serviceType (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates legacy services to make sure:
- No `legacyPortName` value is used when the `migration.statufulSet` value is disabled.
- No `port` value is used when the `migration.statefulSet` value is enabled.
Usage: {{ include "hivemq-platform.validate-duplicated-service-ports" . }}
*/}}
{{- define "hivemq-platform.validate-legacy-services" -}}
{{- $services := .Values.services }}
{{- $hasStatefulSetMigration := ( include "hivemq-platform.has-legacy-statefulset-migration" . ) }}
{{- range $service := $services }}
  {{- if and ($service.exposed) ($hasStatefulSetMigration) (hasKey $service "port") }}
    {{- fail (printf "\nService type `%s` with container port `%d` cannot use `port` value as `migration.statefulSet` value is enabled" $service.type (int64 $service.containerPort)) }}
  {{- end }}
  {{- if and ($service.exposed) (not $hasStatefulSetMigration) (hasKey $service "legacyPortName") }}
    {{- fail (printf "\nService type `%s` with container port `%d` cannot use `legacyPortName` value as `migration.statefulSet` value is disabled" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that the metrics services defined:
- Match their container port with the HiveMQ Prometheus extension port defined in the `metrics.port`.
Usage: {{ include "hivemq-platform.validate-metrics-services" . }}
*/}}
{{- define "hivemq-platform.validate-metrics-services" -}}
{{- $services := .Values.services }}
{{- $metricsPort := (include "hivemq-platform.metrics-port" .) }}
{{- range $service := $services }}
  {{- if and (eq $service.type "metrics") ($service.exposed) (not (eq (int64 $service.containerPort) (int64 $metricsPort))) }}
    {{- fail (printf "\nService type `metrics` with container port `%d` cannot be different than the metrics port `%d` defined for the HiveMQ Prometheus extension value as `metrics.port`" (int64 $service.containerPort) (int64 $metricsPort)) }}
    {{- break }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that proxy protocol value is only used by either MQTT or WebSocket services and the service is exposed.
Usage: {{ include "hivemq-platform.validate-hivemq-proxy-protocol-services" . }}
*/}}
{{- define "hivemq-platform.validate-hivemq-proxy-protocol-services" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "hivemqProxyProtocol") (and (not (eq $service.type "mqtt")) (not (eq $service.type "websocket"))) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `hivemqProxyProtocol` value. HiveMQ PROXY protocol is only supported by MQTT and WebSocket services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that HiveMQ listener name value is only used by either MQTT or WebSocket services and the service is exposed.
Usage: {{ include "hivemq-platform.validate-hivemq-listener-name-services" . }}
*/}}
{{- define "hivemq-platform.validate-hivemq-listener-name-services" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "hivemqListenerName") (and (not (eq $service.type "mqtt")) (not (eq $service.type "websocket")) (not (eq $service.type "rest-api"))) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `hivemqListenerName` value. HiveMQ listener names are only supported by MQTT, WebSocket and REST API services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that the TLS protocols value is only used by secure services.
Usage: {{ include "hivemq-platform.validate-tls-protocols-services" . }}
*/}}
{{- define "hivemq-platform.validate-tls-protocols-services" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "tlsProtocols") (not (hasKey $service "keystoreSecretName")) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `tlsProtocols` value. TLS protocols are only supported by secure services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that the Cipher suites value are only used by secure services.
Usage: {{ include "hivemq-platform.validate-cipher-suites-services" . }}
*/}}
{{- define "hivemq-platform.validate-cipher-suites-services" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "tlsCipherSuites") (not (hasKey $service "keystoreSecretName")) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `tlsCipherSuites` value. Cipher suites are only supported by secure services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that the Client Authentication Mode value is only used by either secure MQTT or secure WebSocket services.
Usage: {{ include "hivemq-platform.validate-client-authentication-mode-services" . }}
*/}}
{{- define "hivemq-platform.validate-client-authentication-mode-services" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if not $service.exposed }}
    {{- break }}
  {{- end }}
  {{- if and (or (eq $service.type "mqtt") (eq $service.type "websocket")) (hasKey $service "keystoreSecretName") }}
    {{- break }}
  {{- end }}
  {{- if hasKey $service "tlsClientAuthenticationMode" }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `tlsClientAuthenticationMode` value. Client Authentication Mode is only supported by secure MQTT or secure WebSocket services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that HiveMQ Connect Overload Protection value is only used by either MQTT or WebSocket services and the service is exposed.
Usage: {{ include "hivemq-platform.validate-hivemq-connect-overload-protection" . }}
*/}}
{{- define "hivemq-platform.validate-hivemq-connect-overload-protection" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "hivemqConnectOverloadProtection") (and (not (eq $service.type "mqtt")) (not (eq $service.type "websocket"))) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `hivemqConnectOverloadProtection` value. HiveMQ Connect Overload Protection is only supported by MQTT and WebSocket services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that HiveMQ WebSocket path is only used by WebSocket services when the service is exposed.
Usage: {{ include "hivemq-platform.validate-hivemq-websocket-path" . }}
*/}}
{{- define "hivemq-platform.validate-hivemq-websocket-path" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "path") (not (eq $service.type "websocket")) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `path` value. HiveMQ WebSocket path is only supported by WebSocket services" $service.type (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates that external traffic policy value is only present when the service type value is set to either NodePort or LoadBalancer
and the service is exposed.
Usage: {{ include "hivemq-platform.validate-external-traffic-policy" . }}
*/}}
{{- define "hivemq-platform.validate-external-traffic-policy" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
  {{- if and ($service.exposed) (hasKey $service "externalTrafficPolicy") (not (hasKey $service "serviceType")) }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `externalTrafficPolicy` value but `serviceType` value is not defined. Service type value is mandatory when using external traffic policy" $service.type (int64 $service.containerPort)) }}
  {{- end }}
  {{- if and ($service.exposed) (hasKey $service "externalTrafficPolicy") (hasKey $service "serviceType") (and (not (eq $service.serviceType "NodePort")) (not (eq $service.serviceType "LoadBalancer")) )  }}
    {{- fail (printf "\nService type `%s` with container port `%d` is using `externalTrafficPolicy` value. External traffic policy is only supported by NodePort and LoadBalancer service types" $service.serviceType (int64 $service.containerPort)) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates `runAsNonRoot` and `runAsUser` has a valid combination for the PodSecurityContext or SecurityContext.
Params:
- securityContext: Either `.Values.nodes.podSecurityContext` or `.Values.nodes.containerSecurityContext` values.
Usage: {{- include "hivemq-platform.validate-run-as-user-security-context" .Values.nodes.podSecurityContext }}
*/}}
{{- define "hivemq-platform.validate-run-as-user-security-context" -}}
{{- $securityContext := . -}}
{{- if and (hasKey $securityContext "runAsNonRoot") (hasKey $securityContext "runAsUser") }}
    {{- if and (eq $securityContext.runAsNonRoot true) (eq ($securityContext.runAsUser | toString) "0") }}
        {{- fail (printf "\n`runAsNonRoot` is set to `true` but `runAsUser` is set to `0` (root)") }}
    {{- end }}
    {{- if and (eq $securityContext.runAsNonRoot false) (ne ($securityContext.runAsUser | toString) "0") }}
        {{- fail (printf "\n`runAsNonRoot` is set to `false` but `runAsUser` is not set to `0` (root)") }}
    {{- end }}
{{- end }}
{{- end -}}

{{/*
Generates the runAsNonRoot, runAsUser and runAsGroup fields for the PodSecurityContext or the SecurityContext.
Params:
- securityContext: Either `.Values.nodes.podSecurityContext` or `.Values.nodes.containerSecurityContext` values.
- indentation: Number of spaces to use for the indentation.
Usage: {{ include "hivemq-platform.generate-run-as-security-context" (dict "securityContext" .Values.nodes.podSecurityContext "indentation" 12) }}
*/}}
{{- define "hivemq-platform.generate-run-as-security-context" -}}
{{- $securityContext := .securityContext -}}
{{- $indentation := .indentation -}}
{{- if hasKey $securityContext "runAsNonRoot" -}}
    {{- printf "runAsNonRoot: %v" $securityContext.runAsNonRoot | nindent $indentation -}}
    {{- if eq $securityContext.runAsNonRoot false -}}
        {{- printf "runAsUser: 0" | nindent $indentation -}}
    {{- else if hasKey $securityContext "runAsUser" -}}
        {{- printf "runAsUser: %v" $securityContext.runAsUser | nindent $indentation -}}
    {{- else -}}
        {{- printf "runAsUser: 10000" | nindent $indentation -}}
    {{- end -}}
    {{- printf "runAsGroup: %v" ($securityContext.runAsGroup | default 0) | nindent $indentation -}}
{{- else -}}
    {{- if hasKey $securityContext "runAsUser" -}}
        {{- printf "runAsUser: %v" $securityContext.runAsUser | nindent $indentation -}}
    {{- end -}}
    {{- if hasKey $securityContext "runAsGroup" -}}
        {{- printf "runAsGroup: %v" $securityContext.runAsGroup | default 0 | nindent $indentation -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates that the additionalVolumes values have a valid combination:
 - No duplicated volume mount is present for the same container
 - No duplicated volume mount path is present for the same container
 - No duplicated volumes with different types exist
Params:
- additionalVolumes: The `.Values.additionalVolumes` value.
Usage: {{- include "hivemq-platform.validate-additional-volumes" . }}
*/}}
{{- define "hivemq-platform.validate-additional-volumes" -}}
{{- $additionalVolumes := .Values.additionalVolumes }}
{{- $volumeMountNameList := list }}
{{- $volumeMountPathList := list }}
{{- $volumeTypesDict := dict }}
{{- $csiConfigs := dict }}

{{- /* validate at most one sharedPersistentVolumeClaim is defined as we cannot have duplicated EnvVars for the same */ -}}
{{- $sharedPvcCount := 0 }}
{{- range $additionalVolumes }}
  {{- if eq (.type | default "") "sharedPersistentVolumeClaim" }}
    {{- $sharedPvcCount = add $sharedPvcCount 1 }}
  {{- end }}
{{- end }}
{{- if gt (int $sharedPvcCount) 1 }}
  {{- fail (printf "\nOnly one `sharedPersistentVolumeClaim` volume type is allowed but %d were defined" (int $sharedPvcCount)) }}
{{- end }}

{{- /* add default volume mounts for license and TLS to validation lists */ -}}
{{- $hasLicense := ( include "hivemq-platform.has-license" . ) -}}
{{- if $hasLicense }}
  {{- $volumeMountNameList = "licenses#hivemq" | append $volumeMountNameList }}
  {{- $volumeMountPathList = "/opt/hivemq/license#hivemq" | append $volumeMountPathList }}
{{- end }}

{{- $hasKeystore := ( include "hivemq-platform.has-keystore" . ) -}}
{{- if $hasKeystore }}
  {{- $secretNames := include "hivemq-platform.get-tls-secret-names" . | splitList "," }}
  {{- range $secretName := $secretNames }}
    {{- $volumeMountNameList = (printf "%s#hivemq" $secretName) | append $volumeMountNameList}}
    {{- $volumeMountPathList = (printf "/tls-%s#hivemq" $secretName) | append $volumeMountPathList }}
  {{- end -}}
{{- end }}

{{- range $additionalVolume := $additionalVolumes }}
    {{- if not (hasKey $additionalVolume "type") }}
        {{- fail (printf "\n`type` value is mandatory for all of the `additionalVolumes` defined") }}
    {{- end -}}
    {{- if and (not (hasKey $additionalVolume "path")) (or (eq $additionalVolume.containerName "hivemq") (not (hasKey $additionalVolume "containerName"))) }}
        {{- fail (printf "\n`path` values is mandatory for all of the `additionalVolumes` defined for the `hivemq` container") }}
    {{- end -}}
    {{- if and (not (hasKey $additionalVolume "name")) (not (hasKey $additionalVolume "mountName")) }}
        {{- fail (printf "\nAt least one of `name` or `mountName` values must be defined") }}
    {{- end -}}
    {{- if and (or (eq $additionalVolume.type "configMap") (eq $additionalVolume.type "secret") (eq $additionalVolume.type "persistentVolumeClaim") (eq $additionalVolume.type "sharedPersistentVolumeClaim")) (not (hasKey $additionalVolume "name")) }}
        {{- fail (printf "\n`name` value is required for types \"configMap\", \"secret\", \"persistentVolumeClaim\" and \"sharedPersistentVolumeClaim\"") }}
    {{- end -}}
    {{- if and (eq $additionalVolume.type "projected") (not (hasKey $additionalVolume "projectedSources")) }}
        {{- fail (printf "\n`projectedSources` value is required for type \"projected\"") }}
    {{- end -}}
    {{- if and (not (eq $additionalVolume.type "projected")) (hasKey $additionalVolume "projectedSources") }}
        {{- fail (printf "\n`projectedSources` value is only available for type \"projected\"") }}
    {{- end -}}
    {{- if and (eq $additionalVolume.type "csi") (not (hasKey $additionalVolume "csi")) }}
        {{- fail (printf "\n`csi` value is required for type \"csi\"") }}
    {{- end -}}
    {{- if and (not (eq $additionalVolume.type "csi")) (hasKey $additionalVolume "csi") }}
        {{- fail (printf "\n`csi` value is only available for type \"csi\"") }}
    {{- end -}}
    {{- if and (eq $additionalVolume.type "csi") (hasKey $additionalVolume "csi") (not (hasKey $additionalVolume.csi "driver")) }}
        {{- fail (printf "\n`csi.driver` value is required for type \"csi\"") }}
    {{- end -}}
    {{- if and (eq $additionalVolume.type "csi") (hasKey $additionalVolume "csi") }}
        {{- $csiVolumeName := $additionalVolume.mountName | default $additionalVolume.name }}
        {{- if hasKey $csiConfigs $csiVolumeName }}
            {{- if ne (toJson (get $csiConfigs $csiVolumeName)) (toJson $additionalVolume.csi) }}
                {{- fail (printf "\n`csi` configuration for volume %q must be identical across all `additionalVolumes` entries that share the same `mountName`" $csiVolumeName) }}
            {{- end }}
        {{- else }}
            {{- $_ := set $csiConfigs $csiVolumeName $additionalVolume.csi }}
        {{- end }}
        {{- if hasKey $additionalVolume.csi "driver" }}
            {{- $isHiveMQPlatformCRDPresent := $.Capabilities.APIVersions.Has "hivemq.com/v1" }}
            {{- if $isHiveMQPlatformCRDPresent }}
                {{- $csiDriver := lookup "storage.k8s.io/v1" "CSIDriver" "" $additionalVolume.csi.driver }}
                {{- if not $csiDriver }}
                    {{- fail (printf "\nCSI driver %q is not installed in the cluster. Ensure the CSI driver is deployed before installing the HiveMQ Platform." $additionalVolume.csi.driver) }}
                {{- end }}
            {{- end }}
        {{- end }}
    {{- end -}}
    {{- if and (not (eq $additionalVolume.type "sharedPersistentVolumeClaim")) (hasKey $additionalVolume "hivemqFolders") }}
        {{- fail (printf "\n`hivemqFolders` value is only available for type \"sharedPersistentVolumeClaim\"") }}
    {{- end -}}
    {{- if and (eq $additionalVolume.type "sharedPersistentVolumeClaim") (hasKey $additionalVolume "subPath") }}
        {{- fail (printf "\n`subPath` value is not allowed for type \"sharedPersistentVolumeClaim\". Use `hivemqFolders` instead") }}
    {{- end -}}
    {{- if eq $additionalVolume.type "sharedPersistentVolumeClaim" }}
        {{- $sharedPvcContainerName := $additionalVolume.containerName | default "hivemq" }}
        {{- if ne $sharedPvcContainerName "hivemq" }}
            {{- fail (printf "\n`sharedPersistentVolumeClaim` volume type is only allowed for the `hivemq` container") }}
        {{- end -}}
        {{- $effectiveVolumeName := $additionalVolume.mountName | default $additionalVolume.name }}
        {{- $matchingVCT := false }}
        {{- range $.Values.volumeClaimTemplates }}
            {{- if eq (.metadata.name | default "") $effectiveVolumeName }}
                {{- $matchingVCT = true }}
            {{- end }}
        {{- end }}
        {{- if not $matchingVCT }}
            {{- fail (printf "\n`sharedPersistentVolumeClaim` volume type requires a matching `volumeClaimTemplates` entry with name `%s`" $effectiveVolumeName) }}
        {{- end -}}
        {{- if eq $additionalVolume.path "/opt/hivemq" }}
            {{- fail (printf "\n`path` value `/opt/hivemq` is not allowed for `sharedPersistentVolumeClaim` volume type. Use a subdirectory instead (e.g. `/opt/hivemq/pvc`)") }}
        {{- end -}}
        {{- if not (hasKey $additionalVolume "hivemqFolders") }}
            {{- fail (printf "\n`hivemqFolders` is required for `sharedPersistentVolumeClaim` volume type. Define at least one key (data, log, heapDump, backup, audit)") }}
        {{- else }}
            {{- $subPathKeys := list "data" "log" "heapDump" "backup" "audit" }}
            {{- $hasAnyKey := false }}
            {{- range $subPathKeys }}
                {{- if hasKey $additionalVolume.hivemqFolders . }}
                    {{- $hasAnyKey = true }}
                {{- end }}
            {{- end }}
            {{- if not $hasAnyKey }}
                {{- fail (printf "\n`hivemqFolders` must contain at least one key (data, log, heapDump, backup, audit) for `sharedPersistentVolumeClaim` volume type") }}
            {{- end }}
            {{- $resolvedSubPaths := list }}
            {{- range $subPathKeys }}
                {{- if hasKey $additionalVolume.hivemqFolders . }}
                    {{- $subPathValue := index $additionalVolume.hivemqFolders . }}
                    {{- if has $subPathValue $resolvedSubPaths }}
                        {{- fail (printf "\nDuplicate subfolder name `%s` in `hivemqFolders` for `sharedPersistentVolumeClaim`" $subPathValue) }}
                    {{- end }}
                    {{- $resolvedSubPaths = $subPathValue | append $resolvedSubPaths }}
                {{- end }}
            {{- end }}
        {{- end }}
    {{- end -}}

    {{- $volumeName := "" }}
    {{- if $additionalVolume.mountName }}
        {{- $volumeName = $additionalVolume.mountName }}
    {{- else }}
        {{- $volumeName = $additionalVolume.name }}
    {{- end -}}

    {{- /* check for duplicates volume mounts within the same container */ -}}
    {{- $containerName := $additionalVolume.containerName | default "hivemq" }}
    {{- $volumeMountKey := printf "%s#%s" $volumeName $containerName }}
    {{- if has $volumeMountKey $volumeMountNameList }}
        {{- fail (printf "\nVolumeMount `%s` (name: `%s` value, mountName: `%s` value) is duplicated for container `%s`" $volumeName ($additionalVolume.name | default "") ($additionalVolume.mountName | default "") $containerName) }}
    {{- else }}
        {{- $volumeMountNameList = $volumeMountKey | append $volumeMountNameList }}
    {{- end }}

    {{- /* check for duplicates volume mount paths within the same container */ -}}
    {{- if hasKey $additionalVolume "path" }}
        {{- $hasSubPath := hasKey $additionalVolume "subPath" }}
        {{- $volumeMountPathKey := ternary (printf "%s-%s#%s" $additionalVolume.path $additionalVolume.subPath $containerName) (printf "%s#%s" $additionalVolume.path $containerName) ($hasSubPath) }}
        {{- if has $volumeMountPathKey $volumeMountPathList }}
            {{- $duplicatedPath := ternary (printf "%s/%s" $additionalVolume.path $additionalVolume.subPath) (printf "%s" $additionalVolume.path) ($hasSubPath) }}
            {{- fail (printf "\nVolumeMount path `%s` (path: `%s` value, subPath: `%s` value) is duplicated for container `%s`" $duplicatedPath $additionalVolume.path ($additionalVolume.subPath | default "") $containerName) }}
        {{- else }}
            {{- $volumeMountPathList = $volumeMountPathKey | append $volumeMountPathList }}
        {{- end }}
    {{- end }}

    {{- /* volumes can only be defined with same name and same type */ -}}
    {{- $existingType := get $volumeTypesDict $volumeName }}
    {{- if and $existingType (ne $existingType $additionalVolume.type) }}
        {{- fail (printf "\nVolume `%s` (name: `%s` value, mountName: `%s` value) is defined more than once but with different types" $volumeName ($additionalVolume.name | default "") ($additionalVolume.mountName | default "")) }}
    {{- end }}
    {{- $volumeTypesDict = set $volumeTypesDict $volumeName $additionalVolume.type }}
{{- end -}}
{{- end -}}

{{/*
Validate monitored resources configuration.
 - Ensures no duplicate ConfigMap or Secret names are defined.
 - Ensures no duplicate files are defined within the same resource.
 - Checks for conflicts with the automatically monitored HiveMQ Data Intelligence Secrets.
Usage: {{- include "hivemq-platform.validate-monitored-resources" . -}}
*/}}
{{- define "hivemq-platform.validate-monitored-resources" -}}
{{- $configMapNamesList := list }}
{{- $secretNamesList := list }}
{{- $dataIntelligenceSecretNamesList := list }}
{{- if include "hivemq-platform.has-data-intelligence-connection-string" . }}
  {{- $dataIntelligenceSecretNamesList = .Values.dataIntelligence.server.connectionStringSecretName | append $dataIntelligenceSecretNamesList }}
{{- end }}
{{- range $resource := .Values.monitoredResources }}
  {{- if eq $resource.type "ConfigMap" }}
    {{- if has $resource.name $configMapNamesList }}
      {{- fail (printf "\nFound duplicated ConfigMap name '%s' for `monitoredResources`" $resource.name) }}
    {{- end }}
    {{- $configMapNamesList = $resource.name | append $configMapNamesList }}
  {{- else }}
    {{- if has $resource.name $secretNamesList }}
      {{- fail (printf "\nFound duplicated Secret name '%s' for `monitoredResources`" $resource.name) }}
    {{- end }}
    {{- if has $resource.name $dataIntelligenceSecretNamesList }}
      {{- fail (printf "\nThe HiveMQ Data Intelligence Secret '%s' is automatically monitored. Please remove it from `monitoredResources`" $resource.name) }}
    {{- end }}
    {{- $secretNamesList = $resource.name | append $secretNamesList }}
  {{- end }}
  {{- if $resource.files }}
    {{- $filesList := list }}
    {{- range $file := $resource.files }}
      {{- if has $file $filesList }}
        {{- fail (printf "\nFound duplicated file '%s' in %s %s for `monitoredResources`" $file $resource.name $resource.type) }}
      {{- end }}
      {{- $filesList = $file | append $filesList }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates:
- No duplicated EnvVars are defined in the `.Values.nodes.env` value.
- No default Platform EnvVar is set through `.Values.nodes.env`.
Usage: {{ include "hivemq-platform.validate-env-vars" . }}
*/}}
{{- define "hivemq-platform.validate-env-vars" -}}
{{- include "hivemq-platform.validate-duplicated-env-vars" . -}}
{{- include "hivemq-platform.validate-default-env-vars" . -}}
{{- end -}}

{{/*
Validates there is no duplicated EnvVars defined in the `.Values.env` value.
Usage: {{- include "hivemq-platform.validate-duplicated-env-vars" . }}
*/}}
{{- define "hivemq-platform.validate-duplicated-env-vars" -}}
{{- $envList := list }}
{{- range .Values.nodes.env }}
  {{- if has .name $envList }}
    {{- fail (printf "\nDuplicated environment variable `%s` found in the `.nodes.env` value" .name) }}
  {{- else }}
    {{- $envList = .name | append $envList}}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates no default Platform EnvVar is set through `.Values.nodes.env`. Otherwise they may clash with the defaults already set.
Usage: {{- include "hivemq-platform.validate-default-operator-env-vars" . }}
*/}}
{{- define "hivemq-platform.validate-default-env-vars" -}}
{{- $defaultEnvs := list "JAVA_OPTS"}}
{{- $sharedPvcFolderEnvVars := dict "data" "HIVEMQ_DATA_FOLDER" "log" "HIVEMQ_LOG_FOLDER" "heapDump" "HIVEMQ_HEAPDUMP_FOLDER" "backup" "HIVEMQ_BACKUP_FOLDER" "audit" "HIVEMQ_AUDIT_FOLDER" }}
{{- $generatedFolderEnvVars := list }}
{{- range .Values.additionalVolumes }}
  {{- if eq (.type | default "") "sharedPersistentVolumeClaim" }}
    {{- range $folderKey, $folderName := (.hivemqFolders | default dict) }}
      {{- $generatedFolderEnvVars = append $generatedFolderEnvVars (get $sharedPvcFolderEnvVars $folderKey) }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $hasDataIntelligenceConnectionString := ( include "hivemq-platform.has-data-intelligence-connection-string" . ) }}
{{- $hasDataIntelligenceClustering := ( include "hivemq-platform.has-data-intelligence-clustering" . ) }}
{{- range .Values.nodes.env }}
  {{- if eq .name "HIVEMQ_CLUSTERING_BOOTSTRAP" }}
    {{- fail (printf "\nHIVEMQ_CLUSTERING_BOOTSTRAP environment variable cannot be set") }}
  {{- end }}
  {{- if and (eq .name "HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING") $hasDataIntelligenceConnectionString }}
    {{- fail (printf "\nHIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING environment variable cannot be set") }}
  {{- end }}
  {{- if and (eq .name "HIVEMQ_LOG_BASED_CLUSTERING_ENABLED") $hasDataIntelligenceClustering }}
    {{- fail (printf "\nHIVEMQ_LOG_BASED_CLUSTERING_ENABLED environment variable cannot be set when HiveMQ Data Intelligence clustering is enabled, as it overrides the rendered log-based clustering configuration") }}
  {{- end }}
  {{- if has .name $generatedFolderEnvVars }}
    {{- fail (printf "\n`%s` environment variable cannot be set via `.nodes.env`, as the `sharedPersistentVolumeClaim` volume type already redirects this HiveMQ folder" .name) }}
  {{- end }}
  {{- if has .name $defaultEnvs }}
    {{- fail (printf "\nDefault environment variable `%s` for the HiveMQ Platform is not allowed to be set via `.nodes.env` value. Please use the corresponding values instead" .name) }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Checks if any `sharedPersistentVolumeClaim` additional volume is configured.
Returns: "true" if found, empty string otherwise.
Usage: {{ include "hivemq-platform.has-shared-pvc" . }}
*/}}
{{- define "hivemq-platform.has-shared-pvc" -}}
{{- $found := "" }}
{{- range .Values.additionalVolumes }}
  {{- if eq (.type | default "") "sharedPersistentVolumeClaim" }}
    {{- $found = "true" }}
  {{- end }}
{{- end }}
{{- $found }}
{{- end -}}

{{/*
Generates environment variables for `sharedPersistentVolumeClaim` volumes.
Only the keys listed in `hivemqFolders` generate the corresponding environment variables.
Usage: {{ include "hivemq-platform.get-shared-pvc-env-vars" . }}
*/}}
{{- define "hivemq-platform.get-shared-pvc-env-vars" -}}
{{- range .Values.additionalVolumes }}
  {{- if and (eq (.type | default "") "sharedPersistentVolumeClaim") (hasKey . "hivemqFolders") }}
    {{- $basePath := .path }}
    {{- if hasKey .hivemqFolders "data" }}
- name: HIVEMQ_DATA_FOLDER
  value: {{ printf "%s/%s" $basePath .hivemqFolders.data | quote }}
    {{- end }}
    {{- if hasKey .hivemqFolders "log" }}
- name: HIVEMQ_LOG_FOLDER
  value: {{ printf "%s/%s" $basePath .hivemqFolders.log | quote }}
    {{- end }}
    {{- if hasKey .hivemqFolders "heapDump" }}
- name: HIVEMQ_HEAPDUMP_FOLDER
  value: {{ printf "%s/%s" $basePath .hivemqFolders.heapDump | quote }}
    {{- end }}
    {{- if hasKey .hivemqFolders "backup" }}
- name: HIVEMQ_BACKUP_FOLDER
  value: {{ printf "%s/%s" $basePath .hivemqFolders.backup | quote }}
    {{- end }}
    {{- if hasKey .hivemqFolders "audit" }}
- name: HIVEMQ_AUDIT_FOLDER
  value: {{ printf "%s/%s" $basePath .hivemqFolders.audit | quote }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
Validates the broker license, additional broker licenses, the enterprise extension licenses and the Data Hub license so:
 - When the `license.create` value is enabled, at least one license content is defined.
 - Only one of `data` or `overrideLicense` are set, and not both.
 - No duplicated "license.lic" Secret entries is found for additional broker licenses.
Usage: {{ include "hivemq-platform.validate-licenses" . }}
*/}}
{{- define "hivemq-platform.validate-licenses" -}}
{{- $licenseContentExists := "" -}}
{{- if .Values.license.create -}}
    {{- include "hivemq-platform.validate-license-content" (dict "licenses" .Values.license.additionalLicenses "licenseLabel" "Additional HiveMQ Broker" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) -}}
    {{- include "hivemq-platform.validate-license-content" (dict "licenses" .Values.license.extensions "licenseLabel" "HiveMQ Enterprise Extension" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) -}}
    {{- include "hivemq-platform.validate-license-content" (dict "licenses" .Values.license.dataHub "licenseLabel" "HiveMQ Data Hub" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) -}}
    {{- if and (not .Values.license.overrideLicense) (not .Values.license.data) (not .Values.license.additionalLicenses) (not .Values.license.extensions) (not .Values.license.dataHub) -}}
        {{- fail (printf "\nHiveMQ Platform license content cannot be empty") -}}
    {{- end -}}
    {{- if and .Values.license.data .Values.license.overrideLicense -}}
        {{- fail (printf "\nBoth `data` and `overrideLicense` values are set for the HiveMQ Broker license content. Please, use only one of them") -}}
    {{- end -}}
    {{- include "hivemq-platform.validate-duplicated-additional-broker-license" . -}}
    {{- include "hivemq-platform.validate-base64-encoded-license-data" (dict "data" .Values.license.data "label" "HiveMQ Broker" "licenseName" "license.lic" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) -}}
{{- end -}}
{{- end -}}

{{/*
Validates the licenses content within a range function:
 - At least either `data` or `overrideLicense` is not empty.
 - Only one of `data` or `overrideLicense` are set, and not both.
 - When `isLicenseBase64Encoded` is set to `true`, `data` is Base64 encoded.
Usage: {{ include "hivemq-platform.validate-license-content" (dict "licenses" .licenses "licenseLabel" "HiveMQ Enterprise Extension" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) }}
*/}}
{{- define "hivemq-platform.validate-license-content" -}}
{{- $label := .licenseLabel -}}
{{- $isLicenseBase64Encoded := .isLicenseBase64Encoded -}}
{{- range $licenseName, $license := .licenses -}}
    {{- if and (not (hasKey $license "data")) (not (hasKey $license "overrideLicense")) -}}
        {{- fail (printf "\nInvalid values for setting the %s '%s' license content. Only `data` or `overrideLicense` values are allowed" $label $licenseName) }}
    {{- else if and (not $license.data) (not $license.overrideLicense) -}}
        {{- fail (printf "\n%s '%s' license content cannot be empty. Please, use either `data` or `overrideLicense` values" $label $licenseName) }}
    {{- else if and $license.data $license.overrideLicense -}}
        {{- fail (printf "\nBoth `data` and `overrideLicense` values are set for the %s '%s' license content. Please, use only one of them" $label $licenseName) }}
    {{- end -}}
    {{- include "hivemq-platform.validate-base64-encoded-license-data" (dict "data" $license.data "label" $label "licenseName" $licenseName "isLicenseBase64Encoded" $isLicenseBase64Encoded) -}}
{{- end -}}
{{- end -}}

{{/*
Validates there is no "license.lic" defined in the additional broker license values, so it doesn't clash with the default broker name.
Usage: {{ include "hivemq-platform.validate-duplicated-additional-broker-license" . }}
*/}}
{{- define "hivemq-platform.validate-duplicated-additional-broker-license" -}}
{{- if or .Values.license.data .Values.license.overrideLicense -}}
    {{- range $licenseName, $license := .Values.license.additionalLicenses -}}
      {{- if eq $licenseName "license" -}}
        {{- fail (printf "\nAdditional HiveMQ Broker license 'license' is already defined for the default broker license. Please, use a different license name") -}}
      {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates the data passed as parameter is a valid Base64 encoded string.
Usage: {{ include "hivemq-platform.validate-base64-encoded-license-data" (dict "data" .Values.license.data "label" "HiveMQ Enterprise Extension" "licenseName" "Kafka" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) }}
*/}}
{{- define "hivemq-platform.validate-base64-encoded-license-data" -}}
{{- if and .data .isLicenseBase64Encoded -}}
    {{- $original := .data -}}
    {{- $reencoded := $original | b64dec | b64enc -}}
    {{- if not (eq $original $reencoded) -}}
        {{- fail (printf "\n%s '%s' license data content is not a Base64 encoded string" .label .licenseName) }}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates Control Center credentials are only located in either plain text values or in a Kubernetes Secret and not both.
Usage: {{ include "hivemq-platform.validate-control-center-credentials" . }}
*/}}
{{- define "hivemq-platform.validate-control-center-credentials" -}}
{{- if and (.Values.controlCenter.credentialsSecret) (or .Values.controlCenter.username .Values.controlCenter.password) }}
    {{- fail (printf "\nEither `username` and `password` values are set along with the `credentialSecret` values for Control Center. Only one can be defined at a time") }}
{{- end }}
{{- end -}}

{{/*
Validates keystore configuration for the secured services:
 - Keystore mandatory value `keystoreSecretName` is present when configuring TLS.
 - Keystore password is present, either in the .keystorePassword or .keystorePasswordSecretName values.
 - Keystore password is not set in both .keystorePassword and .keystorePasswordSecretName values.
Usage: {{ include "hivemq-platform.validate-keystore" . }}
*/}}
{{- define "hivemq-platform.validate-keystore" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
    {{- $hasKeystore := or (hasKey $service "keystoreSecretName") (hasKey $service "keystoreSecretKey") (hasKey $service "keystorePassword") (hasKey $service "keystorePassword") (hasKey $service "keystorePrivatePassword") (hasKey $service "keystorePasswordSecretName") (hasKey $service "keystorePasswordSecretKey") (hasKey $service "keystorePrivatePasswordSecretKey") }}
    {{- if and $service.exposed $hasKeystore }}
        {{- $hasOptionalKeystoreValues := or (hasKey $service "keystoreSecretKey") (hasKey $service "keystorePassword") (hasKey $service "keystorePassword") (hasKey $service "keystorePrivatePassword") (hasKey $service "keystorePasswordSecretName") (hasKey $service "keystorePasswordSecretKey") (hasKey $service "keystorePrivatePasswordSecretKey") }}
        {{- if and $hasOptionalKeystoreValues (not $service.keystoreSecretName) }}
            {{- fail (printf "\nService type `%s` with container port `%d` is using truststore values without `keystoreSecretName` value. Keystore configuration requires mandatory `keystoreSecretName` value to be set for TLS" $service.type (int64 $service.containerPort)) }}
        {{- end }}
        {{- if and $service.keystorePassword $service.keystorePasswordSecretName }}
            {{- fail (printf "\nKeystore password for service type `%s` with container port `%d` is ambiguous. Both `keystorePassword` and `keystorePasswordSecretName` values are set" $service.type (int64 $service.containerPort)) }}
        {{- end }}
        {{- if and (not $service.keystorePassword) (not $service.keystorePasswordSecretName) }}
            {{- fail (printf "\nKeystore password for service type `%s` with container port `%d` should be set either as a string (keystorePassword) or as a secret name (keystorePasswordSecretName)" $service.type (int64 $service.containerPort)) }}
        {{- end }}
    {{- end }}
{{- end -}}
{{- end -}}

{{/*
Validates truststore configuration for the secured services:
 - Truststore mandatory value `truststoreSecretName` is present when configuring mTLS.
 - Truststore-related values can only be set for MQTT or WebSocket services.
 - Truststore-related values can only be set if keystoreSecretName is also present.
 - Truststore password is present, either in the .truststorePassword or .truststorePasswordSecretName values.
 - Truststore password is not set in both .truststorePassword and .truststorePasswordSecretName values.
Usage: {{ include "hivemq-platform.validate-truststore" . }}
*/}}
{{- define "hivemq-platform.validate-truststore" -}}
{{- $services := .Values.services }}
{{- range $service := $services }}
    {{- $hasTruststore := or (hasKey $service "truststoreSecretName") (hasKey $service "truststoreSecretKey") (hasKey $service "truststorePassword") (hasKey $service "truststorePasswordSecretName") (hasKey $service "truststorePasswordSecretKey") }}
    {{- if and $service.exposed $hasTruststore }}
        {{- if and (not (eq $service.type "mqtt")) (not (eq $service.type "websocket")) }}
            {{- fail (printf "\nService type `%s` with container port `%d` is using truststore values. Truststore configuration is only supported by MQTT or WebSocket services" $service.type (int64 $service.containerPort)) }}
        {{- end }}
        {{- $hasOptionalTruststoreValues := or (hasKey $service "truststoreSecretKey") (hasKey $service "truststorePassword") (hasKey $service "truststorePasswordSecretName") (hasKey $service "truststorePasswordSecretKey") }}
        {{- if and $hasOptionalTruststoreValues (not $service.truststoreSecretName) }}
            {{- fail (printf "\nService type `%s` with container port `%d` is using truststore values without `truststoreSecretName` value. Truststore configuration requires mandatory `truststoreSecretName` value to be set for mutual TLS" $service.type (int64 $service.containerPort)) }}
        {{- end }}
        {{- if not (hasKey $service "keystoreSecretName") }}
            {{- fail (printf "\nService type `%s` with container port `%d` is using truststore values without keystore values. Truststore configuration requires keystore configuration to be set for mutual TLS" $service.type (int64 $service.containerPort)) }}
        {{- end }}
        {{- if and $service.truststorePassword $service.truststorePasswordSecretName }}
            {{- fail (printf "\nTruststore password for service type `%s` with container port `%d` is ambiguous. Both `truststorePassword` and `truststorePasswordSecretName` values are set" $service.type (int64 $service.containerPort)) }}
        {{- end }}
        {{- if and (not $service.truststorePassword) (not $service.truststorePasswordSecretName) }}
            {{- fail (printf "\nTruststore password for service type `%s` with container port `%d` should be set either as a string (truststorePassword) or as a secret name (truststorePasswordSecretName)" $service.type (int64 $service.containerPort)) }}
        {{- end }}
    {{- end }}
{{- end -}}
{{- end -}}

{{/*
Generates the Secret entry for each of the licenses defined in the license value list passed as argument.
Usage: {{ include "hivemq-platform.generate-licenses-content" (dict "licenses" .licenses "licenseExtension" ".lic" "isLicenseBase64Encoded" .Values.license.isLicenseBase64Encoded) }}
*/}}
{{- define "hivemq-platform.generate-licenses-content" -}}
{{- $extension := .licenseExtension -}}
{{- $isLicenseBase64Encoded := .isLicenseBase64Encoded -}}
{{- range $licenseName, $license := .licenses -}}
    {{- if $license.data -}}
        {{- printf "%s%s: %s" $licenseName $extension $license.data | nindent 2 -}}
    {{- else if $license.overrideLicense -}}
        {{- printf "%s%s: |-" $licenseName $extension | nindent 2 -}}
        {{- if $isLicenseBase64Encoded -}}
            {{ range ($license.overrideLicense | b64enc) | toStrings -}}
                {{ . | nindent 4 -}}
            {{ end -}}
        {{- else -}}
            {{ range $license.overrideLicense | toStrings -}}
                {{ . | nindent 4 -}}
            {{ end -}}
        {{- end -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Check if there are services exposed with keystore
*/}}
{{- define "hivemq-platform.has-keystore" -}}
{{- range $key, $val := .Values.services }}
    {{- if and $val.exposed $val.keystoreSecretName }}
        {{- printf "found" }}
        {{- break }}
    {{- end }}
{{- end -}}
{{- end -}}

{{/*
Gets the list of unique TLS secret names from exposed services with keystores/truststores.
Returns a list of secret names that need to be mounted for TLS, comma separated.
Usage: {{- $tlsSecrets := include "hivemq-platform.get-tls-secret-names" . | splitList "," }}
*/}}
{{- define "hivemq-platform.get-tls-secret-names" -}}
{{- $secretNames := list }}
{{- range $service := .Values.services }}
  {{- if and $service.exposed $service.keystoreSecretName (not (has $service.keystoreSecretName $secretNames)) }}
    {{- $secretNames = $service.keystoreSecretName | append $secretNames}}
  {{- end -}}
  {{- if and $service.exposed $service.keystoreSecretName $service.truststoreSecretName }}
    {{- if not (has $service.truststoreSecretName $secretNames) }}
      {{- $secretNames = $service.truststoreSecretName | append $secretNames }}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- join "," $secretNames }}
{{- end -}}

{{/*
Get secret volume mount
 - Only add truststore if secret is set
*/}}
{{- define "hivemq-platform.get-tls-volume-mount" -}}
{{- $secretsNames := include "hivemq-platform.get-tls-secret-names" . | splitList "," }}
{{- range $name := $secretsNames }}
- name: {{ $name }}
  mountPath: /tls-{{ $name }}
  readOnly: true
{{- end -}}
{{- end -}}

{{/*
Gets the additional `hivemq` container volume mounts
Usage: {{ include "hivemq-platform.get-additional-volume-mounts" . }}
*/}}
{{- define "hivemq-platform.get-additional-volume-mounts" -}}
{{- range $additionalVolume := .Values.additionalVolumes }}
{{/* need to filter out those additional volumes whose `containerName` is different than `hivemq` or where the `containerName` is not present (defaults to `hivemq`) */}}
{{- if or (not (hasKey $additionalVolume "containerName")) (and (hasKey $additionalVolume "containerName") (eq $additionalVolume.containerName "hivemq")) }}
{{- if $additionalVolume.mountName }}
- name: {{ $additionalVolume.mountName }}
{{- else }}
- name: {{ $additionalVolume.name }}
{{- end }}
  {{- if $additionalVolume.subPath }}
  mountPath: {{ $additionalVolume.path }}/{{ $additionalVolume.subPath }}
  subPath: {{ $additionalVolume.subPath }}
  {{- else }}
  mountPath: {{ $additionalVolume.path }}
  {{- end }}
{{- end }}
{{- end -}}
{{- end -}}

{{/*
Checks if there is any HiveMQ Client Event History options set based on the `.Values.hivemqClientEventHistory` values
Params:
- hivemqClientEventHistory: The set of values from hivemqClientEventHistory
Returns:
- `true` if any of the expected values under the hivemqClientEventHistory top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-hivemq-client-event-history-config" }}
{{- $clientEventHistoryConfig := .hivemqClientEventHistory }}
{{- $contains := "" }}
{{- if or
    (hasKey $clientEventHistoryConfig "enabled")
    (hasKey $clientEventHistoryConfig "lifetime") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Checks if there is any HiveMQ Overload Protection options set based on the `.Values.hivemqOverloadProtection` values
Params:
- hivemqOverloadProtection: The set of values from hivemqOverloadProtection
Returns:
- `true` if any of the expected values under the hivemqOverloadProtection top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-overload-protection-config" }}
{{- $overloadProtectionConfig := .hivemqOverloadProtection }}
{{- $contains := "" }}
{{- if (hasKey $overloadProtectionConfig "enabled") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Checks if there is any HiveMQ Cluster Failure Detection options set based on the `.Values.hivemqClusterFailureDetection` values
Params:
- hivemqClusterFailureDetection: The set of values from `hivemqClusterFailureDetection`
Returns:
- `true` if any of the expected values under the `hivemqClusterFailureDetection` top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-cluster-failure-detection-config" }}
{{- $failureDetection := .hivemqClusterFailureDetection }}
{{- $contains := "" }}
{{- if or (hasKey $failureDetection "heartbeat") (hasKey $failureDetection "tcpHealthCheck") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Checks if there is any HiveMQ Cluster Replication options set based on the `.Values.hivemqClusterReplication` values
Params:
- hivemqClusterReplication: The set of values from `hivemqClusterReplication`
Returns:
- `true` if any of the expected values under the `hivemqClusterReplication` top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-cluster-replication-config" }}
{{- $replicationConfig := .hivemqClusterReplication }}
{{- $contains := "" }}
{{- if (hasKey $replicationConfig "replicaCount") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Checks if there is any HiveMQ restriction options set based on the `.Values.hivemqRestrictions` values
Params:
- hivemqRestrictions: The set of values from hivemqRestrictions
Returns:
- `true` if any of the expected values under the hivemqRestrictions top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-hivemq-restrictions-config" }}
{{- $restrictionsConfig := .hivemqRestrictions }}
{{- $contains := "" }}
{{- if or
    (hasKey $restrictionsConfig "maxConnections")
    (hasKey $restrictionsConfig "incomingBandwidthThrottling")
    (hasKey $restrictionsConfig "noConnectIdleTimeout")
    (hasKey $restrictionsConfig "maxClientIdLength")
    (hasKey $restrictionsConfig "maxTopicLength") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Checks if there is any HiveMQ MQTT options set based on the `.Values.hivemqMqtt` values
Params:
- hivemqMqtt: The set of values from hivemqMqtt
Returns:
- `true` if any of the expected values under the hivemqMqtt top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-hivemq-mqtt-config" }}
{{- $mqttConfig := .hivemqMqtt }}
{{- $contains := "" }}
{{- if or
    (hasKey $mqttConfig "sessionExpiryMaxInterval")
    (hasKey $mqttConfig "messageExpiryMaxInterval")
    (hasKey $mqttConfig "maxPacketSize")
    (hasKey $mqttConfig "serverReceiveMaximum")
    (hasKey $mqttConfig "keepAliveMax")
    (hasKey $mqttConfig "keepAliveAllowUnlimited")
    (hasKey $mqttConfig "topicAliasEnabled")
    (hasKey $mqttConfig "topicAliasMaxPerClient")
    (hasKey $mqttConfig "subscriptionIdentifier")
    (hasKey $mqttConfig "wildcardSubscriptions")
    (hasKey $mqttConfig "sharedSubscriptions")
    (hasKey $mqttConfig "maxQualityOfService")
    (hasKey $mqttConfig "retainedMessages")
    (hasKey $mqttConfig "queuedMessagesMaxSize")
    (hasKey $mqttConfig "queuedMessagesStrategy") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Validates the HiveMQ MQTT Add-on values:
 - The `triggers` value of the Client Lifecycle Topic add-on enables at least one trigger, as an
   empty `<triggers/>` element is a HiveMQ configuration error that prevents HiveMQ from starting.
 - The `clientDisconnected` trigger given as a map enables at least one initiator, as an empty
   `<client-disconnected/>` element would silently enable every initiator.
Usage: {{ include "hivemq-platform.validate-mqtt-addons" . }}
*/}}
{{- define "hivemq-platform.validate-mqtt-addons" -}}
{{- $clientLifecycleTopic := (.Values.hivemqMqttAddons).clientLifecycleTopic -}}
{{- if and $clientLifecycleTopic (hasKey $clientLifecycleTopic "triggers") -}}
    {{- $triggers := $clientLifecycleTopic.triggers -}}
    {{- $clientDisconnected := $triggers.clientDisconnected -}}
    {{- if kindIs "map" $clientDisconnected -}}
        {{- if not (or $clientDisconnected.client $clientDisconnected.server $clientDisconnected.sessionTakenOver $clientDisconnected.unspecified) -}}
            {{- fail (printf "\nThe `hivemqMqttAddons.clientLifecycleTopic.triggers.clientDisconnected` value enables no disconnect initiator. Enable at least one initiator, or set `clientDisconnected` to `true` (every initiator) or `false` (no disconnect events)") -}}
        {{- end -}}
    {{- end -}}
    {{- if not (or $triggers.clientConnected $clientDisconnected) -}}
        {{- fail (printf "\nThe `hivemqMqttAddons.clientLifecycleTopic.triggers` value enables no trigger, which HiveMQ rejects at startup. Set `clientConnected` or `clientDisconnected` to `true`, or remove the `triggers` value to publish every client lifecycle event") -}}
    {{- end -}}
{{- end -}}
{{- end -}}

{{/*
Checks if there is any HiveMQ MQTT Add-on options set based on the `.Values.hivemqMqttAddons` values
Params:
- hivemqMqttAddons: The set of values from hivemqMqttAddons
Returns:
- `true` if any of the expected values under the hivemqMqttAddons top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-hivemq-mqtt-addons-config" }}
{{- $mqttAddonsConfig := .hivemqMqttAddons }}
{{- $contains := "" }}
{{- if or
    (hasKey $mqttAddonsConfig "expiredMessagesTopic")
    (hasKey $mqttAddonsConfig "droppedMessagesTopic")
    (hasKey $mqttAddonsConfig "deadMessagesTopic")
    (hasKey $mqttAddonsConfig "clientLifecycleTopic") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Checks if there is any HiveMQ MQTT security options set based on the `.Values.hivemqMqttSecurity` values
Params:
- hivemqMqttSecurity: The set of values from hivemqMqttSecurity
Returns:
- `true` if any of the expected values under the hivemqMqttSecurity top level root value is present, empty string otherwise.
*/}}
{{- define "hivemq-platform.has-hivemq-mqtt-security-config" }}
{{- $mqttSecurityConfig := .hivemqMqttSecurity }}
{{- $contains := "" }}
{{- if or
    (hasKey $mqttSecurityConfig "allowEmptyClientId")
    (hasKey $mqttSecurityConfig "payloadFormatValidation")
    (hasKey $mqttSecurityConfig "utf8Validation")
    (hasKey $mqttSecurityConfig "allowRequestProblemInformation")
    (hasKey $mqttSecurityConfig "controlCenterAuditLog")
    (hasKey $mqttSecurityConfig "restApiAuditLog") }}
{{- $contains = true }}
{{- end }}
{{- $contains }}
{{- end }}

{{/*
Gets the volumes references. Filters out duplicated volumes by name and type
Usage: {{ include "hivemq-platform.get-additional-volumes" . }}
*/}}
{{- define "hivemq-platform.get-additional-volumes" -}}
{{- $volumeList := list }}
{{- range $volume := .Values.additionalVolumes -}}
{{- $volumeName := "" }}
{{- $volumeType := $volume.type }}
{{- if $volume.mountName }}
    {{- $volumeName = $volume.mountName }}
{{- else }}
    {{- $volumeName = $volume.name }}
{{- end -}}
{{- $volumeKey := printf "%s-%s" $volumeName $volumeType }}
{{- if not (has $volumeKey $volumeList) }}
- name: {{ $volumeName }}
  {{- if eq $volumeType "configMap" }}
  configMap:
    name: {{ $volume.name }}
  {{- else if eq $volumeType "secret" }}
  secret:
    secretName: {{ $volume.name }}
  {{- else if eq $volumeType "emptyDir" }}
  emptyDir: {}
  {{- else if or (eq $volumeType "persistentVolumeClaim") (eq $volumeType "sharedPersistentVolumeClaim") }}
  persistentVolumeClaim:
    claimName: {{ $volume.name }}
  {{- else if eq $volumeType "projected" }}
  projected:
    sources:
      {{- with $volume.projectedSources }}
      {{- toYaml . | nindent 6 }}
      {{- end }}
  {{- else if eq $volumeType "csi" }}
  csi:
    driver: {{ $volume.csi.driver }}
    {{- if hasKey $volume.csi "readOnly" }}
    readOnly: {{ $volume.csi.readOnly }}
    {{- end }}
    {{- if $volume.csi.fsType }}
    fsType: {{ $volume.csi.fsType }}
    {{- end }}
    {{- if $volume.csi.volumeAttributes }}
    volumeAttributes:
      {{- toYaml $volume.csi.volumeAttributes | nindent 6 }}
    {{- end }}
    {{- if $volume.csi.nodePublishSecretRef }}
    nodePublishSecretRef:
      name: {{ $volume.csi.nodePublishSecretRef }}
    {{- end }}
  {{- end }}
{{- $volumeList = $volumeKey | append $volumeList}}
{{- end }}
{{- end -}}
{{- end -}}

{{/*
Get secret volume mount
- Only add truststore if secret is set
*/}}
{{- define "hivemq-platform.get-tls-secret-volumes" -}}
{{- $secretNames := list }}
{{- range $service := .Values.services }}
  {{- if and $service.exposed (and $service.keystoreSecretName (not (has $service.keystoreSecretName $secretNames))) }}
    {{- $secretNames = $service.keystoreSecretName | append $secretNames}}
  {{- end -}}
  {{- if and (and $service.exposed $service.keystoreSecretName) $service.truststoreSecretName }}
    {{- if not (has $service.truststoreSecretName $secretNames) }}
      {{- $secretNames = $service.truststoreSecretName | append $secretNames }}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- range $name := $secretNames }}
- name: {{ $name}}
  secret:
    secretName: {{ $name }}
{{- end }}
{{- end -}}


{{/*
Generates a HiveMQ config.xml content based on whether a ConfigMap or a Secret is used
Usage: {{ include "hivemq-platform.generate-hivemq-configuration" . }}
*/}}
{{- define "hivemq-platform.generate-hivemq-configuration" -}}
{{- $isSecret := (eq .Values.config.createAs "Secret") -}}
{{- if and .Values.config.overrideHiveMQConfig $isSecret -}}
    {{- range (.Values.config.overrideHiveMQConfig | b64enc) | toStrings }}
        {{- . | nindent 3 }}
    {{- end }}
{{- else if .Values.config.overrideHiveMQConfig }}
    {{- .Values.config.overrideHiveMQConfig | nindent 3 }}
{{- else }}
    {{- ternary (include "hivemq-platform.default-hivemq-configuration" . | b64enc | nindent 4) (include "hivemq-platform.default-hivemq-configuration" . | nindent 4) $isSecret }}
{{- end }}
{{- end -}}

{{/*
Generates a HiveMQ tracing.xml content based on whether a ConfigMap or a Secret is used
Usage: {{ include "hivemq-platform.generate-hivemq-tracing-configuration" . }}
*/}}
{{- define "hivemq-platform.generate-hivemq-tracing-configuration" -}}
{{- $isSecret := (eq .Values.config.createAs "Secret") -}}
{{- if and .Values.config.customTracingConfig $isSecret -}}
    {{- range (.Values.config.customTracingConfig | b64enc) | toStrings }}
        {{- . | nindent 4 }}
    {{- end }}
{{- else if .Values.config.customTracingConfig }}
    {{- .Values.config.customTracingConfig | nindent 4 }}
{{- else }}
    {{- ternary (include "hivemq-platform.default-hivemq-tracing-configuration" . | b64enc | nindent 4) (include "hivemq-platform.default-hivemq-tracing-configuration" . | nindent 4) $isSecret }}
{{- end }}
{{- end -}}

{{/*
Generates a HiveMQ custom logback.xml content based on whether a ConfigMap or a Secret is used
Usage: {{ include "hivemq-platform.generate-hivemq-logback-configuration" . }}
*/}}
{{- define "hivemq-platform.generate-hivemq-logback-configuration" -}}
{{- $isSecret := (eq .Values.config.createAs "Secret") -}}
{{- if and .Values.config.customLogbackConfig $isSecret -}}
    {{- range (.Values.config.customLogbackConfig | b64enc) | toStrings }}
        {{- . | nindent 4 }}
    {{- end }}
{{- else if .Values.config.customLogbackConfig }}
    {{- .Values.config.customLogbackConfig | nindent 4 }}
{{- end }}
{{- end -}}

{{/*
Checks whether a platform license configuration (license.xml) should be generated.
Returns `true` if either `config.platformLicense.licenseKey` or `config.platformLicense.overrideLicenseConfig` is set. Empty string otherwise.
Usage: {{ include "hivemq-platform.has-platform-license-config" . }}
*/}}
{{- define "hivemq-platform.has-platform-license-config" -}}
{{- if or .Values.config.platformLicense.licenseKey .Values.config.platformLicense.overrideLicenseConfig -}}
    {{- true -}}
{{- end -}}
{{- end -}}

{{/*
Validates the platform license configuration values:
 - Only one of `licenseKey` or `overrideLicenseConfig` are set, and not both.
Usage: {{ include "hivemq-platform.validate-platform-license-config" . }}
*/}}
{{- define "hivemq-platform.validate-platform-license-config" -}}
{{- if and .Values.config.platformLicense.licenseKey .Values.config.platformLicense.overrideLicenseConfig -}}
    {{- fail (printf "\nBoth `licenseKey` and `overrideLicenseConfig` values are set for the HiveMQ Platform license configuration. Please, use only one of them") -}}
{{- end -}}
{{- end -}}

{{/*
Generates the default HiveMQ Platform license configuration (license.xml) content.
Usage: {{ include "hivemq-platform.default-platform-license-configuration" . }}
*/}}
{{- define "hivemq-platform.default-platform-license-configuration" -}}
<?xml version="1.0" encoding="UTF-8" ?>
<license xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="license.xsd">
  <license-key>{{ .Values.config.platformLicense.licenseKey }}</license-key>
</license>
{{- end -}}

{{/*
Generates the HiveMQ Platform license configuration (license.xml) content based on whether a ConfigMap or a Secret is used.
Usage: {{ include "hivemq-platform.generate-platform-license-configuration" . }}
*/}}
{{- define "hivemq-platform.generate-platform-license-configuration" -}}
{{- $isSecret := (eq .Values.config.createAs "Secret") -}}
{{- if and .Values.config.platformLicense.overrideLicenseConfig $isSecret -}}
    {{- range (.Values.config.platformLicense.overrideLicenseConfig | b64enc) | toStrings }}
        {{- . | nindent 4 }}
    {{- end }}
{{- else if .Values.config.platformLicense.overrideLicenseConfig }}
    {{- .Values.config.platformLicense.overrideLicenseConfig | nindent 4 }}
{{- else }}
    {{- ternary (include "hivemq-platform.default-platform-license-configuration" . | b64enc | nindent 4) (include "hivemq-platform.default-platform-license-configuration" . | nindent 4) $isSecret }}
{{- end }}
{{- end -}}

{{/*
Validates that Prometheus Operator CRDs (monitoring.coreos.com/v1) are installed in the cluster.

Skips validation during 'helm template' by checking if 'hivemq.com/v1' API is available.
If the HiveMQ Platform Operator CRD exists, we're in a real cluster and validation runs.
Otherwise, validation is skipped for offline template rendering.

Usage: {{- include "hivemq-platform.validate-prometheus-monitoring-stack-installed" . -}}
*/}}
{{- define "hivemq-platform.validate-prometheus-monitoring-stack-installed" -}}
{{- $isHiveMQPlatformCRDPresent := .Capabilities.APIVersions.Has "hivemq.com/v1" }}
{{- if $isHiveMQPlatformCRDPresent }}
    {{- $isPrometheusCRDPresent := .Capabilities.APIVersions.Has "monitoring.coreos.com/v1" }}
    {{- if not $isPrometheusCRDPresent }}
        {{- fail (printf "\nThere is no Prometheus ServiceMonitor CustomResourceDefinition (CRD) available in your Kubernetes cluster. Prometheus Monitoring CRDs are required before installing the ServiceMonitor resource.\nCheck out https://docs.hivemq.com/hivemq-platform-operator/observability.html#monitoring for more help and guidance.") }}
    {{- end }}
{{- end }}
{{- end }}

{{/*
Validates that the HiveMQ Prometheus extension is enabled. Fails, otherwise.
Usage: {{- include "hivemq-platform.validate-metrics-is-enabled" . -}}
*/}}
{{- define "hivemq-platform.validate-metrics-is-enabled" -}}
{{- if not .Values.metrics.enabled }}
    {{- fail (printf "\nHiveMQ Prometheus extension is disabled. Please, use `.metrics.enabled=true` to create a ServiceMonitor resource for the HiveMQ Platform.") }}
{{- end }}
{{- end }}

{{/*
Gets the default metrics port name based on the metrics port.
Usage: {{- include "hivemq-platform.metrics-port-name" . -}}
*/}}
{{- define "hivemq-platform.metrics-port-name" -}}
{{- printf "metrics-%s" ( include "hivemq-platform.metrics-port" . ) }}
{{- end }}

{{/*
Gets the metrics container port name based on the metrics port, or from the `legacyPortName` services value if
legacy StatefulSet migration is enabled.
Usage: {{- include "hivemq-platform.metrics-container-port-name" . -}}
*/}}
{{- define "hivemq-platform.metrics-container-port-name" -}}
{{- $metricsPortName := "" }}
{{- $metricsPort := ( include "hivemq-platform.metrics-port" . ) -}}
{{- $hasStatefulSetMigration := ( include "hivemq-platform.has-legacy-statefulset-migration" . ) -}}
{{- if not $hasStatefulSetMigration -}}
    {{- $metricsPortName = ( include "hivemq-platform.metrics-port-name" . ) }}
{{- else -}}
    {{- range $service := .Values.services }}
      {{- if and (eq $service.type "metrics") (eq (int64 $service.containerPort) (int64 $metricsPort)) }}
        {{- $metricsPortName = printf "%s" $service.legacyPortName }}
        {{- break }}
      {{- end }}
    {{- end }}
{{- end -}}
{{- $metricsPortName -}}
{{- end }}
