namespace :audioos do
  desc "Create a user if needed and print a new API token. Usage: EMAIL=you@studio.com NAME='Your name' bin/rails audioos:issue_token"
  task issue_token: :environment do
    email = ENV.fetch("EMAIL")
    user = User.find_or_create_by!(email: User.normalize_value_for(:email, email)) { _1.name = ENV.fetch("NAME", email) }
    _record, plaintext = ApiToken.issue!(user:, name: ENV.fetch("TOKEN_NAME", "cli"))
    puts plaintext
  end
end
