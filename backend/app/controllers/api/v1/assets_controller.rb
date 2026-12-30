module Api
  module V1
    class AssetsController < BaseController
      include ActiveStorage::SetCurrent

      DOWNLOAD_TTL = 5.minutes

      # Each upload is stored for good.
      rate_limit to: 60, within: 1.minute, by: :rate_limit_owner, only: :create, with: -> {
        render_error("rate_limited", "Too many uploads. Try again in a minute.", :too_many_requests)
      }

      # The only endpoint that takes a form (multipart/form-data) instead of JSON.
      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        file = params[:file]
        unless file.is_a?(ActionDispatch::Http::UploadedFile)
          raise DomainError.new("invalid_request", "Send the audio as the form field 'file'.", status: :bad_request)
        end

        asset = Assets::Upload.call(workspace:, user: current_user, path: file.path, filename: file.original_filename,
                                    terms: params[:terms])
        render_data(Presenter.asset(asset), status: :created)
      end

      def show = render_data(Presenter.asset(find_asset))

      # Redirects to a short-lived signed URL, so storage stays private and Rails does not proxy audio.
      def download
        redirect_to find_asset.blob.url(expires_in: DOWNLOAD_TTL, disposition: :attachment), allow_other_host: true
      end

      private

      def find_asset = Asset.where(workspace_id: workspace_ids).find(params[:id])
    end
  end
end
