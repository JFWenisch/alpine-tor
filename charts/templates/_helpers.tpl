{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "alpine-tor.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "alpine-tor.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "alpine-tor.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "alpine-tor.labels" -}}
helm.sh/chart: {{ include "alpine-tor.chart" . }}
{{ include "alpine-tor.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{/*
Selector labels
*/}}
{{- define "alpine-tor.selectorLabels" -}}
app.kubernetes.io/name: {{ include "alpine-tor.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{/*
Service type: unless set explicitly, the unauthenticated proxy stays inside the cluster
*/}}
{{- define "alpine-tor.serviceType" -}}
{{- if .Values.service.type -}}
    {{ .Values.service.type }}
{{- else if eq (.Values.mode | default "proxy") "proxy" -}}
    ClusterIP
{{- else -}}
    LoadBalancer
{{- end -}}
{{- end -}}

{{/*
Name of the persistent volume claim
*/}}
{{- define "alpine-tor.claimName" -}}
{{- .Values.persistence.existingClaim | default (printf "%s-data" (include "alpine-tor.fullname" .)) -}}
{{- end -}}

{{/*
Create the name of the service account to use
*/}}
{{- define "alpine-tor.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
    {{ default (include "alpine-tor.fullname" .) .Values.serviceAccount.name }}
{{- else -}}
    {{ default "default" .Values.serviceAccount.name }}
{{- end -}}
{{- end -}}
