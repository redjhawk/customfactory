# Example .factory/config.sh for a monorepo with three independently built parts:
#   server/        a Rust HTTP server (Axum), integration tests in server/tests/
#   apps/locator/  a Kotlin Android app (Gradle), unit tests in src/test/
#   tools/         Bash scripts (deployment and maintenance), tests in tools/tests/
# A change is bound to the components its technical specification names. Only their settings, permissions, suites and
# live systems apply. A change across components is split: its contract first, then one sub-issue per component.
# Guide: docs/MONOREPOS.md of the factory.

# ---- shared by every component ----
FACTORY_BASE_BRANCH=main
FACTORY_DOCS=docs
# Paths a human always merges, whichever component a change belongs to.
FACTORY_SENSITIVE_PATTERN='^(deploy/|server/rust-toolchain\.toml$|apps/locator/gradle/wrapper/)'
FACTORY_ONE_WAY_PATHS='(^|/)migrations/'
FACTORY_ONE_WAY_PATTERN='\b(CREATE|ALTER|DROP)[[:space:]]+(TABLE|INDEX|COLUMN)\b'

# ---- the components: <name>=<root> ----
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/" "tools=tools/")

# Each function sets that component's settings and commands. Only these are per component: FACTORY_STACK
# FACTORY_TEST_HINT FACTORY_REQUIRED_TOOLS FACTORY_CODE_PATHS (default "<root>**") FACTORY_CODE_COMMANDS
# FACTORY_TEST_FILE_PATTERN FACTORY_LOCKED_EXTRA FACTORY_VERIFY_URL FACTORY_VERIFY_COMMANDS, and project_setup
# project_tests (required) project_red_checks project_start project_ready project_stop. Set outside a function, they
# are ignored. Each command runs from the repository root: cd into the component, in a subshell.

component_server() {
  FACTORY_STACK="Rust HTTP server in server/ (Axum on Tokio, SQLx with SQLite). Integration tests in server/tests/ run the routers in process against a temporary database."
  FACTORY_TEST_HINT="cargo fmt --check, cargo clippy -- -D warnings, cargo test (with --manifest-path server/Cargo.toml --locked --offline)"
  FACTORY_REQUIRED_TOOLS=(cargo curl)
  FACTORY_CODE_PATHS=("server/src/**" "server/tests/**" "server/migrations/**")
  FACTORY_CODE_COMMANDS=("Bash(cargo test:*)" "Bash(cargo check:*)" "Bash(cargo build:*)" "Bash(cargo clippy:*)" "Bash(cargo fmt:*)")
  FACTORY_TEST_FILE_PATTERN='^server/tests/.*\.rs$'
  FACTORY_LOCKED_EXTRA=("server/rust-toolchain.toml")
  project_setup() { cargo fetch --locked --manifest-path server/Cargo.toml; }
  project_tests() {
    cargo fmt --check --manifest-path server/Cargo.toml &&
      cargo clippy --manifest-path server/Cargo.toml --all-targets --locked --offline -- -D warnings &&
      cargo test --manifest-path server/Cargo.toml --locked --offline
  }
  project_red_checks() { cargo fmt --check --manifest-path server/Cargo.toml; }
  # A live system: this component gets a verify stage.
  project_start() { local data; data=$(mktemp -d); DATABASE_PATH="$data/app.db" cargo run --locked --offline --manifest-path server/Cargo.toml; }
  project_ready() { curl -fs http://127.0.0.1:8080/healthz >/dev/null; }
  FACTORY_VERIFY_URL=http://127.0.0.1:8080
  FACTORY_VERIFY_COMMANDS=("Bash(curl:*)")
}

component_locator() {
  FACTORY_STACK="Kotlin Android app in apps/locator/ (Gradle, Jetpack Compose). Unit tests on the JVM in apps/locator/app/src/test/ (JUnit 5, no emulator)."
  FACTORY_TEST_HINT="./gradlew test from apps/locator/ (offline)"
  FACTORY_REQUIRED_TOOLS=(java)
  FACTORY_CODE_PATHS=("apps/locator/app/src/**")
  FACTORY_CODE_COMMANDS=("Bash(./gradlew test:*)" "Bash(./gradlew compileDebugKotlin:*)")
  FACTORY_TEST_FILE_PATTERN='^apps/locator/app/src/test/.*Test\.kt$'
  FACTORY_LOCKED_EXTRA=("apps/locator/app/build.gradle.kts")
  project_setup() { (cd apps/locator && ./gradlew --quiet dependencies >/dev/null); }
  project_tests() { (cd apps/locator && ./gradlew --offline test); }
  # No project_start: an app on a device is not driven by the verify stage; its tests are the evidence.
}

component_tools() {
  FACTORY_STACK="Bash scripts in tools/ (deployment and maintenance), POSIX tools only. Tests in tools/tests/*.test.sh, plain Bash with a small assert helper."
  FACTORY_TEST_HINT="shellcheck tools/*.sh, then bash tools/tests/run.sh"
  FACTORY_REQUIRED_TOOLS=(shellcheck)
  FACTORY_CODE_PATHS=("tools/*.sh" "tools/tests/**")
  FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/:*)")
  FACTORY_TEST_FILE_PATTERN='^tools/tests/.*\.test\.sh$'
  project_tests() { shellcheck tools/*.sh && bash tools/tests/run.sh; }
}
