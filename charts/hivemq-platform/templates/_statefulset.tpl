{{/*
Renders the `spec` of the `statefulSet` block of the HiveMQPlatform custom resource from the chart values.
The output starts with a newline and keeps the indentation of the custom resource (`spec:` at four spaces), so the
caller emits it directly after the `statefulSet:` key; it carries no trailing newline.
Usage: {{ include "hivemq-platform.statefulset" . }}
*/}}
{{- define "hivemq-platform.statefulset" -}}
{{- $hasKeystore := ( include "hivemq-platform.has-keystore" . ) -}}
{{- $hasLicense := ( include "hivemq-platform.has-license" . ) -}}
{{- $hasDataIntelligenceConnectionString := ( include "hivemq-platform.has-data-intelligence-connection-string" . ) -}}
{{- $hasAdditionalVolumes := ( include "hivemq-platform.has-additional-volumes" . ) -}}
{{- $hasAdditionalVolumeMounts := ( include "hivemq-platform.has-additional-volume-mounts" . ) -}}
{{- $metricsPort := ( include "hivemq-platform.metrics-port" . ) -}}
{{- $metricsContainerPortName := ( include "hivemq-platform.metrics-port-name" . ) -}}
{{- $hasMetricService := ( include "hivemq-platform.has-default-metrics-service" . ) -}}
{{- $hasStatefulSetMigration := ( include "hivemq-platform.has-legacy-statefulset-migration" . ) }}
    spec:
      replicas: {{.Values.nodes.replicaCount}}
      template:
        {{- if or .Values.nodes.annotations .Values.nodes.labels }}
        metadata:
          {{- with .Values.nodes.annotations }}
          annotations:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.nodes.labels }}
          labels:
            {{- toYaml . | nindent 12 }}
          {{- end }}
        {{- end }}
        spec:
          {{- if .Values.image.pullSecretName }}
          imagePullSecrets:
            - name: {{ .Values.image.pullSecretName | quote }}
          {{- end }}
          {{- if .Values.nodes.podSecurityContext.enabled }}
          {{- $podSecurityContext := .Values.nodes.podSecurityContext }}
          {{- include "hivemq-platform.validate-run-as-user-security-context" $podSecurityContext }}
          securityContext:
            {{- include "hivemq-platform.generate-run-as-security-context" (dict "securityContext" $podSecurityContext "indentation" 12) }}
            {{- if hasKey $podSecurityContext "fsGroup" }}
            fsGroup: {{ $podSecurityContext.fsGroup }}
            {{- end }}
            fsGroupChangePolicy: {{ $podSecurityContext.fsGroupChangePolicy | default "OnRootMismatch" | quote }}
            {{- $filteredPodSecurityContext := omit $podSecurityContext "enabled" "fsGroup" "fsGroupChangePolicy" "runAsGroup" "runAsNonRoot" "runAsUser" }}
            {{- if gt (len $filteredPodSecurityContext) 0 }}
            {{- toYaml $filteredPodSecurityContext | nindent 12 }}
            {{- end }}
          {{- end }}
          {{- $additionalInitContainers := .Values.additionalInitContainers }}
          {{- $overrideInitContainers := .Values.config.overrideInitContainers }}
          {{- if and $overrideInitContainers $additionalInitContainers }}
              {{- fail ("\nOnly `additionalInitContainers` or `config.overrideInitContainers` can be defined at a time") }}
          {{- end }}
          {{- if or $overrideInitContainers $additionalInitContainers }}
          initContainers:
          {{- if $overrideInitContainers }}
          {{- $overrideInitContainers | nindent 12 }}
          {{- else }}
          {{- $additionalInitContainers | toYaml | nindent 12 }}
          {{- end }}
          {{- end }}
          {{- if .Values.nodes.serviceAccountName }}
          serviceAccountName: {{ .Values.nodes.serviceAccountName | trim | quote }}
          {{- end }}
          containers:
            - name: hivemq
              env:
                {{- include "hivemq-platform.validate-env-vars" . }}
                - name: JAVA_OPTS
                  value: {{ .Values.nodes.javaOpts | quote }}
                {{- if $hasDataIntelligenceConnectionString }}
                - name: HIVEMQ_DATA_INTELLIGENCE_CONNECTION_STRING
                  valueFrom:
                    secretKeyRef:
                      name: {{ .Values.dataIntelligence.server.connectionStringSecretName | quote }}
                      key: {{ .Values.dataIntelligence.server.connectionStringSecretKey | default "connection-string" | quote }}
                {{- end }}
                {{- if $hasKeystore }}
                  {{- $envNamesKeyStorePasswordList := list }}
                  {{- $envNamesKeyStorePrivatePasswordList := list }}
                  {{- $envNamesTrustStoreList := list }}
                  {{- range $service := .Values.services }}
                    {{- if and $service.exposed $service.keystoreSecretName }}
                      {{- $envNameKeystorePassword := include "hivemq-platform.keystore-password" (dict "releaseName" $.Release.Name "service" $service) }}
                      {{- if not (has $envNameKeystorePassword $envNamesKeyStorePasswordList) }}
                - name: {{ $envNameKeystorePassword }}
                        {{- if $service.keystorePassword }}
                  value: {{ include "hivemq-platform.decoded-password" (dict "service" $service "key" "keystorePassword") | quote -}}
                        {{- else }}
                  valueFrom:
                    secretKeyRef:
                      name: {{ $service.keystorePasswordSecretName | quote }}
                      key: {{ $service.keystorePasswordSecretKey | default "keystore.password" | quote }}
                        {{- end }}
                        {{- $envNamesKeyStorePasswordList = $envNameKeystorePassword | append $envNamesKeyStorePasswordList }}
                      {{- end }}
                      {{- if or $service.keystorePrivatePassword (and $service.keystorePasswordSecretName $service.keystorePrivatePasswordSecretKey) }}
                        {{- $envNameKeystorePrivatePassword := include "hivemq-platform.keystore-private-password" (dict "releaseName" $.Release.Name "service" $service) }}
                        {{- if not (has $envNameKeystorePrivatePassword $envNamesKeyStorePrivatePasswordList) }}
                - name: {{ $envNameKeystorePrivatePassword }}
                          {{- if $service.keystorePrivatePassword }}
                  value: {{ include "hivemq-platform.decoded-password" (dict "service" $service "key" "keystorePrivatePassword") | quote -}}
                          {{- else }}
                  valueFrom:
                    secretKeyRef:
                      name: {{ $service.keystorePasswordSecretName | quote }}
                      key: {{ $service.keystorePrivatePasswordSecretKey | quote }}
                          {{- end }}
                          {{- $envNamesKeyStorePrivatePasswordList = $envNameKeystorePrivatePassword | append $envNamesKeyStorePrivatePasswordList }}
                        {{- end }}
                      {{- end }}
                      {{- if $service.truststoreSecretName }}
                        {{- $envNameTruststorePassword := include "hivemq-platform.truststore-password" (dict "releaseName" $.Release.Name "service" $service) }}
                        {{- if not (has $envNameTruststorePassword $envNamesTrustStoreList) }}
                - name: {{ $envNameTruststorePassword }}
                          {{- if $service.truststorePassword }}
                  value: {{ include "hivemq-platform.decoded-password" (dict "service" $service "key" "truststorePassword") | quote -}}
                          {{- else }}
                  valueFrom:
                    secretKeyRef:
                      name: {{ $service.truststorePasswordSecretName | quote }}
                      key: {{ $service.truststorePasswordSecretKey | default "truststore.password" | quote }}
                          {{- end }}
                          {{- $envNamesTrustStoreList = $envNameTruststorePassword | append $envNamesTrustStoreList }}
                        {{- end }}
                      {{- end }}
                    {{- end }}
                  {{- end }}
                {{- end }}
                {{- $sharedPvcEnvVars := include "hivemq-platform.get-shared-pvc-env-vars" . }}
                {{- if $sharedPvcEnvVars }}
                {{- $sharedPvcEnvVars | nindent 16 }}
                {{- end }}
                {{- with .Values.nodes.env }}
                  {{- toYaml . | nindent 16 }}
                {{- end }}
                {{- $hasControlCenter := include "hivemq-platform.has-service-type" (dict "services" .Values.services "expectedType" "control-center") }}
                {{- if $hasControlCenter }}
                {{- include "hivemq-platform.validate-control-center-credentials" . -}}
                {{- with .Values.controlCenter.credentialsSecret }}
                {{- $controlCenterUsernameEnvVar := (printf "%s_control_center_username" $.Release.Name) }}
                - name: {{ $controlCenterUsernameEnvVar }}
                  valueFrom:
                    secretKeyRef:
                      name: {{ .name | quote }}
                      key: {{ .usernameKey | quote }}
                {{- $controlCenterPasswordEnvVar := (printf "%s_control_center_password" $.Release.Name) }}
                - name: {{ $controlCenterPasswordEnvVar }}
                  valueFrom:
                    secretKeyRef:
                      name: {{ .name | quote }}
                      key: {{ .passwordKey | quote }}
                {{- end }}
                {{- end }}
              image: "{{ include "hivemq-platform.image-reference" (dict "repository" .Values.image.repository "name" .Values.image.name "tag" .Values.image.tag "digest" .Values.image.digest) }}"
              imagePullPolicy: {{ .Values.image.pullPolicy }}
              ports:
                {{- $containerPortNameList := list }}
                {{- $containerPortName := "" }}
                {{- range $service := .Values.services }}
                  {{- $containerPortName = (include "hivemq-platform.container-port-name" .) }}
                  {{- if ($service.exposed) }}
                      {{- if (not (has $containerPortName $containerPortNameList)) }}
                - name: {{ $containerPortName }}
                  containerPort: {{ $service.containerPort }}
                      {{- end }}
                      {{- $containerPortNameList = $containerPortName | append $containerPortNameList }}
                  {{- end }}
                {{- end }}
                {{- if and (not $hasMetricService) (not (has $metricsContainerPortName $containerPortNameList)) (.Values.metrics.enabled) (not $hasStatefulSetMigration) }}
                - name: {{ $metricsContainerPortName }}
                  containerPort: {{ printf "%d" (int64 $metricsPort) }}
                {{- end }}
              resources:
                {{- if .Values.nodes.resources.overrideLimits }}
                limits:
                  cpu: {{ (.Values.nodes.resources.overrideLimits.cpu | default .Values.nodes.resources.cpu) | toString | trim | quote }}
                  memory: {{ (.Values.nodes.resources.overrideLimits.memory | default .Values.nodes.resources.memory) | toString | trim | quote }}
                  {{- $ephemeralStorageOverride := index .Values.nodes.resources.overrideLimits "ephemeral-storage" }}
                  {{- $ephemeralStorage := .Values.nodes.resources.ephemeralStorage }}
                  {{- with ($ephemeralStorageOverride | default $ephemeralStorage) }}
                  ephemeral-storage: {{ . | toString | trim | quote }}
                  {{- end }}
                {{- else }}
                limits:
                  cpu: {{ .Values.nodes.resources.cpu | toString | trim | quote }}
                  memory: {{ .Values.nodes.resources.memory | trim | quote }}
                  {{- with .Values.nodes.resources.ephemeralStorage }}
                  ephemeral-storage: {{ . | trim | quote }}
                  {{- end }}
                {{- end }}
                requests:
                  cpu: {{ .Values.nodes.resources.cpu | toString | trim | quote }}
                  memory: {{ .Values.nodes.resources.memory | trim | quote }}
                  {{- with .Values.nodes.resources.ephemeralStorage }}
                  ephemeral-storage: {{ . | trim | quote }}
                  {{- end }}
              {{- include "hivemq-platform.validate-additional-volumes" . -}}
              {{- if or $hasAdditionalVolumeMounts $hasLicense $hasKeystore }}
              volumeMounts:
                {{- if $hasLicense }}
                - name: licenses
                  mountPath: /opt/hivemq/license
                {{- end }}
                {{- if $hasKeystore }}
                {{- include "hivemq-platform.get-tls-volume-mount" . | indent 16 }}
                {{- end }}
                {{- if $hasAdditionalVolumeMounts }}
                {{- include "hivemq-platform.get-additional-volume-mounts" . | indent 16 }}
                {{- end -}}
              {{- end }}
              {{- with .Values.nodes.containerSecurityContext }}
              {{- $containerSecurityContext := . }}
              {{- include "hivemq-platform.validate-run-as-user-security-context" $containerSecurityContext }}
              securityContext:
                {{- include "hivemq-platform.generate-run-as-security-context" (dict "securityContext" $containerSecurityContext "indentation" 16) }}
                {{- $filteredContainerSecurityContext := omit $containerSecurityContext "runAsGroup" "runAsNonRoot" "runAsUser" }}
                {{- if gt (len $filteredContainerSecurityContext) 0 }}
                {{- toYaml $filteredContainerSecurityContext | nindent 16 }}
                {{- end }}
              {{- end }}
            {{- with .Values.additionalContainers }}
              {{- toYaml . | nindent 12 }}
            {{- end }}
          {{- if or $hasAdditionalVolumes $hasLicense $hasKeystore }}
          volumes:
            {{- if $hasLicense }}
            - name: licenses
              secret:
                {{- if .Values.license.name }}
                secretName: {{ .Values.license.name | quote }}
                {{- else }}
                secretName: {{ include "hivemq-platform.default-license-name" . }}
                {{- end }}
            {{- end }}
            {{- if $hasKeystore }}
              {{- (include "hivemq-platform.get-tls-secret-volumes" .) | indent 12 -}}
            {{- end }}
            {{- if $hasAdditionalVolumes }}
              {{- include "hivemq-platform.get-additional-volumes" . | indent 12 }}
            {{- end }}
          {{- end }}
          {{- with .Values.podScheduling.affinity }}
          affinity:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.podScheduling.tolerations }}
          tolerations:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.podScheduling.nodeSelector }}
          nodeSelector:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.podScheduling.priorityClassName }}
          priorityClassName: {{ . | trim | quote }}
          {{- end }}
      {{- with .Values.nodes.persistentVolumeClaimRetentionPolicy }}
      persistentVolumeClaimRetentionPolicy:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with .Values.volumeClaimTemplates }}
      volumeClaimTemplates:
        {{- toYaml . | nindent 12 }}
      {{- end }}
{{- end -}}
