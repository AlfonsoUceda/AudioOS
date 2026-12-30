module Api
  module V1
    class SpeakerVoicesController < BaseController
      def update
        speaker = find_speaker(params[:speaker_id])
        authorize_edit!(speaker.workspace_id)
        Speakers::MapVoice.call(speaker:, provider: params[:provider], voice_id: params.expect(voice: [ :voice_id ])[:voice_id])
        render_data(Presenter.speaker(speaker.reload))
      end
    end
  end
end
