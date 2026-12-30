# A request that is well formed but that the domain refuses. `code` is part of the public API.
class DomainError < StandardError
  attr_reader :code, :status

  def initialize(code, message, status: :unprocessable_content)
    @code = code
    @status = status
    super(message)
  end
end
