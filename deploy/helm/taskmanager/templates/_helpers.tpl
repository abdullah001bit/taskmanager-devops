{{- define "taskmanager.selector" -}}
app.kubernetes.io/name: taskmanager
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{- define "taskmanager.labels" -}}
{{ include "taskmanager.selector" . }}
app.kubernetes.io/version: {{ .root.Values.image.tag | default .root.Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
helm.sh/chart: {{ .root.Chart.Name }}-{{ .root.Chart.Version }}
{{- end }}

{{- define "taskmanager.image" -}}
{{- with .root.Values.image.registry }}{{ . }}/{{ end -}}
taskmanager-{{ .component }}:{{ .root.Values.image.tag | default .root.Chart.AppVersion }}
{{- end }}

{{- define "taskmanager.podSecurity" -}}
runAsNonRoot: true
runAsUser: {{ . }}
runAsGroup: {{ . }}
fsGroup: {{ . }}
seccompProfile:
  type: RuntimeDefault
{{- end }}

{{- define "taskmanager.containerSecurity" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities:
  drop: [ALL]
{{- end }}

{{- define "taskmanager.backendEnv" -}}
- name: APP_DB_HOST
  value: {{ .Release.Name }}-db
- name: APP_DB_NAME
  value: {{ .Values.database.name | quote }}
- name: APP_DB_USER
  value: {{ .Values.database.user | quote }}
- name: APP_DB_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .Values.database.existingSecret }}
      key: password
- name: APP_LOG_LEVEL
  value: {{ .Values.backend.logLevel | quote }}
{{- end }}

{{- define "taskmanager.vaultVolume" -}}
- name: vault
  csi:
    driver: secrets-store.csi.k8s.io
    readOnly: true
    volumeAttributes:
      secretProviderClass: {{ .Release.Name }}-db
{{- end }}
