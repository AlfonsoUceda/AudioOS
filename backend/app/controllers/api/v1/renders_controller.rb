module Api
  module V1
    class RendersController < BaseController
      # Rendering is the heaviest work the server does.
      rate_limit to: 20, within: 1.minute, by: -> { current_user.id }, only: :create, with: -> {
        render_error("rate_limited", "Too many exports. Try again in a minute.", :too_many_requests)
      }

      def index
        renders = find_project(params[:project_id]).then { Render.where(project: _1) }
        render_data(paginate(renders.preload(:project_revision).order(created_at: :desc, id: :desc)).map { Presenter.render(_1) })
      end

      def show = render_data(Presenter.render(Render.where(workspace_id: workspace_ids).find(params[:id])))

      def create
        project = find_project(params[:project_id])
        authorize_edit!(project.workspace_id)
        result = Renders::Request.call(project:, requester: current_user, correlation_id: request.request_id, **render_params)
        render_data(Presenter.render(result.render), status: result.replayed ? :ok : :accepted)
      end

      private

      # Every field is optional, so the body may be empty.
      def render_params
        return {} if params[:render].blank?

        attributes = params.expect(render: [ :revision, :include_outdated, :format, :gap_ms, :loudness_lufs ])
        { revision_number: attributes[:revision], include_outdated: attributes[:include_outdated] == true,
          settings: attributes.slice(:format, :gap_ms, :loudness_lufs).to_h }
      end
    end
  end
end
