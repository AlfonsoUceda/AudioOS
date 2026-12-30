module Api
  module V1
    class PronunciationsController < BaseController
      def index
        pronunciations = find_workspace(params[:workspace_id]).pronunciations.order(:written, :id)
        render_data(paginate(pronunciations).map { Presenter.pronunciation(_1) })
      end

      def create
        workspace = find_workspace(params[:workspace_id])
        authorize_edit!(workspace.id)
        render_data(Presenter.pronunciation(Pronunciations::Save.call(workspace:, attributes:)), status: :created)
      end

      def update
        pronunciation = editable_pronunciation
        Pronunciations::Save.call(workspace: pronunciation.workspace, attributes:, pronunciation:)
        render_data(Presenter.pronunciation(pronunciation))
      end

      def destroy
        editable_pronunciation.destroy!
        head :no_content
      end

      private

      def attributes = params.expect(pronunciation: [ :written, :spoken ]).to_h.symbolize_keys

      def editable_pronunciation
        Pronunciation.where(workspace_id: workspace_ids).find(params[:id]).tap { authorize_edit!(_1.workspace_id) }
      end
    end
  end
end
