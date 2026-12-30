# Run using bin/ci. Mirrors .github/workflows/ci.yml.
CI.run do
  step "Setup", "bin/setup --skip-server"
  step "Style", "bin/rubocop"
  step "Security: gems", "bin/bundler-audit"
  step "Security: code", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"
  step "Tests", "bin/rails test"
end
