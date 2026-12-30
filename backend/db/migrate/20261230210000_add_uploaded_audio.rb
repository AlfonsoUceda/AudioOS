class AddUploadedAudio < ActiveRecord::Migration[8.1]
  # A segment plays either speech, made from its text and speaker, or a file that someone uploaded.
  def change
    add_reference :segments, :uploaded_asset, type: :uuid, foreign_key: { to_table: :assets }
    add_check_constraint :segments, "uploaded_asset_id IS NULL OR (speaker_id IS NULL AND current_generation_id IS NULL)",
                         name: "segments_speech_or_upload"
  end
end
