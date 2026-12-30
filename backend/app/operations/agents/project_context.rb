module Agents
  # What a planner gets to know about a project. Segments are numbered through the whole project,
  # in the order the studio shows them.
  class ProjectContext
    def self.of(project, focus_segment_id: nil)
      tracks = project.tracks.preload(segments: :current_generation).to_a
      latest = Generation.latest_by_segment(tracks.flat_map { |track| track.segments.map(&:id) })
      number = 0
      {
        project: { name: project.name, revision: project.head_revision_number },
        tracks: tracks.map { |track|
          { id: track.id, name: track.name, duck_db: track.duck_db, effects: track.effects, segments: track.segments.map { |segment|
            { id: segment.id, number: number += 1, kind: segment.kind, text: segment.text, speaker_id: segment.speaker_id, effects: segment.effects,
              pause_before_ms: segment.pause_before_ms, audio_status: segment.audio_status, generating: latest[segment.id]&.running? || false }
          } }
        },
        speakers: project.workspace.speakers.includes(:voices).order(:name).map { |speaker|
          { id: speaker.id, name: speaker.name, voices: speaker.voices.map { _1.slice(:provider, :voice_id).symbolize_keys } }
        },
        voices: AudioProviders.registry.each.flat_map { |provider, adapter|
          adapter.voices.map { |voice| { provider:, id: voice.id, name: voice.name } }
        },
        effects: AudioProcessing::Effects::ALL.values.map { |effect|
          { type: effect.type, targets: effect.targets, params: effect.parameters.transform_values { |rule|
            { default: rule.default, min: rule.range.min, max: rule.range.max, unit: rule.unit }
          } }
        },
        focus_segment_id:
      }
    end
  end
end
