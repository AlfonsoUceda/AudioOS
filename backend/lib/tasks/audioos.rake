namespace :audioos do
  desc "Create a user if needed and print a new API token. Usage: EMAIL=you@studio.com NAME='Your name' bin/rails audioos:issue_token"
  task issue_token: :environment do
    email = ENV.fetch("EMAIL")
    user = User.find_or_create_by!(email: User.normalize_value_for(:email, email)) { _1.name = ENV.fetch("NAME", email) }
    _record, plaintext = ApiToken.issue!(user:, name: ENV.fetch("TOKEN_NAME", "cli"))
    puts plaintext
  end

  desc "Give an existing user a role in a workspace. Usage: EMAIL=them@studio.com WORKSPACE_ID=... ROLE=viewer bin/rails audioos:add_member"
  task add_member: :environment do
    user = User.find_by!(email: User.normalize_value_for(:email, ENV.fetch("EMAIL")))
    membership = Workspace.find(ENV.fetch("WORKSPACE_ID")).memberships.find_or_initialize_by(user:)
    abort "The owner's role cannot be changed." if membership.role == "owner"
    membership.update!(role: ENV.fetch("ROLE"))
    puts "#{user.email} is now #{membership.role}"
  end
end
