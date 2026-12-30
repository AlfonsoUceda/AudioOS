module Api
  module V1
    class RevisionsController < BaseController
      def index
        revisions = project.revisions.select(ProjectRevision.column_names - [ "snapshot" ]).order(number: :desc)
        render_data(paginate(revisions).map { Presenter.revision(_1) })
      end

      def show = render_data(Presenter.revision_with_snapshot(revision(params[:number])))

      def compare
        render_data(Revisions::Compare.call(from: revision(params.expect(:from)), to: revision(params.expect(:to))))
      end

      def restore
        authorize_edit!(project.workspace_id)
        Revisions::Restore.call(revision: revision(params[:number]), author: current_user)
        render_data(Presenter.project_with_content(project.reload, can_edit: true))
      end

      private

      def project = @project ||= find_project(params[:project_id])
      def revision(number) = project.revisions.find_by!(number:)
    end
  end
end
