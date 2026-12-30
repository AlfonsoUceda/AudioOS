# Serves the studio's page for every address the studio handles itself. Its scripts and styles
# are static files in public/assets. In development, Vite serves all of it instead.
class StudioController < ActionController::API
  PAGE = Rails.root.join("studio/index.html")

  # A stolen token gives access to a workspace, so only the studio's own code may run.
  # Audio comes from Cloud Storage, and is played from memory.
  CONTENT_SECURITY_POLICY = [
    "default-src 'self'",
    "connect-src 'self' blob: https://storage.googleapis.com",
    "media-src 'self' blob:",
    "img-src 'self' data:",
    "style-src 'self' 'unsafe-inline'",
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'self'",
    "frame-ancestors 'none'"
  ].join("; ").freeze

  def show
    return head(:not_found) unless PAGE.exist?

    response.set_header("Content-Security-Policy", CONTENT_SECURITY_POLICY)
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-cache")
    render plain: PAGE.read, content_type: "text/html"
  end
end
