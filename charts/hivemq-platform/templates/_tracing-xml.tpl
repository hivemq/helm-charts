{{/*
Generates a default HiveMQ tracing.xml content
Usage: {{ include "hivemq-platform.default-hivemq-tracing-configuration" . }}
TODO: the helm-unittest coverage table reports this partial as unused because its define holds no template action,
      see https://github.com/helm-unittest/helm-unittest/issues/1006. Drop this note once a plugin release with the fix
      is pinned in .helm-unittest-version and the row reads "yes".
*/}}
{{- define "hivemq-platform.default-hivemq-tracing-configuration" -}}
<?xml version="1.0" encoding="UTF-8" ?>
<tracing xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="tracing.xsd">
  <context-propagation>
    <outbound-context-propagation>
      <enabled>false</enabled>
    </outbound-context-propagation>
  </context-propagation>
  <sampling>
    <publish-sampling>
      <enabled>true</enabled>
    </publish-sampling>
  </sampling>
</tracing>
{{- end -}}
