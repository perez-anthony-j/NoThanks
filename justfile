set shell := ["bash", "-euo", "pipefail", "-c"]

branch := `git rev-parse --abbrev-ref HEAD | tr -c 'a-zA-Z0-9\n' '-'`

[private]
default:
    @just --list

# Create a change file in changes/ (default bump: patch, default name: the branch)
change bump="patch" name=branch:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "{{bump}}" =~ ^(patch|minor|major)$ ]] || { echo "error: bump must be patch, minor or major" >&2; exit 1; }
    mkdir -p changes
    file="changes/{{name}}.md"
    n=2
    while [[ -e "$file" ]]; do file="changes/{{name}}-$n.md"; n=$((n + 1)); done
    printf 'bump: %s\n\n%s\n' "{{bump}}" "- Replace this line with the change details." > "$file"
    echo "Created $file. Replace the boilerplate in it with the change details, as players should read them in the changelog."

# Start the release workflow on main
release:
    gh workflow run release.yml --ref main
