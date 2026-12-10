#!/usr/bin/env bash
# Merge / unmerge yorh's settings in opencode.json. Sourced by install, update, uninstall.
#
# What yorh owns (recorded in the manifest, nothing else is touched):
#   model, agents.build.model      previous values kept, restored on uninstall
#   instructions[]                 our entries only (union, no duplicates)
#   permissions[]                  our rules only, always appended LAST (last match wins in opencode)
#   agents.<ours>                  yor-plan, yor-planner
#   mcp.servers.<ours>             added in later phases

# render_fragment <out>: fill placeholders with absolute paths and model ids.
render_fragment() {
  local out="$1"
  mkdir -p "$(dirname "$out")"
  jq --arg home "$HOME" --arg oc "$(oc_dir)" --arg root "$YORH_ROOT" \
     --arg plan "$PLAN_MODEL" --arg build "$BUILD_MODEL" '
    walk(if type == "string" then
           gsub("__HOME__"; $home) | gsub("__OC_DIR__"; $oc) | gsub("__YORH_ROOT__"; $root)
           | gsub("__PLAN_MODEL__"; $plan) | gsub("__BUILD_MODEL__"; $build)
         else . end)' "$YORH_ROOT/templates/opencode.fragment.json" >"$out"
  # Every placeholder must be gone, and no "~" may reach a permission pattern.
  if grep -q '__[A-Z_]*__' "$out"; then die "internal: unfilled placeholder in $out"; fi
  if jq -e '[.. | objects | select(has("resource")) | .resource | select(startswith("~"))] | length > 0' "$out" >/dev/null; then
    die "internal: '~' left in a permission pattern"
  fi
}

# Shared jq: drop everything a manifest says yorh added.
JQ_STRIP='
  def strip($m):
    if $m == null then . else
      (if has("permissions") then
         .permissions |= [ .[] | select(. as $r | ($m.permissions // []) | any(.[]; . == $r) | not) ]
       else . end)
      | (if has("instructions") then
           .instructions |= [ .[] | select(. as $i | ($m.instructions // []) | index($i) | not) ]
         else . end)
      | (if has("agents") then .agents |= with_entries(select(.key as $k | ($m.agents // []) | index($k) | not)) else . end)
      | (if (.mcp.servers? // null) != null then
           .mcp.servers |= with_entries(select(.key as $k | ($m.mcp_servers // []) | index($k) | not))
         else . end)
    end;
  def tidy:
    (if (.agents.build? // null) == {} then del(.agents.build) else . end)
    | (if (.agents? // null) == {} then del(.agents) else . end)
    | (if (.instructions? // null) == [] then del(.instructions) else . end)
    | (if (.permissions? // null) == [] then del(.permissions) else . end)
    | (if (.mcp.servers? // null) == {} then del(.mcp.servers) else . end)
    | (if (.mcp? // null) == {} then del(.mcp) else . end);
'

# merge_config <current.json|""> <fragment.json> <manifest.json|""> <out.json> <out-manifest.json>
merge_config() {
  local cur="$1" frag="$2" man="$3" out="$4" outman="$5" curjson manjson
  if [[ -n "$cur" && -s "$cur" ]]; then curjson="$(cat "$cur")"; else curjson='{}'; fi
  if [[ -n "$man" && -s "$man" ]]; then manjson="$(cat "$man")"; else manjson='null'; fi

  jq -n --argjson cfg "$curjson" --argjson m "$manjson" --slurpfile f "$frag" --arg ver "$YORH_VERSION" "$JQ_STRIP"'
    $f[0] as $frag
    | ($cfg | strip($m)) as $c
    # Values that were there before yorh: from the manifest on re-runs, else from the file now.
    | (if $m != null then $m.prev else
        { model:       { had: ($cfg | has("model")), value: $cfg.model },
          build_model: { had: (($cfg.agents.build? // {}) | has("model")), value: $cfg.agents.build.model? } }
       end) as $prev
    | ($frag.agents // {} | del(.build) | keys) as $ouragents
    | ($frag.mcp.servers? // {} | keys) as $ourmcp
    | $c
    | (if has("$schema") then . else {"$schema": "https://opencode.ai/config.json"} + . end)
    | (if $frag | has("model") then .model = $frag.model else . end)
    | .instructions = (((.instructions // []) + ($frag.instructions // [])) | reduce .[] as $i ([]; if index($i) then . else . + [$i] end))
    | .permissions = ((.permissions // []) + ($frag.permissions // []))
    | (if ($frag.agents.build.model? // null) != null then .agents.build.model = $frag.agents.build.model else . end)
    | reduce $ouragents[] as $k (.; .agents[$k] = $frag.agents[$k])
    | reduce $ourmcp[] as $k (.; .mcp.servers[$k] = $frag.mcp.servers[$k])
    | tidy
    | { config: ., manifest: {
          yorh_version: $ver,
          prev: $prev,
          instructions: ($frag.instructions // []),
          permissions: ($frag.permissions // []),
          agents: $ouragents,
          mcp_servers: $ourmcp } }
  ' >"$out.both"
  jq '.config' "$out.both" >"$out"
  jq '.manifest' "$out.both" >"$outman"
  rm -f "$out.both"
}

# unmerge_config <current.json> <manifest.json> <out.json>
unmerge_config() {
  local cur="$1" man="$2" out="$3"
  jq --slurpfile m "$man" "$JQ_STRIP"'
    $m[0] as $m
    | strip($m)
    | (if $m.prev.model.had then .model = $m.prev.model.value else del(.model) end)
    | (if $m.prev.build_model.had then .agents.build.model = $m.prev.build_model.value
       else (if (.agents.build? // null) != null then del(.agents.build.model) else . end) end)
    | tidy
  ' "$cur" >"$out"
}

# apply_config_change <new.json> <what>: show diff, ask, back up, replace.
apply_config_change() {
  local new="$1" what="$2" file
  file="$(oc_config_file)"
  jq empty "$new" || die "internal: produced invalid JSON for $file"
  if [[ -e "$file" ]] && cmp -s <(jq -S . "$file") <(jq -S . "$new"); then
    ok "$file already up to date"
    return 0
  fi
  if [[ -e "$file" ]]; then
    info "Changes to $file ($what):"
    show_diff "$file" "$new"
    confirm "Apply these changes to $file?" || die "Stopped. Nothing changed in $file."
    info "  backup: $(backup_file "$file")"
  fi
  mkdir -p "$(dirname "$file")"
  cp "$new" "$file"
  ok "wrote $file"
}
