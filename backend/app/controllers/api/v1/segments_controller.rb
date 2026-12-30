module Api
  module V1
    class SegmentsController < BaseController
      def show = render_data(Presenter.segment(find_segment(params[:id])))

      def create
        track = find_track(params[:track_id])
        authorize_edit!(track.project.workspace_id)
        attributes = params.expect(segment: [ :text, :speaker_id, :asset_id, :pause_before_ms, :position ])
        segment = Segments::Create.call(track:, author: current_user, **attributes.except(:position).to_h.symbolize_keys,
                                        position: optional_position(attributes))
        render_data(Presenter.segment(segment), status: :created)
      end

      def add_script
        track = find_track(params[:track_id])
        authorize_edit!(track.project.workspace_id)
        script = params.expect(script: [ :position, lines: [ [ :text, :speaker_id ] ] ])
        segments = Segments::AddScript.call(track:, author: current_user, position: optional_position(script),
                                            lines: script[:lines].map { _1.to_h.symbolize_keys })
        render_data(segments.map { Presenter.segment(_1, latest_generation: nil, processed_take: nil) }, status: :created)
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
      def optional_position(attributes) = (position_from(attributes) if attributes[:position])
      def segment_params = params.expect(segment: [ :text, :speaker_id, :pause_before_ms ])
    end
  end
end
