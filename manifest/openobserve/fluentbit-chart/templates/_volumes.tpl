{{- define "fluentbit-chart.volumes" -}}
  volumes:
    - name: varlog
      hostPath:
        path: /var/log
        type: ''
    - name: varlibdockercontainers
      hostPath:
        path: /var/lib/docker/containers
        type: ''
    - name: {{ include "fluentbit-chart.fullname" . }}
      configMap:
          name: {{ include "fluentbit-chart.fullname" . }}
          defaultMode: 420
    {{- if .Values.volumes }}
      {{- toYaml .Values.volumes | trim | nindent 4 }}
    {{- end }}
    {{- if .Values.nfsVolume }}
        {{- toYaml .Values.nfsVolume | trim | nindent 4 }}
      {{- end }}
{{- end -}}


{{- define "fluentbit-chart.volumeMounts" -}}
  volumeMounts:
    - name: {{ include "fluentbit-chart.fullname" . }}
      mountPath: /fluent-bit/etc/
    - name: varlog
      mountPath: /var/log
    - name: varlibdockercontainers
      readOnly: true
      mountPath: /var/lib/docker/containers
    {{- if .Values.volumeMounts }}
      {{- toYaml .Values.volumeMounts | trim | nindent 4 }}
    {{- end }}
    {{- if .Values.nfsVolumeMounts }}
        {{- toYaml .Values.nfsVolumeMounts | trim | nindent 4 }}
      {{- end }}
{{- end -}}
