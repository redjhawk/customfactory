# Example .factory/config.sh for a Rust server (Axum on Tokio, SQLx with SQLite) whose integration tests live in
# server/tests/ and run the routers in process against a temporary database. Dependency manifests stay with a human.
FACTORY_BASE_BRANCH=main
FACTORY_DOCS=docs

FACTORY_STACK="Rust server in server/ (Axum on Tokio, SQLx with SQLite). Integration tests in server/tests/ run the routers in process against a temporary SQLite database."
FACTORY_TEST_HINT="cargo fmt --check, cargo clippy -- -D warnings, cargo test (always with --manifest-path server/Cargo.toml --locked --offline)"
FACTORY_REQUIRED_TOOLS=(cargo curl)

FACTORY_CODE_PATHS=("server/src/**" "server/tests/**" "server/migrations/**" "server/README.md")
FACTORY_CODE_COMMANDS=("Bash(cargo test:*)" "Bash(cargo check:*)" "Bash(cargo build:*)" "Bash(cargo clippy:*)" "Bash(cargo fmt:*)" "Bash(cargo run:*)")
# Tests in server/tests/ only: unit tests inside server/src/ could not be locked.
FACTORY_TEST_FILE_PATTERN='^server/tests/.*\.rs$'
FACTORY_LOCKED_EXTRA=("server/rust-toolchain.toml")

FACTORY_SENSITIVE_PATTERN='^(deploy/|server/rust-toolchain\.toml$)'
# Schema migrations, and code that touches identity or secrets, wait for a human.
FACTORY_ONE_WAY_PATHS='(^|/)migrations/'
FACTORY_ONE_WAY_PATTERN='\b(CREATE|ALTER|DROP)[[:space:]]+(TABLE|INDEX|COLUMN)\b|certificate|authenticat|credential|secret|token'

project_setup() { cargo fetch --locked --manifest-path server/Cargo.toml; }
project_tests() {
  cargo fmt --check --manifest-path server/Cargo.toml &&
    cargo clippy --manifest-path server/Cargo.toml --all-targets --locked --offline -- -D warnings &&
    cargo test --manifest-path server/Cargo.toml --locked --offline
}
# New tests are formatted before they lock.
project_red_checks() { cargo fmt --check --manifest-path server/Cargo.toml; }

project_start() { local data; data=$(mktemp -d); DATABASE_PATH="$data/app.db" cargo run --locked --offline --manifest-path server/Cargo.toml; }
project_ready() { curl -fs http://127.0.0.1:8080/healthz >/dev/null; }
FACTORY_VERIFY_URL=http://127.0.0.1:8080
FACTORY_VERIFY_COMMANDS=("Bash(curl:*)")
