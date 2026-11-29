{{- define "webui.env" -}}
- name: GITHUB_REPO
  value: {{ .Values.githubRepo | quote }}
- name: GITHUB_TOKEN
  valueFrom:
    secretKeyRef:
      name: webui-github          # created by hand: kubectl create secret generic webui-github -n platform --from-literal=token=...
      key: token
- name: DOMAIN
  value: {{ .Values.domain | quote }}
{{- end }}

{{- define "webui.vaultTokenVolume" -}}
- name: vault-token
  projected:
    sources:
      - serviceAccountToken:
          path: token
          audience: vault         # must match audience=vault on the Vault role
          expirationSeconds: 600
{{- end }}
