#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
config=$(mktemp .fiveindo-deploy-XXXXXX.json)
trap 'rm -f "$config"' EXIT
wrangler() { npx --yes wrangler@4.50.0 "$@"; }
lookup() {
  wrangler d1 list --json | node -e 'let text="";process.stdin.on("data",b=>text+=b);process.stdin.on("end",()=>{const rows=JSON.parse(text);process.stdout.write(rows.find(d=>d.name==="fiveindo-social")?.uuid||"");})'
}
db_id=$(lookup)
if [[ -z "$db_id" ]]; then
  wrangler d1 create fiveindo-social
  db_id=$(lookup)
fi
node --input-type=module - "$db_id" "$config" <<'JS'
import fs from "node:fs";
const [id, path] = process.argv.slice(2);
if (!/^[a-f0-9-]{36}$/i.test(id)) throw Error("Database fiveindo-social belum teridentifikasi.");
const config = JSON.parse(fs.readFileSync("wrangler.json", "utf8"));
config.d1_databases[0].database_id = id;
fs.writeFileSync(path, JSON.stringify(config));
JS
wrangler d1 migrations apply DB --remote --config "$config"
wrangler deploy --config "$config"
