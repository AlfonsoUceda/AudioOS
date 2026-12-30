module Api
  module V1
    class SegmentsController < BaseController
      def show = render_data(Presenter.segment(find_segment(params[:id])))

      def create
        track = find_track(params[:track_id])
        authorize_edit!(track.project.workspace_id)
        attributes = segment_params
        segment = Segments::Create.call(track:, author: current_user, text: attributes[:text],
                                        speaker_id: attributes[:speaker_id])
        render_data(Presenter.segment(segment), status: :created)
      end

      def update
        segment = editable_segment
        render_data(Presenter.segment(Segments::Update.call(segment:, author: current_user, attributes: segment_params)))
      end

      def move
        segment = editable_segment
        attributes = params.expect(move: [ :position, :track_id ])
        moved = Segments::Move.call(segment:, author: current_user, position: position_from(attributes),
                                    track_id: attributes[:track_id])
        render_data(Presenter.segment(moved))
      end

      def destroy
        Segments::Discard.call(segment: editable_segment, author: current_user)
        head :no_content
      end

      private

      def editable_segment = find_segment(params[:id]).tap { authorize_edit!(_1.project.workspace_id) }
      def segment_params = params.expect(segment: [ :text, :speaker_id ])
    end
  end
end
