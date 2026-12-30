namespace :audioos do
  desc "Create a user if needed and print a new API token. Usage: EMAIL=you@studio.com NAME='Your name' bin/rails audioos:issue_token. " \
       "Set TOKEN to register a token made elsewhere, which is not printed."
  task issue_token: :environment do
    email = ENV.fetch("EMAIL")
    user = User.find_or_create_by!(email: User.normalize_value_for(:email, email)) { _1.name = ENV.fetch("NAME", email) }
    name = ENV.fetch("TOKEN_NAME", "cli")
    if ENV["TOKEN"]
      ApiToken.register!(user:, name:, plaintext: ENV["TOKEN"])
      puts "#{user.email} can sign in with the given token."
    else
      puts ApiToken.issue!(user:, name:).last
    end
  end

  desc "Give an existing user a role in a workspace. Usage: EMAIL=them@studio.com WORKSPACE_ID=... ROLE=viewer bin/rails audioos:add_member"
  task add_member: :environment do
    user = User.find_by!(email: User.normalize_value_for(:email, ENV.fetch("EMAIL")))
    membership = Workspace.find(ENV.fetch("WORKSPACE_ID")).memberships.find_or_initialize_by(user:)
    abort "The owner's role cannot be changed." if membership.role == "owner"
    membership.update!(role: ENV.fetch("ROLE"))
    puts "#{user.email} is now #{membership.role}"
  end

  desc "List the unused audio that the cleanup would delete. Deletes nothing."
  task cleanup_preview: :environment do
    items = Assets::Cleanup.preview
    items.each do |item|
      puts [ item.kind, item.last_requested_at.to_date, ActiveSupport::NumberHelper.number_to_human_size(item.byte_size), item.id,
             item.filename.presence || "no file" ].join("  ")
    end
    puts "#{items.size} unused, #{ActiveSupport::NumberHelper.number_to_human_size(items.sum(&:byte_size))} in total. Nothing was deleted."
    puts "The nightly cleanup is #{Assets::Cleanup.enabled? ? 'on' : 'off'}."
  end
end
