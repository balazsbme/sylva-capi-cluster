{{- define "hooks" -}}

    {{ include "delete-hook" . -}}

    {{ include "pre-delete-hook" . -}}

    {{ include "post-upgrade-hook" . -}}

{{- end -}}
