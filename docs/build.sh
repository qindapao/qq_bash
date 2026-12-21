#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

mdbook build config/en
mdbook build config/zh

# The books live under en/ and zh/. GitHub Pages needs an index at the
# site root, so this generated landing page redirects to English.
cat > index.html <<'EOF'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta http-equiv="refresh" content="0; url=en/index.html">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>qq_bash documentation</title>
</head>
<body>
  <p><a href="en/index.html">English</a> | <a href="zh/index.html">简体中文</a></p>
</body>
</html>
EOF
