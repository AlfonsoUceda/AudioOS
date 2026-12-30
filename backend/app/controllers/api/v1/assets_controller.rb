module Api
  module V1
    class AssetsController < BaseController
      include ActiveStorage::SetCurrent

      DOWNLOAD_TTL = 5.minutes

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
