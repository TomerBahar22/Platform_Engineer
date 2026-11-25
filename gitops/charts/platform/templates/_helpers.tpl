{{- define "platform.name" -}}
{{- required "name is required (it is also the namespace)" .Values.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "platform.selectorLabels" -}}
app.kubernetes.io/name: {{ include "platform.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "platform.labels" -}}
{{ include "platform.selectorLabels" . }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
platform/owner: {{ .Values.owner | quote }}
{{- end }}