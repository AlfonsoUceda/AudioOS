module Api
  module V1
    class SpeakersController < BaseController
      def index
        speakers = find_workspace(params[:workspace_id]).speakers.includes(:voices).order(:name)
        render_data(paginate(speakers).map { Presenter.speaker(_1) })
      end

      def show = render_data(Presenter.speaker(find_speaker(params[:id])))

      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        attributes = params.expect(speaker: [ :name, :description, voices: [ [ :provider, :voice_id ] ] ])
        speaker = Speakers::Create.call(workspace:, name: attributes[:name], description: attributes[:description],
                                        voices: attributes[:voices] || [])
        render_data(Presenter.speaker(speaker), status: :created)
      end
    end
  end
end
