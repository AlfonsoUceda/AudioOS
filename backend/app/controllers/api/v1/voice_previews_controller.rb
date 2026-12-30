module Api
  module V1
    class VoicePreviewsController < BaseController
      # Previews cost money, as generations do.
      rate_limit to: 60, within: 1.minute, by: :rate_limit_owner, only: :create, with: -> {
        render_error("rate_limited", "Too many previews. Try again in a minute.", :too_many_requests)
      }

      def show = render_data(Presenter.voice_preview(VoicePreview.where(workspace_id: workspace_ids).find(params[:id])))

      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        attributes = params.expect(voice_preview: [ :provider, :voice_id, :text ])
        preview, created = VoicePreviews::Request.call(workspace:, requester: current_user, provider: attributes[:provider],
                                                       voice_id: attributes[:voice_id], text: attributes[:text])
        render_data(Presenter.voice_preview(preview), status: created ? :accepted : :ok)
      end
    end
  end
end
