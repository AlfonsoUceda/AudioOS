module Api
  module V1
    class EffectsController < BaseController
      # Every new combination of effects is processed and stored.
      rate_limit to: 120, within: 1.minute, by: -> { current_user.id }, only: %i[update update_track], with: -> {
        render_error("rate_limited", "Too many effect changes. Try again in a minute.", :too_many_requests)
      }

      def index = render_data(AudioProcessing::Effects::ALL.values.map { Presenter.effect(_1) })

      def update
        segment = find_segment(params[:segment_id])
        authorize_edit!(segment.project.workspace_id)
        render_data(Presenter.segment(Segments::SetEffects.call(segment:, author: current_user, effects:)))
      end

      def update_track
        track = find_track(params[:track_id])
        authorize_edit!(track.project.workspace_id)
        render_data(Presenter.track(Tracks::SetEffects.call(track:, author: current_user, effects:)))
      end

      private

      # Effects::Normalize accepts only known effects and parameters.
      def effects = params.to_unsafe_h.fetch("effects") { raise ActionController::ParameterMissing.new(:effects) }
    end
  end
end
