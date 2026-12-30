# A take as it sounds after a list of effects. There is one per source audio and list, so going
# back to earlier effects, or to an earlier revision, reuses the audio.
class ProcessedTake < ApplicationRecord
  include BackgroundWork

  JOB = "Effects::ProcessJob"

  belongs_to :source_asset, class_name: "Asset"

  attr_readonly :workspace_id, :source_asset_id, :effects, :fingerprint

  def self.fingerprint(effects)
    # Parameters are sorted because PostgreSQL does not keep the order of JSON keys.
    list = effects.map { |effect| [ effect["type"], effect["params"].sort ] }
    Digest::SHA256.hexdigest([ AudioProcessing::Effects::VERSION, list ].to_json)
  end

  # { segment_id => processed take }, for the segments that have both audio and effects.
  def self.by_segment(segments)
    wanted = segments.select(&:processed?).to_h do |segment|
      [ segment.id, [ segment.current_generation.asset_id, fingerprint(segment.heard_effects) ] ]
    end
    return {} if wanted.empty?

    takes = where(source_asset_id: wanted.values.map(&:first), fingerprint: wanted.values.map(&:last))
      .preload(:asset).index_by { [ _1.source_asset_id, _1.fingerprint ] }
    wanted.transform_values { takes[_1] }.compact
  end
end
