{{- define "fluentbit-chart.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "fluentbit-chart.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s"  .Release.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{- define "fluentbit-chart.deployment" -}}
kind: Deployment
apiVersion: apps/v1
metadata:
  name: {{ include "fluentbit-chart.fullname" . }}
  namespace: {{- .Values.namespace | indent 1}}
  labels:
    app: {{ include "fluentbit-chart.fullname" . }}
spec:
  replicas: 1
  selector:
    matchLabels:
      app: {{ include "fluentbit-chart.fullname" . }}
      name: {{ include "fluentbit-chart.fullname" . }}
  template:
    metadata:
      labels:
        app: {{ include "fluentbit-chart.fullname" . }}
        name: {{ include "fluentbit-chart.fullname" . }}
    spec:
      {{- include "fluentbit-chart.volumes" . | nindent 6 }}
      terminationGracePeriodSeconds: {{- .Values.gracePeriod | indent 1}}
      {{- if .Values.nodeSelector -}}
        {{ print "nodeSelector:" | trim | nindent 6 }}
        {{- toYaml .Values.nodeSelector | trim | nindent 8 }}
      {{- end }}
      {{- if .Values.affinity -}}
        {{ print "affinity:" | trim | nindent 6 }}
        {{- toYaml .Values.affinity | trim | nindent 8 }}
      {{- end }}
      {{- if .Values.tolerations }}
      {{- print "tolerations:" | nindent 6 }}
        {{- toYaml .Values.tolerations | trim | nindent 8 }}
      {{- end }}
      containers:
      - image: fluent/fluent-bit:3.0.2
        name: {{ include "fluentbit-chart.fullname" . }}
        resources:
          {{- toYaml .Values.resources | nindent 12 }}
        {{- if .Values.service.ports }}
        {{- print "ports:" | nindent 8 }}
        {{- range $_, $n := .Values.service.ports }}
            {{- print "- containerPort:" | nindent 8 }}
            {{- toYaml $n.port | trim | indent 1 }}
            {{- print "protocol: TCP" | nindent 10 }}
        {{- end }}
      {{- end }}
      {{- include "fluentbit-chart.volumeMounts" . | nindent 8 }}
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 0
      maxSurge: "50%"
  revisionHistoryLimit: 3
---
kind: Service
apiVersion: v1
metadata:
  name: {{ include "fluentbit-chart.fullname" . }}
  namespace: {{- .Values.namespace | indent 1}}
spec:
  selector:
    app: {{ include "fluentbit-chart.fullname" . }}
  type: {{- .Values.service.type | indent 1}}
  {{- if .Values.service.ports -}}
    {{- print "ports:" | nindent 2 -}}
    {{ range $_, $n := .Values.service.ports -}}
      {{ print "-" | nindent 2 -}}
      {{ toYaml $n | nindent 4 -}}
    {{- end -}}
  {{- end -}}

{{- end -}}
