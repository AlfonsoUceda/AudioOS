module Api
  module V1
    class TracksController < BaseController
      def create
        project = find_project(params[:project_id])
        authorize_edit!(project.workspace_id)
        track = Tracks::Create.call(project:, author: current_user, name: params.expect(track: [ :name ])[:name])
        render_data(Presenter.track(track), status: :created)
      end

      def update
        track = Tracks::Update.call(track: editable_track, author: current_user,
                                     attributes: params.expect(track: [ :name, :duck_db ]))
        render_data(Presenter.track(track))
      end

      def move
        track = editable_track
        position = position_from(params.expect(move: [ :position ]))
        render_data(Presenter.track(Tracks::Move.call(track:, author: current_user, position:)))
      end

      def destroy
        Tracks::Discard.call(track: editable_track, author: current_user)
        head :no_content
      end

      private

      def editable_track = find_track(params[:id]).tap { authorize_edit!(_1.project.workspace_id) }
    end
  end
end
