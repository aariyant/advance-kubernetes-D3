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

{{- define "fluentbit-chart.daemonset" -}}
kind: DaemonSet
apiVersion: apps/v1
metadata:
  name: {{ include "fluentbit-chart.fullname" . }}
  namespace: {{- .Values.namespace | indent 1}}
  labels:
    app: {{ include "fluentbit-chart.fullname" . }}
spec:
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
      {{- if .Values.tolerations }}
      {{- print "tolerations:" | nindent 6 }}
        {{- toYaml .Values.tolerations | trim | nindent 8 }}
      {{- end }}
      containers:
      - image: fluent/fluent-bit:3.0.2
        name: {{ include "fluentbit-chart.fullname" . }}
        {{- if .Values.service.ports }}
        {{- print "ports:" | nindent 8 }}
        {{- range $_, $n := .Values.service.ports }}
            {{- print "- containerPort:" | nindent 10 }}
            {{- toYaml $n.port | trim | indent 1 }}
            {{- print "protocol: TCP" | nindent 12 }}
        {{- end }}
      {{- end }}
        {{- if .Values.securityContext }}
          {{- print "securityContext:" | trim | nindent 8 }}
          {{- toYaml .Values.securityContext | trim | nindent 10 }}
        {{- end -}}
        {{- if .Values.env }}
          {{- print "env:" | nindent 8 }}
          {{- toYaml .Values.env | trim | nindent 10 }}
        {{- end -}}
        {{- if .Values.resources }}
          {{- print "resources:" | nindent 8 }}
          {{- toYaml .Values.resources | trim | nindent 10 }}
        {{- end -}}
        {{- include "fluentbit-chart.volumeMounts" . | nindent 8 }}
        terminationMessagePath: /dev/termination-log
        terminationMessagePolicy: File
        imagePullPolicy: Always
        {{- if .Values.nodeSelector }}
      nodeSelector:
        {{- toYaml .Values.nodeSelector | trim | nindent 8 }}
        {{- end }}
        {{- if .Values.affinity }}
      affinity:
        {{- toYaml .Values.affinity | trim | nindent 8 }}
      {{- end }}
  updateStrategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 100%
  revisionHistoryLimit: 5
  {{- end -}}
