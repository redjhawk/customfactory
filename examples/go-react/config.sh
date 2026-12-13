# Example .factory/config.sh for a Go + SQLite backend with a React frontend, tested with go test and
# Playwright: the layout of the pricetracker project, whose factory this one generalises.
FACTORY_BASE_BRANCH=master
FACTORY_LABEL=ai-dev
FACTORY_DOCS=doc
FACTORY_API_CONTRACT=API_SPECIFICATION.md

FACTORY_STACK="Go + SQLite backend (cmd/, internal/), React + Carbon frontend (src/, web/), Playwright e2e tests (tests/)"
FACTORY_TEST_HINT="gofmt -l ., go vet ./..., go test ./..., node --test scripts/*.test.mjs, npm run build, npx playwright test"
FACTORY_REQUIRED_TOOLS=(go npm node)

FACTORY_CODE_PATHS=("cmd/**" "internal/**" "src/**" "tests/**" "web/**" "README.md" "deploy/README.md")
FACTORY_CODE_COMMANDS=("Bash(go test:*)" "Bash(go vet:*)" "Bash(go build:*)" "Bash(gofmt:*)" "Bash(npm run build)"
  "Bash(npx playwright test:*)" "Bash(node --test:*)")
FACTORY_TEST_FILE_PATTERN='(_test\.go|\.spec\.ts|\.test\.mjs)$'
FACTORY_LOCKED_EXTRA=("playwright.config.ts" "scripts/*.test.mjs")
FACTORY_SENSITIVE_PATTERN='^(project-skills/|scripts/|deploy/|vite\.config\.ts$|playwright\.config\.ts$)'
FACTORY_SENSITIVE_EXCEPT='^deploy/README\.md$'   # installation notes the developer may update
FACTORY_SKILL_DIRS=".agents/skills .claude/skills project-skills"
FACTORY_LOG_NOISE='^\[WebServer\]'
# SQLite migrations live in Go code: any schema statement added outside tests is a one-way door.
FACTORY_ONE_WAY_PATHS='(^|/)migrations?/'

project_setup() { npm ci && go mod download; }
project_tests() { go vet ./... && go test ./... && node --test scripts/*.test.mjs && npm run build && npx playwright test; }

# Locked tests can never be formatted later, and Playwright only runs the specs testMatch lists.
project_red_checks() {
  local files=$1 unformatted listed f
  unformatted=$(grep -E '_test\.go$' <<<"$files" | xargs -r gofmt -l 2>&1 || true)
  [ -z "$unformatted" ] || { echo "gofmt reports (run gofmt -w on them):"; echo "$unformatted"; return 1; }
  listed=$(npx playwright test --list 2>/dev/null || true)
  for f in $(grep -E '\.spec\.ts$' <<<"$files" || true); do
    grep -qF "$(basename "$f")" <<<"$listed" || { echo "$f is not run by Playwright: add it to testMatch in playwright.config.ts (by hand, in its own PR)"; return 1; }
  done
}

GOVULNCHECK_VERSION=v1.1.4 GOSEC_VERSION=v2.22.10
project_security_scan() {
  local toolchain; toolchain=$(go mod edit -json | jq -r '.Toolchain // empty')
  GOTOOLCHAIN=${toolchain:-auto} go run "golang.org/x/vuln/cmd/govulncheck@$GOVULNCHECK_VERSION" ./... &&
    GOTOOLCHAIN=${toolchain:-auto} go run "github.com/securego/gosec/v2/cmd/gosec@$GOSEC_VERSION" -quiet ./...
}

# Verify: the real backend with a temporary database, serving the built frontend; an agent drives the UI.
project_start() {
  local data; data=$(mktemp -d)
  # Assumes the server serves the built frontend; adjust if it does not.
  npm run build >/dev/null && PRICEFOLLOWER_DATA_DIR="$data" PORT=3001 go run ./cmd/pricefollower
}
project_ready() { curl -fs http://localhost:3001/ >/dev/null; }
FACTORY_VERIFY_URL=http://localhost:3001
FACTORY_VERIFY_COMMANDS=("Bash(npx playwright-cli:*)" "Bash(curl:*)")
