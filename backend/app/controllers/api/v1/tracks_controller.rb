module Api
  module V1
    class TracksController < BaseController
      def create
        project = find_project(params[:project_id])
        authorize_edit!(project.workspace_id)
        track = Tracks::Create.call(project:, author: current_user, name: params.expect(track: [ :name ])[:name])
        render_data(Presenter.track(track), status: :created)
      end
    end
  end
end
