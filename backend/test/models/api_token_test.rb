require "test_helper"

class ApiTokenTest < ActiveSupport::TestCase
  test "a token made elsewhere can be registered more than once, but not a weak one" do
    user = create_user
    plaintext = ApiToken::PREFIX + SecureRandom.hex(32)
    2.times { ApiToken.register!(user:, name: "admin", plaintext:) }

    assert_equal user, ApiToken.authenticate(plaintext).user
    assert_equal 1, user.api_tokens.count
    [ "aos_short", SecureRandom.hex(40), "#{plaintext}\n" ].each do |weak|
      assert_raises(ArgumentError) { ApiToken.register!(user:, name: "admin", plaintext: weak) }
    end
  end
end
