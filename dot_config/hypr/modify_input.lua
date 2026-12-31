{{- /* chezmoi:modify-template */ -}}
{{- $block := `hl.config({
  input = {
    natural_scroll = true,
  },
})
` -}}
{{- $current := .chezmoi.stdin -}}
{{- if contains $block $current -}}
{{- $current -}}
{{- else -}}
{{- $current | trimSuffix "\n" }}

{{ $block -}}
{{- end -}}
